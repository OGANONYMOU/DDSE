import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.43.4'
import { withCors } from '../_helpers/cors.ts'

const SUPABASE_URL     = Deno.env.get('SUPABASE_URL')     ?? ''
const SERVICE_ROLE_KEY = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''

const adminClient = createClient(SUPABASE_URL, SERVICE_ROLE_KEY)

Deno.serve(withCors(async (req: Request) => {
  if (req.method !== 'GET' && req.method !== 'POST') {
    return new Response(JSON.stringify({ error: 'Method not allowed' }), {
      status: 405, headers: { 'Content-Type': 'application/json' },
    })
  }

  let slug: string | null = null
  if (req.method === 'GET') {
    const url = new URL(req.url)
    slug = url.searchParams.get('slug')
  } else {
    try {
      const body = await req.json()
      slug = body.slug
    } catch {
      // pass
    }
  }

  if (!slug) {
    return new Response(JSON.stringify({ error: 'slug parameter is required' }), {
      status: 400, headers: { 'Content-Type': 'application/json' },
    })
  }

  // Fetch publication record
  const { data: pub, error: pubError } = await adminClient
    .from('report_publications')
    .select('id, report_id, public_slug, published_at, expires_at, revoked_at, download_count')
    .eq('public_slug', slug)
    .maybeSingle()

  if (pubError || !pub) {
    return new Response(JSON.stringify({ error: 'Published report not found or link has expired.' }), {
      status: 404, headers: { 'Content-Type': 'application/json' },
    })
  }

  // Check revocation and expiration
  if (pub.revoked_at) {
    return new Response(JSON.stringify({ error: 'This report publication link has been revoked.' }), {
      status: 410, headers: { 'Content-Type': 'application/json' },
    })
  }

  if (pub.expires_at && new Date(pub.expires_at) <= new Date()) {
    return new Response(JSON.stringify({ error: 'This report publication link has expired.' }), {
      status: 410, headers: { 'Content-Type': 'application/json' },
    })
  }

  // Load target report and verify security compliance
  const { data: report, error: reportError } = await adminClient
    .from('reports')
    .select('id, title, summary, content, status, classification, created_at')
    .eq('id', pub.report_id)
    .maybeSingle()

  if (reportError || !report) {
    return new Response(JSON.stringify({ error: 'Report not available.' }), {
      status: 404, headers: { 'Content-Type': 'application/json' },
    })
  }

  if ((report.status || '').toLowerCase() !== 'approved' || (report.classification || '').toUpperCase() !== 'UNCLASSIFIED') {
    return new Response(JSON.stringify({ error: 'Report is no longer eligible for public access.' }), {
      status: 403, headers: { 'Content-Type': 'application/json' },
    })
  }

  // Increment download count asynchronously via RPC or direct update
  await adminClient.rpc('increment_report_download_count', { p_slug: slug }).catch(() => {})

  // Return sanitized public report payload
  return new Response(JSON.stringify({
    success: true,
    report: {
      title: report.title,
      summary: report.summary,
      content: report.content,
      classification: 'UNCLASSIFIED',
      publishedAt: pub.published_at,
    },
  }), {
    status: 200, headers: { 'Content-Type': 'application/json' },
  })
}))
