import { createClient } from 'npm:@supabase/supabase-js@2'

// Kullanıcı adı + şifre ile giriş.
//
// İstemci { username, password } gönderir. Kullanıcı adı service role ile
// e-postaya çevrilir, giriş burada yapılır ve yalnızca oturum jetonları
// döner. E-posta istemciye hiç gitmez.
//
// Kullanıcı yoksa da şifre yanlışsa da aynı cevap (401 invalid_credentials)
// döner ve sahte bir giriş denemesi yapılır; böylece süre farkından hangi
// kullanıcı adının kayıtlı olduğu anlaşılmaz.
//
// Kullanıcı henüz giriş yapmadığı için JWT doğrulaması kapalı deploy edilir:
//   supabase functions deploy username-login --no-verify-jwt

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Headers':
    'authorization, x-client-info, apikey, content-type',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
}

const USERNAME = /^[a-z0-9_][a-z0-9_.]{1,18}[a-z0-9_]$/

// Var olmayan kullanıcıda da gerçek bir giriş denemesi kadar beklemek için.
const DECOY_EMAIL = 'kimse@username-login.invalid'

function json(status: number, body: Record<string, unknown>): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, 'Content-Type': 'application/json' },
  })
}

Deno.serve(async (request) => {
  if (request.method === 'OPTIONS') {
    return new Response('ok', { headers: corsHeaders })
  }
  if (request.method !== 'POST') {
    return json(405, { error: 'method_not_allowed' })
  }

  const url = Deno.env.get('SUPABASE_URL')
  const serviceKey = Deno.env.get('SUPABASE_SERVICE_ROLE_KEY')
  const anonKey = Deno.env.get('SUPABASE_ANON_KEY')
  if (!url || !serviceKey || !anonKey) {
    console.error('Supabase ortam değişkenleri eksik.')
    return json(500, { error: 'server_misconfigured' })
  }

  let username = ''
  let password = ''
  try {
    const body = await request.json()
    username = String(body?.username ?? '').trim().toLowerCase().replace(/^@/, '')
    password = String(body?.password ?? '')
  } catch {
    return json(400, { error: 'bad_request' })
  }
  if (!password || password.length > 200) {
    return json(400, { error: 'bad_request' })
  }

  const options = { auth: { persistSession: false, autoRefreshToken: false } }
  const admin = createClient(url, serviceKey, options)
  const publicClient = createClient(url, anonKey, options)

  let email: string | null = null
  if (USERNAME.test(username) && !username.includes('..')) {
    const { data: profile } = await admin
      .from('profiles')
      .select('id')
      .eq('username', username)
      .maybeSingle()
    if (profile?.id) {
      const { data } = await admin.auth.admin.getUserById(profile.id)
      email = data?.user?.email ?? null
    }
  }

  const { data, error } = await publicClient.auth.signInWithPassword({
    email: email ?? DECOY_EMAIL,
    password,
  })

  if (!email || error || !data.session) {
    if (email && error?.code === 'email_not_confirmed') {
      return json(403, { error: 'email_not_confirmed' })
    }
    if (error?.status === 429) {
      return json(429, { error: 'rate_limited' })
    }
    return json(401, { error: 'invalid_credentials' })
  }

  return json(200, {
    access_token: data.session.access_token,
    refresh_token: data.session.refresh_token,
  })
})
