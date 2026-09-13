// Step 2 of the OTP password reset flow (request-password-reset is step 1).
// This function never previously existed — src/lib/api.ts's
// verifyOTPAndResetPassword() has always called a 404. It verifies the OTP
// hash stored by request-password-reset, applies basic attempt-lockout, and
// on success sets the new password via the Admin API.
//
// Note: this closes the verification half of the flow. The dispatch half
// (request-password-reset) still only console.logs the OTP rather than
// sending a real SMS — that requires a provider (Twilio/Termii) and
// credentials this environment doesn't have configured.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.43.4'
import { withCors } from '../_helpers/cors.ts'

const SUPABASE_URL     = Deno.env.get('SUPABASE_URL')     ?? ''
const SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
const MAX_ATTEMPTS = 5
const LOCKOUT_MINUTES = 30

const adminClient = createClient(SUPABASE_URL, SERVICE_ROLE_KEY)

async function sha256Hex(value: string): Promise<string> {
  const hash = await crypto.subtle.digest('SHA-256', new TextEncoder().encode(value))
  return Array.from(new Uint8Array(hash)).map((b) => b.toString(16).padStart(2, '0')).join('')
}

Deno.serve(withCors(async (req: Request) => {
  if (req.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), {
      status: 405, headers: { 'Content-Type': 'application/json' },
    })
  }

  let body: { serviceNumber?: string; phoneNumber?: string; otp?: string; newPassword?: string }
  try {
    body = await req.json()
  } catch {
    return new Response(JSON.stringify({ error: 'Invalid request body' }), {
      status: 400, headers: { 'Content-Type': 'application/json' },
    })
  }

  const { serviceNumber, phoneNumber, otp, newPassword } = body
  if (!serviceNumber || !phoneNumber || !otp || !newPassword) {
    return new Response(JSON.stringify({ error: 'serviceNumber, phoneNumber, otp and newPassword are required' }), {
      status: 400, headers: { 'Content-Type': 'application/json' },
    })
  }
  if (newPassword.length < 8) {
    return new Response(JSON.stringify({ error: 'Password must be at least 8 characters.' }), {
      status: 400, headers: { 'Content-Type': 'application/json' },
    })
  }

  // Anti-enumeration: same generic error whether the account exists or not.
  const genericError = () => new Response(JSON.stringify({ error: 'Invalid or expired OTP. Request a new one.' }), {
    status: 400, headers: { 'Content-Type': 'application/json' },
  })

  const { data: profile } = await adminClient
    .from('user_profiles')
    .select('id')
    .eq('service_number', serviceNumber)
    .maybeSingle()
  if (!profile) return genericError()

  const { data: token } = await adminClient
    .from('password_reset_tokens')
    .select('id, token_hash, phone_number, expires_at, used_at, attempt_count, locked_until')
    .eq('user_id', profile.id)
    .is('used_at', null)
    .order('created_at', { ascending: false })
    .limit(1)
    .maybeSingle()
  if (!token) return genericError()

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

  // @ts-expect-error runtime method may exist
  const { error: updateError } = await (adminClient.auth as any).admin.updateUserById(profile.id, { password: newPassword })
  if (updateError) {
    return new Response(JSON.stringify({ error: updateError.message }), {
      status: 500, headers: { 'Content-Type': 'application/json' },
    })
  }

  await adminClient
    .from('password_reset_tokens')
    .update({ used_at: new Date().toISOString() })
    .eq('id', token.id)

  await adminClient
    .from('user_profiles')
    .update({ must_change_password: false })
    .eq('id', profile.id)

  await adminClient.from('audit_logs').insert({
    action: 'auth.password_change', actor_id: profile.id,
    metadata: { via: 'otp_reset' },
  })

  return new Response(JSON.stringify({ success: true }), {
    status: 200, headers: { 'Content-Type': 'application/json' },
  })
}))
