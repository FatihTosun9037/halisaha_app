# Halı Saha Kampüsü başlatıcı.
# Kullanım: proje klasöründeki "Uygulamayi_Ac.bat" dosyasına çift tıklayın.
# İsteğe bağlı hedef: Uygulamayi_Ac.bat windows | android | chrome | <cihaz-id>
# Her adım proje klasöründeki calistir.log dosyasına yazılır.

param([string]$Hedef = '')

$ErrorActionPreference = 'Continue'
try { [Console]::OutputEncoding = [System.Text.Encoding]::UTF8 } catch {}

$proje = Split-Path -Parent $PSScriptRoot
Set-Location -LiteralPath $proje
$log = Join-Path $proje 'calistir.log'
Set-Content -LiteralPath $log -Value "=== Başlatıcı $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') ===" -Encoding UTF8

function Yaz([string]$mesaj, [string]$renk = 'Cyan') {
  Write-Host $mesaj -ForegroundColor $renk
  Add-Content -LiteralPath $log -Value $mesaj -Encoding UTF8
}

function Bitir([int]$kod) {
  if ($kod -ne 0) {
    Yaz "`nBir sorun oldu (kod $kod). Ayrıntı: $log" 'Red'
    Read-Host 'Kapatmak için Enter'
  }
  exit $kod
}

# Komutu çalıştırır, çıktısını hem ekrana hem kayda yazar, çıkış kodunu döner.
function Adim([string]$baslik, [string[]]$argumanlar) {
  Yaz "`n>> $baslik" 'Yellow'
  Add-Content -LiteralPath $log -Value "   flutter $($argumanlar -join ' ')" -Encoding UTF8
  & $script:flutter @argumanlar 2>&1 | ForEach-Object {
    $satir = "$_"
    Write-Host $satir
    Add-Content -LiteralPath $log -Value $satir -Encoding UTF8
  }
  return $LASTEXITCODE
}

# 1. Flutter'ı bul: önce android/local.properties, sonra PATH.
$script:flutter = $null
$props = Join-Path $proje 'android\local.properties'
if (Test-Path -LiteralPath $props) {
  $satir = Select-String -LiteralPath $props -Pattern '^flutter\.sdk=(.+)$' | Select-Object -First 1
  if ($satir) {
    $sdk = $satir.Matches[0].Groups[1].Value -replace '\\\\', '\'
    $aday = Join-Path $sdk 'bin\flutter.bat'
    if (Test-Path -LiteralPath $aday) { $script:flutter = $aday }
  }
}
if (-not $script:flutter) {
  $komut = Get-Command flutter -ErrorAction SilentlyContinue
  if ($komut) { $script:flutter = $komut.Source }
}
if (-not $script:flutter) {
  Yaz 'Flutter bulunamadı. C:\flutter\bin klasörünü PATH''e ekleyin.' 'Red'
  Bitir 2
}
Yaz "Flutter: $script:flutter"

# Türkçe karakterli kullanıcı yolu bazı araçları bozuyor; uyar.
if ($env:USERPROFILE -match '[^\x00-\x7F]') {
  Yaz "Uyarı: kullanıcı klasörü ASCII dışı karakter içeriyor ($env:USERPROFILE)." 'DarkYellow'
  Yaz "        PUB_CACHE: $env:PUB_CACHE" 'DarkYellow'
}

# 2. Sürüm ve paketler.
$kod = Adim 'Flutter sürümü' @('--version')
if ($kod -ne 0) { Bitir $kod }

$kod = Adim 'Paketler (pub get)' @('pub', 'get')
if ($kod -ne 0) { Bitir $kod }

# 3. Cihaz seç.
Yaz "`n>> Cihazlar" 'Yellow'
$json = & $script:flutter devices --machine 2>$null | Out-String
Add-Content -LiteralPath $log -Value $json -Encoding UTF8
$cihazlar = @()
try {
  $basla = $json.IndexOf('[')
  # PowerShell 5.1 diziyi tek nesne olarak döndürür; ForEach-Object ile açılır.
  if ($basla -ge 0) { $cihazlar = @(ConvertFrom-Json $json.Substring($basla) | ForEach-Object { $_ }) }
} catch {
  Yaz "Cihaz listesi okunamadı: $_" 'DarkYellow'
}
foreach ($c in $cihazlar) { Yaz ("   {0,-28} {1,-14} {2}" -f $c.name, $c.targetPlatform, $c.id) 'Gray' }

$secilen = $null
switch -Regex ($Hedef) {
  '^$' {
    $secilen = $cihazlar | Where-Object { $_.targetPlatform -like 'android*' } | Select-Object -First 1
    # Windows derlemesi Visual Studio'da "C++ ATL" bileşeni ister; varsayılan Chrome.
    if (-not $secilen) { $secilen = $cihazlar | Where-Object { $_.id -eq 'chrome' } | Select-Object -First 1 }
    if (-not $secilen) { $secilen = $cihazlar | Where-Object { $_.id -eq 'windows' } | Select-Object -First 1 }
  }
  '^android$' { $secilen = $cihazlar | Where-Object { $_.targetPlatform -like 'android*' } | Select-Object -First 1 }
  '^(windows|chrome)$' { $secilen = $cihazlar | Where-Object { $_.id -eq $Hedef } | Select-Object -First 1 }
  default { $secilen = $cihazlar | Where-Object { $_.id -eq $Hedef } | Select-Object -First 1 }
}

if (-not $secilen) {
  Yaz "Uygun cihaz bulunamadı (istenen: '$Hedef')." 'Red'
  Yaz 'Android için telefonu USB hata ayıklama ile bağlayın veya bir emülatör açın.' 'Red'
  Bitir 3
}
Yaz "Seçilen cihaz: $($secilen.name) ($($secilen.id))" 'Green'

# 4. Çalıştır. Web'de Google girişi için README'deki port kullanılır.
$calistir = @('run', '-d', $secilen.id)
if ($secilen.id -eq 'chrome') { $calistir += @('--web-port=5000') }
$kod = Adim 'Uygulama başlatılıyor (ilk derleme birkaç dakika sürebilir)' $calistir
Yaz "`nUygulama kapandı (kod $kod)." 'Cyan'
Bitir $kod
