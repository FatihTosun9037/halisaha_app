import { createClient } from 'npm:@supabase/supabase-js@2'
import { JWT } from 'npm:google-auth-library@9'

// Bu uç yalnızca chat_notifications INSERT webhook'u tarafından çağrılır.
// Webhook, Dashboard -> Database -> Webhooks ekranında şu header ile kurulmalı:
//   x-webhook-secret: <CHAT_PUSH_WEBHOOK_SECRET değeri>
// Gizli değer: supabase secrets set CHAT_PUSH_WEBHOOK_SECRET=<uzun-rastgele-metin>
//
// Gövdedeki alanlara güvenilmez. Yalnızca bildirim kimliği alınır; içerik
// service role ile veritabanından yeniden okunur. Böylece header sızsa bile
// var olmayan bir bildirim uydurulamaz.

type WebhookPayload = {
  type?: string
  table?: string
  record?: { id?: string }
}

const encoder = new TextEncoder()

function safeEqual(a: string, b: string): boolean {
  const left = encoder.encode(a)
  const right = encoder.encode(b)
  if (left.length !== right.length) return false
  let diff = 0
  for (let i = 0; i < left.length; i++) diff |= left[i] ^ right[i]
  return diff === 0
}

const MAX_PREVIEW = 120

Deno.serve(async (request) => {
  if (request.method !== 'POST') {
    return new Response('Yöntem desteklenmiyor.', { status: 405 })
  }

  const expectedSecret = Deno.env.get('CHAT_PUSH_WEBHOOK_SECRET')
  if (!expectedSecret) {
    console.error('CHAT_PUSH_WEBHOOK_SECRET tanımlı değil; istek reddedildi.')
    return new Response('Yapılandırma eksik.', { status: 500 })
  }
  const givenSecret = request.headers.get('x-webhook-secret') ?? ''
  if (!safeEqual(givenSecret, expectedSecret)) {
    return new Response('Yetkisiz.', { status: 401 })
  }

  const serviceAccount = Deno.env.get('FIREBASE_SERVICE_ACCOUNT')
  if (!serviceAccount) {
    return new Response('Firebase hesabı tanımlı değil.', { status: 200 })
  }

  let payload: WebhookPayload
  try {
    payload = (await request.json()) as WebhookPayload
  } catch {
    return new Response('Geçersiz gövde.', { status: 400 })
  }
  if (payload.table && payload.table !== 'chat_notifications') {
    return new Response('Beklenmeyen tablo.', { status: 400 })
  }
  const notificationId = payload.record?.id
  if (!notificationId) return new Response('Kayıt yok.', { status: 200 })

  const supabase = createClient(
    Deno.env.get('SUPABASE_URL') ?? '',
    Deno.env.get('SUPABASE_SERVICE_ROLE_KEY') ?? '',
  )

  const { data: notification, error: notificationError } = await supabase
    .from('chat_notifications')
    .select('user_id, match_id, match_title, sender_name, body, read_at')
    .eq('id', notificationId)
    .maybeSingle()
  if (notificationError) {
    console.error('Bildirim okunamadı:', notificationError.message)
    return new Response('Bildirim okunamadı.', { status: 500 })
  }
  if (!notification || notification.read_at) {
    return new Response('Gönderilecek bildirim yok.', { status: 200 })
  }

  const { data: tokens, error: tokenError } = await supabase
    .from('device_tokens')
    .select('token')
    .eq('user_id', notification.user_id)
  if (tokenError) {
    console.error('Jetonlar okunamadı:', tokenError.message)
    return new Response('Jetonlar okunamadı.', { status: 500 })
  }
  if (!tokens || tokens.length === 0) {
    return new Response('Jeton yok.', { status: 200 })
  }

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

  const title = notification.match_title || 'Maç'
  const rawBody = notification.body ?? ''
  const preview = rawBody.length > MAX_PREVIEW
    ? `${rawBody.slice(0, MAX_PREVIEW - 3)}...`
    : rawBody
  const body = `${notification.sender_name || 'Oyuncu'}: ${preview}`

  const staleTokens: string[] = []
  await Promise.all(
    tokens.map(async (row) => {
      const response = await fetch(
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
                match_id: notification.match_id ?? '',
                match_title: title,
              },
            },
          }),
        },
      )
      if (response.ok) return
      const text = await response.text()
      // Uygulama silinmiş ya da jeton yenilenmişse FCM 404 UNREGISTERED döner.
      if (response.status === 404 || text.includes('UNREGISTERED')) {
        staleTokens.push(row.token)
      } else {
        console.error('FCM hatası:', response.status, text)
      }
    }),
  )

  if (staleTokens.length > 0) {
    await supabase.from('device_tokens').delete().in('token', staleTokens)
  }

  return new Response('ok', { status: 200 })
})
