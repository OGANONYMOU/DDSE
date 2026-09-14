import { createClient } from 'https://esm.sh/@supabase/supabase-js@2.43.4'
import { withCors } from '../_helpers/cors.ts'

Deno.serve(withCors(async (req) => {
  const authHeader = req.headers.get('Authorization')
  if (!authHeader) {
    return new Response(JSON.stringify({ error: 'Missing authorization header' }), {
      status: 401,
      headers: { 'Content-Type': 'application/json' },
    })
  }

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL') ?? '',
    Deno.env.get('SUPABASE_ANON_KEY') ?? '',
    { global: { headers: { Authorization: authHeader } } }
  )

  try {
    const { data: { user }, error: authError } = await supabase.auth.getUser()
    if (authError || !user) {
      return new Response(JSON.stringify({ error: 'Unauthorized' }), {
        status: 401,
        headers: { 'Content-Type': 'application/json' },
      })
    }

    const url = new URL(req.url)
    const moduleCode = url.searchParams.get('moduleCode')
    const targetId = url.searchParams.get('targetId') // optional: per-target question override

    if (!moduleCode) {
      return new Response(JSON.stringify({ error: 'Missing moduleCode' }), {
        status: 400,
        headers: { 'Content-Type': 'application/json' },
      })
    }

    const { data, error } = await supabase
      .from('modules')
      .select('code, title, description, classification, version, updated_at, template, template_edit_granted')
      .eq('code', moduleCode)
      .maybeSingle()

    if (error) {
      return new Response(JSON.stringify({ error: error.message }), {
        status: 400,
        headers: { 'Content-Type': 'application/json' },
      })
    }

    if (!data) {
      return new Response(JSON.stringify({ error: 'Module not found' }), {
        status: 404,
        headers: { 'Content-Type': 'application/json' },
      })
    }

    // If a target was given, an override for this (module, target) pair takes
    // precedence over the module's default template — falls back silently
    // when no override row exists, so most (target, area) pairs simply use
    // the shared area-level template with no extra admin work required.
    if (targetId) {
      const { data: override } = await supabase
        .from('module_target_templates')
        .select('template, version, updated_at, template_edit_granted')
        .eq('module_code', moduleCode)
        .eq('target_id', targetId)
        .maybeSingle()

      if (override) {
        return new Response(JSON.stringify({
          id: data.code,
          moduleCode: data.code,
          targetId,
          title: data.title,
          description: data.description ?? '',
          classification: data.classification ?? 'general',
          version: override.version ?? 1,
          updatedAt: override.updated_at ? new Date(override.updated_at).getTime() : undefined,
          template: override.template ?? { sections: [] },
          templateEditGranted: override.template_edit_granted === true,
          isTargetOverride: true,
        }), {
          headers: { 'Content-Type': 'application/json' },
        })
      }
    }

    return new Response(JSON.stringify({
      id: data.code,
      moduleCode: data.code,
      targetId: targetId || undefined,
      title: data.title,
      description: data.description ?? '',
      classification: data.classification ?? 'general',
      version: data.version ?? 1,
      updatedAt: data.updated_at ? new Date(data.updated_at).getTime() : undefined,
      template: data.template ?? { sections: [] },
      templateEditGranted: data.template_edit_granted === true,
      isTargetOverride: false,
    }), {
      headers: { 'Content-Type': 'application/json' },
    })
  } catch (error) {
    return new Response(
      JSON.stringify({ error: error instanceof Error ? error.message : 'Internal server error' }),
      { status: 500, headers: { 'Content-Type': 'application/json' } }
    )
  }
}))
