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
    Deno.env.get('SUPABASE_URL') || '',
    Deno.env.get('SUPABASE_ANON_KEY') || '',
    { global: { headers: { Authorization: authHeader } } }
  )

  try {
    const { data: { user }, error: authError } = await supabase.auth.getUser()
    if (authError || !user) {
      return new Response(JSON.stringify({ error: 'Unauthorized' }), {
        status: 401, headers: { 'Content-Type': 'application/json' },
      })
    }

    const url = new URL(req.url)
    const targetGroup = url.searchParams.get('group') || url.searchParams.get('category')

    let query = supabase
      .from('evaluation_targets')
      .select('id, category, code, name, display_order')

    if (targetGroup) {
      query = query.eq('category', targetGroup)
    }

    const { data, error } = await query
      .order('category', { ascending: true })
      .order('display_order', { ascending: true })

    if (error) {
      return new Response(JSON.stringify({ error: error.message }), {
        status: 400, headers: { 'Content-Type': 'application/json' },
      })
    }

    const targets = (data || []).map((t) => ({
      id: t.id,
      category: t.category,
      code: t.code,
      name: t.name,
      displayOrder: t.display_order,
    }))

    return new Response(JSON.stringify(targets), {
      headers: { 'Content-Type': 'application/json' },
    })
  } catch (error) {
    return new Response(
      JSON.stringify({ error: error instanceof Error ? error.message : 'Internal server error' }),
      { status: 500, headers: { 'Content-Type': 'application/json' } }
    )
  }
}))
