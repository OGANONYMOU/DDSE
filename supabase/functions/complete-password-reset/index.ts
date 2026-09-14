// Step 3 of the OTP password reset flow (request-password-reset is step 1,
// verify-password-reset is step 2). Takes the reset-authorization token
// issued by verify-password-reset (never the OTP, never a service number)
// plus the new password. The token alone identifies the user server-side —
// there is no client-supplied user identifier here, so this endpoint cannot
// be used to change an arbitrary account's password without having gone
// through OTP verification first.

import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.43.4'
import { withCors } from '../_helpers/cors.ts'

const SUPABASE_URL     = Deno.env.get('SUPABASE_URL')     ?? ''
const SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''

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

  let body: { resetToken?: string; newPassword?: string }
  try {
    body = await req.json()
  } catch {
    return new Response(JSON.stringify({ error: 'Invalid request body' }), {
      status: 400, headers: { 'Content-Type': 'application/json' },
    })
  }

  const { resetToken, newPassword } = body
  if (!resetToken || !newPassword) {
    return new Response(JSON.stringify({ error: 'resetToken and newPassword are required' }), {
      status: 400, headers: { 'Content-Type': 'application/json' },
    })
  }
  if (newPassword.length < 8) {
    return new Response(JSON.stringify({ error: 'Password must be at least 8 characters.' }), {
      status: 400, headers: { 'Content-Type': 'application/json' },
    })
  }

  const genericError = () => new Response(JSON.stringify({ error: 'Reset session expired or already used. Please start over.' }), {
    status: 400, headers: { 'Content-Type': 'application/json' },
  })

  const resetTokenHash = await sha256Hex(resetToken)

  const { data: token } = await adminClient
    .from('password_reset_tokens')
    .select('id, user_id, used_at, verified_at, reset_token_expires_at')
    .eq('reset_token_hash', resetTokenHash)
    .maybeSingle()

  if (!token) return genericError()
  if (!token.verified_at) return genericError()          // defense in depth — should be impossible
  if (token.used_at) return genericError()                // already consumed — cannot be reused
  if (!token.reset_token_expires_at || new Date(token.reset_token_expires_at) <= new Date()) return genericError()

  // @ts-expect-error runtime method may exist
  const { error: updateError } = await (adminClient.auth as any).admin.updateUserById(token.user_id, { password: newPassword })
  if (updateError) {
    return new Response(JSON.stringify({ error: updateError.message }), {
      status: 500, headers: { 'Content-Type': 'application/json' },
    })
  }

  // Consume the token — cannot be used again for anything, by anyone.
  await adminClient
    .from('password_reset_tokens')
    .update({ used_at: new Date().toISOString() })
    .eq('id', token.id)

  await adminClient
    .from('user_profiles')
    .update({ must_change_password: false })
    .eq('id', token.user_id)

  await adminClient.from('audit_logs').insert({
    action: 'auth.password_change', actor_id: token.user_id,
    metadata: { via: 'otp_reset' },
  })

  return new Response(JSON.stringify({ success: true }), {
    status: 200, headers: { 'Content-Type': 'application/json' },
  })
}))
