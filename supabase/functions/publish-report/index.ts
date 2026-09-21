import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.43.4'
import { withCors } from '../_helpers/cors.ts'

const SUPABASE_URL     = Deno.env.get('SUPABASE_URL')     ?? ''
const SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''

const adminClient = createClient(SUPABASE_URL, SERVICE_ROLE_KEY)

function randomSlug(): string {
  const bytes = crypto.getRandomValues(new Uint8Array(16))
  return Array.from(bytes).map((b) => b.toString(16).padStart(2, '0')).join('')
}

Deno.serve(withCors(async (req: Request) => {
  if (req.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), {
      status: 405, headers: { 'Content-Type': 'application/json' },
    })
  }

  const authHeader = req.headers.get('authorization') ?? ''
  if (!authHeader.startsWith('Bearer ')) {
    return new Response(JSON.stringify({ error: 'Missing or invalid authorization header' }), {
      status: 401, headers: { 'Content-Type': 'application/json' },
    })
  }

  const token = authHeader.replace('Bearer ', '')
  const { data: { user }, error: userError } = await adminClient.auth.getUser(token)
  if (userError || !user) {
    return new Response(JSON.stringify({ error: 'Unauthorized' }), {
      status: 401, headers: { 'Content-Type': 'application/json' },
    })
  }

  // Retrieve user profile and verify authorization
  const { data: profile } = await adminClient
    .from('user_profiles')
    .select('id, status, role_code, is_platform_owner')
    .eq('id', user.id)
    .single()

  if (!profile || profile.status !== 'active') {
    return new Response(JSON.stringify({ error: 'Forbidden: Account is inactive or suspended' }), {
      status: 403, headers: { 'Content-Type': 'application/json' },
    })
  }

  const isAuthorized = profile.is_platform_owner || ['platform_owner', 'super_admin', 'admin', 'director'].includes(profile.role_code)
  if (!isAuthorized) {
    return new Response(JSON.stringify({ error: 'Forbidden: Insufficient privileges to publish reports' }), {
      status: 403, headers: { 'Content-Type': 'application/json' },
    })
  }

  let body: { reportId?: string; expiresInDays?: number }
  try {
    body = await req.json()
  } catch {
    return new Response(JSON.stringify({ error: 'Invalid JSON request body' }), {
      status: 400, headers: { 'Content-Type': 'application/json' },
    })
  }

  const { reportId, expiresInDays } = body
  if (!reportId) {
    return new Response(JSON.stringify({ error: 'reportId is required' }), {
      status: 400, headers: { 'Content-Type': 'application/json' },
    })
  }

  // Fetch report details
  const { data: report, error: reportError } = await adminClient
    .from('reports')
    .select('id, title, status, classification, content')
    .eq('id', reportId)
    .maybeSingle()

  if (reportError || !report) {
    return new Response(JSON.stringify({ error: 'Report not found' }), {
      status: 404, headers: { 'Content-Type': 'application/json' },
    })
  }

  // VERIFY SECURITY POLICY: Workflow status must be Approved AND classification must be UNCLASSIFIED
  const normStatus = (report.status || '').toLowerCase()
  const normClassification = (report.classification || '').toUpperCase()

  if (normStatus !== 'approved') {
    return new Response(JSON.stringify({ error: 'Security Violation: Only Approved reports may be published.' }), {
      status: 400, headers: { 'Content-Type': 'application/json' },
    })
  }

  if (normClassification !== 'UNCLASSIFIED') {
    return new Response(JSON.stringify({ error: 'Security Violation: Only UNCLASSIFIED reports may be published to the DHQ Website.' }), {
      status: 400, headers: { 'Content-Type': 'application/json' },
    })
  }

  // Generate unique public slug
  const publicSlug = randomSlug()
  let expiresAt: string | null = null
  if (expiresInDays && expiresInDays > 0) {
    expiresAt = new Date(Date.now() + expiresInDays * 24 * 60 * 60 * 1000).toISOString()
  }

  // Insert publication record
  const { data: pub, error: pubError } = await adminClient
    .from('report_publications')
    .insert({
      report_id: report.id,
      public_slug: publicSlug,
      published_by: user.id,
      published_at: new Date().toISOString(),
      expires_at: expiresAt,
    })
    .select()
    .single()

  if (pubError) {
    return new Response(JSON.stringify({ error: pubError.message }), {
      status: 500, headers: { 'Content-Type': 'application/json' },
    })
  }

  // Log audit event
  await adminClient.from('audit_logs').insert({
    action: 'report.published',
    actor_id: user.id,
    entity_type: 'report_publication',
    entity_id: pub.id,
    metadata: {
      report_id: report.id,
      public_slug: publicSlug,
      title: report.title,
    },
    created_at: new Date().toISOString(),
  })

  return new Response(JSON.stringify({
    success: true,
    publication: pub,
    publicUrl: `/public/reports/${publicSlug}`,
  }), {
    status: 200, headers: { 'Content-Type': 'application/json' },
  })
}))
