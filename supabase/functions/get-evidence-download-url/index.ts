import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.43.4'
import { withCors } from '../_helpers/cors.ts'

Deno.serve(withCors(async (req) => {
  const authHeader = req.headers.get('Authorization')
  if (!authHeader) {
    return new Response(
      JSON.stringify({ error: 'Missing authorization header' }),
      { status: 401, headers: { 'Content-Type': 'application/json' } }
    )
  }

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL') ?? '',
    Deno.env.get('SUPABASE_ANON_KEY') ?? '',
    { global: { headers: { Authorization: authHeader } } }
  )

  try {
    const { data: { user }, error: authError } = await supabase.auth.getUser()
    if (authError || !user) {
      return new Response(
        JSON.stringify({ error: 'Unauthorized' }),
        { status: 401, headers: { 'Content-Type': 'application/json' } }
      )
    }

    // SECURITY FIX: Verify user has access to the evidence
    const { data: profile } = await supabase
      .from('user_profiles')
      .select('role_code, directorate_code, is_platform_owner')
      .eq('id', user.id)
      .single()

    if (!profile) {
      return new Response(JSON.stringify({ error: 'User profile not found' }), {
        status: 403, headers: { 'Content-Type': 'application/json' } }
      )
    }

    const url = new URL(req.url)
    const evidenceId = url.searchParams.get('evidenceId')
    const expiresIn = parseInt(url.searchParams.get('expiresIn') ?? '3600', 10)

    if (!evidenceId) {
      return new Response(
        JSON.stringify({ error: 'Missing evidenceId parameter' }),
        { status: 400, headers: { 'Content-Type': 'application/json' } }
      )
    }

    const { data: record, error: queryError } = await supabase
      .from('evidence')
      .select('storage_path, inspection_id')
      .eq('id', evidenceId)
      .single()

    if (queryError || !record) {
      return new Response(
        JSON.stringify({ error: 'Evidence not found' }),
        { status: 404, headers: { 'Content-Type': 'application/json' } }
      )
    }

    // Check inspection access
    const { data: inspection } = await supabase
      .from('inspections')
      .select('directorate_code, created_by')
      .eq('id', record.inspection_id)
      .single()

    if (!inspection) {
      return new Response(
        JSON.stringify({ error: 'Inspection not found' }),
        { status: 404, headers: { 'Content-Type': 'application/json' } }
      )
    }

    // Only allow download if user is platform owner, admin, or has matching directorate
    const hasAccess = profile.is_platform_owner ||
                      ['platform_owner', 'super_admin', 'admin'].includes(profile.role_code) ||
                      inspection.directorate_code === profile.directorate_code ||
                      inspection.created_by === user.id

    if (!hasAccess) {
      return new Response(
        JSON.stringify({ error: 'Access denied: you do not have permission to download this evidence' }),
        { status: 403, headers: { 'Content-Type': 'application/json' } }
      )
    }

    const { data, error } = await supabase.storage
      .from('evidence')
      .createSignedUrl(record.storage_path, expiresIn)

    if (error || !data) {
      return new Response(
        JSON.stringify({ error: error?.message ?? 'Could not generate download URL' }),
        { status: 400, headers: { 'Content-Type': 'application/json' } }
      )
    }

    return new Response(
      JSON.stringify({ url: data.signedUrl }),
      { headers: { 'Content-Type': 'application/json' } }
    )
  } catch (error) {
    return new Response(
      JSON.stringify({ error: error instanceof Error ? error.message : 'Internal server error' }),
      { status: 500, headers: { 'Content-Type': 'application/json' } }
    )
  }
}))
