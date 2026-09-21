// Step 2 of the OTP password reset flow (request-password-reset is step 1,
// complete-password-reset is step 3). This function verifies the OTP ONLY —
// it does not accept or set a new password. On success it mints a random,
// single-use "reset authorization token," stores only its hash, and returns
// the raw token to the client. That token — not the OTP, and not any
// client-side boolean — is what proves to complete-password-reset that OTP
// verification actually happened server-side.
//
// A row that has already been verified (verified_at set) cannot be
// re-verified, even with the correct OTP again — this prevents one OTP from
// being replayed to mint multiple reset-authorization tokens.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.43.4'
import { withCors } from '../_helpers/cors.ts'

const SUPABASE_URL     = Deno.env.get('SUPABASE_URL')     ?? ''
const SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
const MAX_ATTEMPTS = 5
const LOCKOUT_MINUTES = 30
const RESET_TOKEN_TTL_MINUTES = 10

const adminClient = createClient(SUPABASE_URL, SERVICE_ROLE_KEY)

async function sha256Hex(value: string): Promise<string> {
  const hash = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value))
  return Array.from(new Uint8Array(hash)).map((b) => b.toString(16).padStart(2, '0')).join('')
}

function randomToken(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(32))
  return Array.from(bytes).map((b) => b.toString(16).padStart(2, '0')).join('')
}

Deno.serve(withCors(async (req: Request) => {
  if (req.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), {
      status: 405, headers: { 'Content-Type': 'application/json' },
    })
  }

  let body: { serviceNumber?: string; phoneNumber?: string; otp?: string }
  try {
    body = await req.json()
  } catch {
    return new Response(JSON.stringify({ error: 'Invalid request body' }), {
      status: 400, headers: { 'Content-Type': 'application/json' },
    })
  }

  const { serviceNumber, phoneNumber, otp } = body
  if (!serviceNumber || !phoneNumber || !otp) {
    return new Response(JSON.stringify({ error: 'serviceNumber, phoneNumber and otp are required' }), {
      status: 400, headers: { 'Content-Type': 'application/json' },
    })
  }

  // Anti-enumeration: same generic error whether the account exists or not.
  const genericError = () => new Response(JSON.stringify({ error: 'Invalid or expired OTP. Request a new one.' }), {
    status: 400, headers: { 'Content-Type': 'application/json' },
  })

  const { data: profile } = await adminClient
    .from('user_profiles')
    .select('id, phone_number')
    .eq('service_number', serviceNumber)
    .maybeSingle()
  if (!profile) return genericError()

  // Defense in depth: verify phone ownership at OTP verification step too
  const normalizePhone = (phone: string) => phone.replace(/[\s\-\(\)]/g, '').replace(/^\+234/, '0')
  const registeredPhone = normalizePhone(profile.phone_number || '')
  const submittedPhone = normalizePhone(phoneNumber)

  if (registeredPhone !== submittedPhone) {
    console.error(`[verify-password-reset] Phone mismatch for service_number=${serviceNumber}: registered=${registeredPhone}, submitted=${submittedPhone}`)
    return genericError()
  }

  const { data: token } = await adminClient
    .from('password_reset_tokens')
    .select('id, token_hash, phone_number, expires_at, used_at, verified_at, attempt_count, locked_until')
    .eq('user_id', profile.id)
    .is('used_at', null)
    .order('created_at', { ascending: false })
    .limit(1)
    .maybeSingle()
  if (!token) return genericError()

  // Already verified once — force the client back through "request a new
  // code" rather than allowing the same OTP to mint another reset token.
  if (token.verified_at) return genericError()

  if (token.locked_until && new Date(token.locked_until) > new Date()) {
    return new Response(JSON.stringify({ error: 'Too many attempts. Request a new code later.' }), {
      status: 429, headers: { 'Content-Type': 'application/json' },
    })
  }
  if (new Date(token.expires_at) <= new Date()) return genericError()
  if (token.phone_number !== phoneNumber) return genericError()

  const candidateHash = await sha256Hex(otp + profile.id)
  if (candidateHash !== token.token_hash) {
    const nextAttempts = (token.attempt_count ?? 0) + 1
    const lockedUntil = nextAttempts >= MAX_ATTEMPTS
      ? new Date(Date.now() + LOCKOUT_MINUTES * 60_000).toISOString()
      : null
    await adminClient
      .from('password_reset_tokens')
      .update({ attempt_count: nextAttempts, locked_until: lockedUntil })
      .eq('id', token.id)
    return genericError()
  }

  // OTP is correct. Mint the reset-authorization token: random, hashed for
  // storage (same pattern as the OTP itself), short-lived, single-use.
  const resetToken = randomToken()
  const resetTokenHash = await sha256Hex(resetToken)
  const resetTokenExpiresAt = new Date(Date.now() + RESET_TOKEN_TTL_MINUTES * 60_000).toISOString()

  const { error: updateError } = await adminClient
    .from('password_reset_tokens')
    .update({
      verified_at:             new Date().toISOString(),
      reset_token_hash:        resetTokenHash,
      reset_token_expires_at: resetTokenExpiresAt,
    })
    .eq('id', token.id)

  if (updateError) {
    return new Response(JSON.stringify({ error: updateError.message }), {
      status: 500, headers: { 'Content-Type': 'application/json' },
    })
  }

  return new Response(JSON.stringify({ success: true, resetToken }), {
    status: 200, headers: { 'Content-Type': 'application/json' },
  })
}))
