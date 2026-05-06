import { serve } from 'https://deno.land/std@0.177.0/http/server.ts'
import { createClient } from 'https://esm.sh/@supabase/supabase-js@2'

// Security model: This function is registered as a Supabase Auth webhook and is
// NOT exposed as a public HTTP endpoint. Supabase calls it server-side after OTP
// verification completes. No user-facing client can reach this URL directly.
// For defence-in-depth we additionally check that the Authorization header
// carries the service role key, so even if the URL were ever leaked, random
// callers would be rejected.

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers': 'authorization, x-client-info, apikey, content-type',
}

serve(async (req) => {
  // Handle CORS pre-flight
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  try {
    // Verify the caller presents the service role key
    const serviceRoleKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? ''
    const authHeader = req.headers.get('Authorization') ?? ''
    if (!authHeader.includes(serviceRoleKey)) {
      return new Response(
        JSON.stringify({ error: 'Unauthorized' }),
        { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 401 },
      )
    }

    // Parse the Auth webhook payload
    const payload = await req.json()

    // We only care about INSERT events on auth.users
    if (payload.type !== 'INSERT' || payload.table !== 'users' || payload.schema !== 'auth') {
      return new Response(
        JSON.stringify({ success: true, skipped: true }),
        { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 200 },
      )
    }

    const record = payload.record
    const userId: string = record.id
    const phoneNumber: string = record.phone // Already E.164 from Supabase Auth

    if (!userId || !phoneNumber) {
      return new Response(
        JSON.stringify({ error: 'Missing id or phone in record' }),
        { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 400 },
      )
    }

    // Create a service-role Supabase client — bypasses RLS, needed because:
    // 1. The new user's row doesn't exist yet so auth.uid() checks would fail.
    // 2. Updating user_contacts rows owned by other users requires elevated access.
    const supabaseUrl = Deno.env.get('SUPABASE_URL') ?? ''
    const supabase = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false },
    })

    // Step 1 — Insert into public.users
    // name is left empty; the user fills this in during onboarding.
    const { error: insertError } = await supabase
      .from('users')
      .insert({
        id: userId,
        phone_number: phoneNumber,
        name: '',
        created_at: new Date().toISOString(),
        updated_at: new Date().toISOString(),
      })

    if (insertError) {
      // Unique violation (code 23505) means the user row already exists —
      // this can happen if the webhook fires more than once for the same OTP
      // verification. Treat it as a no-op and continue to the linking step.
      if (insertError.code !== '23505') {
        console.error('Failed to insert user:', insertError)
        return new Response(
          JSON.stringify({ error: 'Failed to create user profile' }),
          { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 500 },
        )
      }
    }

    // Step 2 — Auto-link existing user_contacts with the same phone number
    // Any contact row that was added before this person signed up will now be
    // linked to their real auth UUID, enabling live name sync and correct
    // balance attribution going forward.
    const { error: linkError } = await supabase
      .from('user_contacts')
      .update({ linked_user_id: userId })
      .eq('phone_number', phoneNumber)
      .is('linked_user_id', null)

    if (linkError) {
      // Non-fatal: the user row was created successfully. Log and continue —
      // a manual link via the link-contact function can correct this later.
      console.error('Failed to auto-link user_contacts:', linkError)
    }

    return new Response(
      JSON.stringify({ success: true }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 200 },
    )
  } catch (err) {
    console.error('Unexpected error in on-user-signup:', err)
    return new Response(
      JSON.stringify({ error: 'Internal server error' }),
      { headers: { ...corsHeaders, 'Content-Type': 'application/json' }, status: 500 },
    )
  }
})
