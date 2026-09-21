// C-10: Server-side OTP rate limiting for password reset.
// This replaces the purely client-side rateLimiter.ts for OTP operations.
// Uses otp_rate_limits table for persistent, cross-device rate enforcement.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.43.4'
import { withCors } from '../_helpers/cors.ts'

const SUPABASE_URL     = Deno.env.get('SUPABASE_URL')     ?? ''
const SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
const MAX_OTP_PER_WINDOW = 3
const WINDOW_MINUTES     = 10
const LOCKOUT_MINUTES    = 30

const adminClient = createClient(SUPABASE_URL, SERVICE_ROLE_KEY)

function getClientIp(req: Request): string {
  return req.headers.get('x-forwarded-for')?.split(',')[0].trim()
    ?? req.headers.get('x-real-ip')
    ?? 'unknown'
}

// ── SMS dispatch ─────────────────────────────────────────────────────────
// Real provider integration, selected via SMS_PROVIDER. Neither provider's
// credentials are configured in this environment — see the accompanying
// implementation report for exactly which env vars need to be set on the
// Supabase project (Project Settings → Edge Functions → Secrets) before
// this can actually deliver an SMS. Until then, dispatch() returns
// { dispatched: false } and the OTP goes nowhere — this function does NOT
// pretend delivery succeeded.
type SmsResult = { dispatched: true } | { dispatched: false; reason: string }

async function dispatchSms(toPhoneNumber: string, message: string): Promise<SmsResult> {
  const provider = (Deno.env.get('SMS_PROVIDER') ?? '').toLowerCase()

  if (provider === 'twilio') {
    const sid   = Deno.env.get('TWILIO_ACCOUNT_SID')
    const token = Deno.env.get('TWILIO_AUTH_TOKEN')
    const from  = Deno.env.get('TWILIO_FROM_NUMBER')
    if (!sid || !token || !from) {
      return { dispatched: false, reason: 'SMS_PROVIDER=twilio but TWILIO_ACCOUNT_SID/TWILIO_AUTH_TOKEN/TWILIO_FROM_NUMBER are not fully set' }
    }
    const res = await fetch(`https://api.twilio.com/2010-04-01/Accounts/${sid}/Messages.json`, {
      method: 'POST',
      headers: {
        Authorization: `Basic ${btoa(`${sid}:${token}`)}`,
        'Content-Type': 'application/x-www-form-urlencoded',
      },
      body: new URLSearchParams({ To: toPhoneNumber, From: from, Body: message }),
    })
    if (!res.ok) return { dispatched: false, reason: `Twilio API returned ${res.status}: ${await res.text().catch(() => '')}` }
    return { dispatched: true }
  }

  if (provider === 'termii') {
    const apiKey   = Deno.env.get('TERMII_API_KEY')
    const senderId = Deno.env.get('TERMII_SENDER_ID')
    if (!apiKey || !senderId) {
      return { dispatched: false, reason: 'SMS_PROVIDER=termii but TERMII_API_KEY/TERMII_SENDER_ID are not fully set' }
    }
    const res = await fetch('https://v3.api.termii.com/api/sms/send', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        api_key: apiKey, to: toPhoneNumber, from: senderId,
        sms: message, type: 'plain', channel: 'generic',
      }),
    })
    if (!res.ok) return { dispatched: false, reason: `Termii API returned ${res.status}: ${await res.text().catch(() => '')}` }
    return { dispatched: true }
  }

  return { dispatched: false, reason: 'No SMS_PROVIDER configured (set SMS_PROVIDER to "twilio" or "termii" plus that provider\'s credentials)' }
}

async function checkAndIncrementRateLimit(phoneNumber: string, ip: string): Promise<{
  allowed: boolean;
  lockedUntil?: string;
}> {
  const key         = `otp:${phoneNumber}`
  const now         = new Date()
  const windowStart = new Date(now.getTime() - WINDOW_MINUTES * 60_000).toISOString()

  // Upsert rate limit record
  const { data: existing } = await adminClient
    .from('otp_rate_limits')
    .select('*')
    .eq('key', key)
    .maybeSingle()

  // Check if currently locked
  if (existing?.locked_until) {
    const lockedUntil = new Date(existing.locked_until)
    if (lockedUntil > now) {
      return { allowed: false, lockedUntil: existing.locked_until }
    }
  }

  // Reset window if expired
  const isNewWindow = !existing || new Date(existing.window_start) < new Date(windowStart)

  if (isNewWindow) {
    await adminClient.from('otp_rate_limits').upsert({
      key,
      hit_count:    1,
      window_start: now.toISOString(),
      locked_until: null,
      updated_at:   now.toISOString(),
    })
    return { allowed: true }
  }

  const newCount = (existing?.hit_count ?? 0) + 1

  if (newCount > MAX_OTP_PER_WINDOW) {
    const lockedUntil = new Date(now.getTime() + LOCKOUT_MINUTES * 60_000).toISOString()
    await adminClient.from('otp_rate_limits').upsert({
      key,
      hit_count:    newCount,
      window_start: existing.window_start,
      locked_until: lockedUntil,
      updated_at:   now.toISOString(),
    })
    return { allowed: false, lockedUntil }
  }

  await adminClient.from('otp_rate_limits').upsert({
    key,
    hit_count:    newCount,
    window_start: existing.window_start,
    locked_until: null,
    updated_at:   now.toISOString(),
  })
  return { allowed: true }
}

Deno.serve(withCors(async (req: Request) => {
  if (req.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), {
      status: 405, headers: { 'Content-Type': 'application/json' },
    })
  }

  const clientIp = getClientIp(req)

  let body: { serviceNumber?: string; phoneNumber?: string }
  try {
    body = await req.json()
  } catch {
    return new Response(JSON.stringify({ error: 'Invalid request body' }), {
      status: 400, headers: { 'Content-Type': 'application/json' },
    })
  }

  const { serviceNumber, phoneNumber } = body
  if (!serviceNumber || !phoneNumber) {
    return new Response(JSON.stringify({ error: 'serviceNumber and phoneNumber are required' }), {
      status: 400, headers: { 'Content-Type': 'application/json' },
    })
  }

  // C-10: Server-side rate limit check (persistent, cross-device)
  const rateCheck = await checkAndIncrementRateLimit(phoneNumber, clientIp)
  if (!rateCheck.allowed) {
    return new Response(
      JSON.stringify({ error: 'Too many OTP requests. Please try again later.' }),
      { status: 429, headers: { 'Content-Type': 'application/json' } }
    )
  }

  // Verify user exists and phone matches
  const { data: profile } = await adminClient
    .from('user_profiles')
    .select('id, status, phone_number')
    .eq('service_number', serviceNumber)
    .maybeSingle()

  // Anti-enumeration: always return success even if not found
  if (!profile) {
    return new Response(JSON.stringify({ success: true }), {
      status: 200, headers: { 'Content-Type': 'application/json' },
    })
  }

  if (profile.status !== 'active') {
    return new Response(
      JSON.stringify({ error: 'Account is not active.' }),
      { status: 403, headers: { 'Content-Type': 'application/json' } }
    )
  }

  // CRITICAL SECURITY FIX: Verify phone ownership
  // Normalize phone numbers for comparison (remove spaces, dashes, etc.)
  const normalizePhone = (phone: string) => phone.replace(/[\s\-\(\)]/g, '').replace(/^\+234/, '0')
  const registeredPhone = normalizePhone(profile.phone_number || '')
  const submittedPhone = normalizePhone(phoneNumber)

  if (registeredPhone !== submittedPhone) {
    // Anti-enumeration: return same generic success as non-existent account
    console.error(`[request-password-reset] Phone mismatch for service_number=${serviceNumber}: registered=${registeredPhone}, submitted=${submittedPhone}`)
    return new Response(JSON.stringify({ success: true }), {
      status: 200, headers: { 'Content-Type': 'application/json' },
    })
  }

  // Invalidate any still-live OTP from a prior request for this user before
  // issuing a new one, so an old code (and any reset-authorization token
  // already derived from it) stops working the moment a new one is sent.
  await adminClient
    .from('password_reset_tokens')
    .update({ used_at: new Date().toISOString() })
    .eq('user_id', profile.id)
    .is('used_at', null)

  // Generate 6-digit OTP
  const otp  = Math.floor(100_000 + Math.random() * 900_000).toString()
  const hash = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(otp + profile.id))
  const hashHex = Array.from(new Uint8Array(hash)).map((b) => b.toString(16).padStart(2, '0')).join('')

  const expiresAt = new Date(Date.now() + 10 * 60_000).toISOString()

  // Store hashed OTP with C-10 metadata
  await adminClient.from('password_reset_tokens').insert({
    user_id:        profile.id,
    token_hash:     hashHex,
    phone_number:   phoneNumber,
    expires_at:     expiresAt,
    request_ip:     clientIp,
    request_device: req.headers.get('user-agent') ?? 'unknown',
  })

  const smsResult = await dispatchSms(
    phoneNumber,
    `Your DDSE password reset code is ${otp}. It expires in 10 minutes. If you didn't request this, ignore this message.`,
  )

  if (!smsResult.dispatched) {
    // Do NOT surface this to the client as a distinct response — a
    // provider-not-configured 503 here, vs. success:true for a
    // non-existent account above, would itself be an enumeration oracle.
    // Log it loudly server-side instead; this is the one place an operator
    // can discover "OTPs are being generated but never delivered."
    console.error(`[request-password-reset] OTP generated for service_number=${serviceNumber} but SMS was NOT delivered: ${smsResult.reason}`)
  }

  return new Response(JSON.stringify({ success: true }), {
    status: 200, headers: { 'Content-Type': 'application/json' },
  })
}))
