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

  const supabaseUrl = Deno.env.get('SUPABASE_URL')!
  const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!

  let body: Record<string, string>
  try {
    body = await req.json()
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400)
  }

  const authHeader = req.headers.get('Authorization') ?? ''

  // -------------------------------------------------------------------------
  // Flow 2: Auto-link by phone (service role, called from on-user-signup)
  // -------------------------------------------------------------------------
  if ('phone_number' in body) {
    // Verify the caller is using the service role key
    if (authHeader !== `Bearer ${serviceRoleKey}`) {
      return jsonResponse({ error: 'Forbidden' }, 403)
    }

    const { phone_number, linked_user_id } = body

    if (!phone_number || !linked_user_id) {
      return jsonResponse({ error: 'phone_number and linked_user_id are required' }, 400)
    }

    const serviceClient = createClient(supabaseUrl, serviceRoleKey)

    // Verify linked_user_id exists in public.users
    const { data: targetUser, error: userErr } = await serviceClient
      .from('users')
      .select('id')
      .eq('id', linked_user_id)
      .maybeSingle()

    if (userErr) {
      return jsonResponse({ error: userErr.message }, 500)
    }
    if (!targetUser) {
      return jsonResponse({ error: 'linked_user_id not found in users' }, 404)
    }

    // Update all matching contacts that are not yet linked
    const { data: updated, error: updateErr } = await serviceClient
      .from('user_contacts')
      .update({ linked_user_id })
      .eq('phone_number', phone_number)
      .is('linked_user_id', null)
      .select('id')

    if (updateErr) {
      return jsonResponse({ error: updateErr.message }, 500)
    }

    return jsonResponse({ success: true, updated_count: updated?.length ?? 0 })
  }

  // -------------------------------------------------------------------------
  // Flow 1: Manual link (owner confirms a match)
  // -------------------------------------------------------------------------
  if ('contact_id' in body) {
    const { contact_id, linked_user_id } = body

    if (!contact_id || !linked_user_id) {
      return jsonResponse({ error: 'contact_id and linked_user_id are required' }, 400)
    }

    // Extract the caller's JWT and create a user-scoped client (RLS enforced)
    const jwt = authHeader.startsWith('Bearer ') ? authHeader.slice(7) : ''
    if (!jwt) {
      return jsonResponse({ error: 'Missing Authorization header' }, 401)
    }

    const userClient = createClient(supabaseUrl, serviceRoleKey, {
      global: { headers: { Authorization: `Bearer ${jwt}` } },
      auth: { persistSession: false },
    })

    // Resolve the caller's user id from the JWT
    const { data: { user }, error: authErr } = await userClient.auth.getUser()
    if (authErr || !user) {
      return jsonResponse({ error: 'Invalid or expired token' }, 401)
    }

    // Verify the caller owns the contact (RLS will also block this, but we
    // return a clear 403 rather than a generic 404/RLS error)
    const { data: contact, error: contactErr } = await userClient
      .from('user_contacts')
      .select('id, owner_user_id')
      .eq('id', contact_id)
      .maybeSingle()

    if (contactErr) {
      return jsonResponse({ error: contactErr.message }, 500)
    }
    if (!contact) {
      return jsonResponse({ error: 'Contact not found' }, 404)
    }
    if (contact.owner_user_id !== user.id) {
      return jsonResponse({ error: 'Forbidden: you do not own this contact' }, 403)
    }

    // Verify linked_user_id exists in public.users (use service client — users
    // table RLS only allows reading your own row, so we need elevated access)
    const serviceClient = createClient(supabaseUrl, serviceRoleKey)
    const { data: targetUser, error: userErr } = await serviceClient
      .from('users')
      .select('id')
      .eq('id', linked_user_id)
      .maybeSingle()

    if (userErr) {
      return jsonResponse({ error: userErr.message }, 500)
    }
    if (!targetUser) {
      return jsonResponse({ error: 'linked_user_id not found in users' }, 404)
    }

    // Set linked_user_id on the contact
    const { error: updateErr } = await serviceClient
      .from('user_contacts')
      .update({ linked_user_id })
      .eq('id', contact_id)

    if (updateErr) {
      return jsonResponse({ error: updateErr.message }, 500)
    }

    return jsonResponse({ success: true })
  }

  // Neither flow matched
  return jsonResponse(
    { error: 'Request body must contain either contact_id or phone_number' },
    400,
  )
})
