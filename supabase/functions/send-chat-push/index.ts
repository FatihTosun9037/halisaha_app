import { createClient } from 'npm:@supabase/supabase-js@2'
import { JWT } from 'npm:google-auth-library@9'

type NotificationRecord = {
  user_id?: string
  match_id?: string
  match_title?: string
  sender_name?: string
  body?: string
}

Deno.serve(async (request) => {
  const serviceAccount = Deno.env.get('FIREBASE_SERVICE_ACCOUNT')
  if (!serviceAccount) {
    return new Response('Firebase hesabı tanımlı değil.', { status: 200 })
  }

  const payload = await request.json()
  const record = payload.record as NotificationRecord | undefined
  const userId = record?.user_id
  if (!userId) return new Response('Kayıt yok.', { status: 200 })

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL') ?? '',
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
  )
  const { data: tokens } = await supabase
    .from('device_tokens')
    .select('token')
    .eq('user_id', userId)

  const account = JSON.parse(serviceAccount) as {
    client_email: string
    private_key: string
    project_id: string
  }
  const accessToken = await new JWT({
    email: account.client_email,
    key: account.private_key,
    scopes: ['https://www.googleapis.com/auth/firebase.messaging'],
  }).getAccessToken()

  const title = record?.match_title || 'Maç'
  const body = `${record?.sender_name || 'Oyuncu'}: ${record?.body || ''}`
  await Promise.all(
    (tokens ?? []).map((row) =>
      fetch(
        `https://fcm.googleapis.com/v1/projects/${account.project_id}/messages:send`,
        {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${accessToken.token}`,
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            message: {
              token: row.token,
              notification: { title, body },
              data: {
                match_id: record?.match_id ?? '',
                match_title: title,
              },
            },
          }),
        },
      ),
    ),
  )

  return new Response('ok', { status: 200 })
})
