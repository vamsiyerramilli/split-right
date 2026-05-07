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

interface LedgerEntryPayload {
  id: string
  from_user_id: string | null
  from_contact_id: string | null
  to_user_id: string | null
  to_contact_id: string | null
  amount: number
  currency: string
  entry_type: string
  expense_id: string | null
  created_by_user_id: string | null
  note: string | null
  expense_title: string | null
}

interface PushToken {
  id: string
  token: string
  platform: string
}

serve(async (req) => {
  if (req.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }

  if (req.method !== 'POST') {
    return jsonResponse({ error: 'Method not allowed' }, 405)
  }

  // --- Validate trigger secret ---
  const triggerSecret = Deno.env.get('TRIGGER_SECRET')
  const incomingSecret = req.headers.get('X-Trigger-Secret')
  if (!triggerSecret || incomingSecret !== triggerSecret) {
    return jsonResponse({ error: 'Unauthorized' }, 401)
  }

  // --- Parse body ---
  let entry: LedgerEntryPayload
  try {
    entry = await req.json()
  } catch {
    return jsonResponse({ error: 'Invalid JSON body' }, 400)
  }

  // --- Only process expense_split entries to registered users ---
  if (entry.entry_type !== 'expense_split') {
    return jsonResponse({ skipped: true, reason: 'not an expense_split entry' })
  }
  if (!entry.to_user_id) {
    return jsonResponse({ skipped: true, reason: 'to_user_id is null (contact, not registered user)' })
  }

  // --- Check Firebase config ---
  const firebaseProjectId = Deno.env.get('FIREBASE_PROJECT_ID')
  const firebaseAccessToken = Deno.env.get('FIREBASE_ACCESS_TOKEN')
  if (!firebaseProjectId || !firebaseAccessToken) {
    console.warn('notify-ledger-entry: FIREBASE_PROJECT_ID or FIREBASE_ACCESS_TOKEN not set — skipping push notification')
    return jsonResponse({ skipped: true, reason: 'Firebase not configured' })
  }

  // --- Look up push tokens for the recipient ---
  const supabase = createClient(
    Deno.env.get('SUPABASE_URL')!,
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')!,
  )

  const { data: tokens, error: tokensError } = await supabase
    .from('push_tokens')
    .select('id, token, platform')
    .eq('user_id', entry.to_user_id)

  if (tokensError) {
    console.error('notify-ledger-entry: failed to fetch push tokens:', tokensError.message)
    return jsonResponse({ error: 'Failed to fetch push tokens' }, 500)
  }

  if (!tokens || tokens.length === 0) {
    return jsonResponse({ skipped: true, reason: 'no push tokens for recipient' })
  }

  // --- Build notification content ---
  const title = entry.expense_title
    ? `New expense: ${entry.expense_title}`
    : 'New expense'
  const body = `You owe ₹${Number(entry.amount).toFixed(2)}`

  const fcmUrl = `https://fcm.googleapis.com/v1/projects/${firebaseProjectId}/messages:send`

  // --- Send to each token concurrently ---
  const staleTokenIds: string[] = []

  await Promise.all(
    (tokens as PushToken[]).map(async (pushToken) => {
      const message = {
        message: {
          token: pushToken.token,
          notification: {
            title,
            body,
          },
          data: {
            type: 'expense_split',
            expense_id: entry.expense_id ?? '',
            from_user_id: entry.from_user_id ?? '',
            from_contact_id: entry.from_contact_id ?? '',
            amount: Number(entry.amount).toFixed(2),
          },
        },
      }

      try {
        const resp = await fetch(fcmUrl, {
          method: 'POST',
          headers: {
            'Content-Type': 'application/json',
            Authorization: `Bearer ${firebaseAccessToken}`,
          },
          body: JSON.stringify(message),
        })

        if (resp.status === 404) {
          // Token is invalid or expired — mark for deletion
          console.warn(`notify-ledger-entry: FCM token invalid/expired (404), scheduling deletion for token id ${pushToken.id}`)
          staleTokenIds.push(pushToken.id)
        } else if (!resp.ok) {
          const errText = await resp.text()
          console.error(`notify-ledger-entry: FCM error ${resp.status} for token id ${pushToken.id}:`, errText)
        }
      } catch (err) {
        console.error(`notify-ledger-entry: fetch error for token id ${pushToken.id}:`, err)
      }
    }),
  )

  // --- Clean up stale tokens ---
  if (staleTokenIds.length > 0) {
    const { error: deleteError } = await supabase
      .from('push_tokens')
      .delete()
      .in('id', staleTokenIds)

    if (deleteError) {
      console.error('notify-ledger-entry: failed to delete stale tokens:', deleteError.message)
    }
  }

  return jsonResponse({ success: true, sent: tokens.length - staleTokenIds.length, stale_removed: staleTokenIds.length })
})
