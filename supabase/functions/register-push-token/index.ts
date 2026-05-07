import { serve } from 'https://deno.land/std@0.177.0/http/server.ts'
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

function jsonResponse(body: unknown, status = 200) {
  return new Response(JSON.stringify(body), {
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
    status,
  })
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405)
  }

  // --- Auth ---
  const authHeader = req.headers.get('Authorization')
  if (!authHeader) {
    return jsonResponse({ error: 'Missing Authorization header' }, 401)
  }

  // Use the user's JWT so RLS is enforced — users can only write their own tokens
  const supabase = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_ANON_KEY')!,
    { global: { headers: { Authorization: authHeader } } },
  )

  // Verify the token and get the user
  const supabaseAdmin = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
  )

  const { data: { user }, error: authError } = await supabaseAdmin.auth.getUser(
    authHeader.replace('Bearer ', ''),
  )
  if (authError || !user) {
    return jsonResponse({ error: 'Unauthorized' }, 401)
  }

  // --- Parse body ---
  let body: { token?: unknown; platform?: unknown }
  try {
    body = await req.json()
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400)
  }

  const { token, platform } = body

  // --- Validate ---
  if (!token || typeof token !== 'string' || token.trim() === '') {
    return jsonResponse({ error: 'token must be a non-empty string' }, 400)
  }
  if (platform !== 'ios' && platform !== 'android') {
    return jsonResponse({ error: 'platform must be "ios" or "android"' }, 400)
  }

  // --- Upsert push token ---
  // onConflict on (user_id, token) — update created_at as a heartbeat
  const { error: upsertError } = await supabase
    .from('push_tokens')
    .upsert(
      {
        user_id: user.id,
        token: token.trim(),
        platform,
        created_at: new Date().toISOString(),
      },
      { onConflict: 'user_id,token' },
    )

  if (upsertError) {
    return jsonResponse({ error: 'Failed to register push token', details: upsertError.message }, 500)
  }

  return jsonResponse({ success: true })
})
