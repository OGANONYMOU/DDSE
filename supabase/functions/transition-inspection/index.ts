import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.43.4'
import { withCors } from '../_helpers/cors.ts'

const ALLOWED_STATUSES = new Set([
  'draft',
  'in_progress',
  'submitted',
  'under_review',
  'approved',
  'completed',
  'rejected',
  'correction_required',
])

Deno.serve(withCors(async (req) => {
  if (req.method !== 'POST') {
    return new Response('Method not allowed', { status: 405 })
  }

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

    const { inspectionId, toStatus, comments } = await req.json()

    if (!inspectionId || !toStatus) {
      return new Response(
        JSON.stringify({ error: 'Missing inspectionId or toStatus' }),
        { status: 400, headers: { 'Content-Type': 'application/json' } }
      )
    }

    if (!ALLOWED_STATUSES.has(toStatus)) {
      return new Response(
        JSON.stringify({ error: 'Invalid inspection status' }),
        { status: 400, headers: { 'Content-Type': 'application/json' } }
      )
    }

    const reviewNote = typeof comments === 'string' ? comments.trim() : ''
    if ((toStatus === 'rejected' || toStatus === 'correction_required') && !reviewNote) {
      return new Response(
        JSON.stringify({ error: 'A review note is required for declined or correction-required evaluations.' }),
        { status: 400, headers: { 'Content-Type': 'application/json' } }
      )
    }

    const { data: inspection, error: fetchError } = await supabase
      .from('inspections')
      .select('status, created_by')
      .eq('id', inspectionId)
      .single()

    if (fetchError || !inspection) {
      return new Response(
        JSON.stringify({ error: 'Inspection not found' }),
        { status: 404, headers: { 'Content-Type': 'application/json' } }
      )
    }

    const { data: profile } = await supabase
      .from('user_profiles')
      .select('is_platform_owner, role_code')
      .eq('id', user.id)
      .single()

    const isOwner = inspection.created_by === user.id
    const isAdmin = profile?.is_platform_owner === true ||
      profile?.role_code === 'platform_owner' ||
      profile?.role_code === 'super_admin'

    if (!isOwner && !isAdmin) {
      return new Response(
        JSON.stringify({ error: 'Forbidden' }),
        { status: 403, headers: { 'Content-Type': 'application/json' } }
      )
    }

    const reviewStatuses = new Set(['under_review', 'approved', 'rejected', 'correction_required', 'completed'])
    if (reviewStatuses.has(toStatus) && !isAdmin) {
      return new Response(
        JSON.stringify({ error: 'Only super admins can review submitted inspections.' }),
        { status: 403, headers: { 'Content-Type': 'application/json' } }
      )
    }

    const { error: updateError } = await supabase
      .from('inspections')
      .update({ status: toStatus, updated_at: new Date().toISOString() })
      .eq('id', inspectionId)

    if (updateError) {
      return new Response(
        JSON.stringify({ error: updateError.message }),
        { status: 400, headers: { 'Content-Type': 'application/json' } }
      )
    }

    if (reviewNote) {
      await supabase.from('review_comments').insert({
        inspection_id: inspectionId,
        user_id: user.id,
        body: reviewNote,
      })
    }

    // Only the statuses with a matching entry in the frontend's AuditAction
    // taxonomy (src/services/auditLogger.ts) are logged here, to avoid
    // writing action strings the audit UI doesn't know how to label.
    const auditAction = toStatus === 'submitted' ? 'inspection.submitted'
      : toStatus === 'approved' ? 'inspection.approved'
      : toStatus === 'rejected' ? 'inspection.rejected'
      : null
    if (auditAction) {
      await supabase.from('audit_logs').insert({
        action: auditAction, actor_id: user.id,
        entity_type: 'inspection', entity_id: inspectionId,
        metadata: { toStatus, hasReviewNote: Boolean(reviewNote) },
      })
    }

    return new Response(
      JSON.stringify({ success: true, status: toStatus }),
      { headers: { 'Content-Type': 'application/json' } }
    )
  } catch (error) {
    return new Response(
      JSON.stringify({ error: error instanceof Error ? error.message : 'Internal server error' }),
      { status: 500, headers: { 'Content-Type': 'application/json' } }
    )
  }
}))
