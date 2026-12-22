# يُعطّل اشتراك Dart في قناتي EventChannel الخاصتين بـ firebase_auth على ويندوز:
#   - firebase_auth_plugin/id-token/[DEFAULT]
#   - firebase_auth_plugin/auth-state/[DEFAULT]
#
# السبب: إضافة firebase_auth على ويندوز ترسل أحداث هاتين القناتين من خيط
# Firebase الداخلي (غير خيط المنصة)، وهذا يسبب انهيار العملية (native crash)
# فور نجاح تسجيل الدخول. الاشتراك يتم تلقائياً داخل مشيد
# MethodChannelFirebaseAuth ولا يمكن تعطيله من كود التطبيق، لذلك نزيل البلوكين
# من نسخة الحزمة الموجودة في pub cache قبل البناء.
#
# التطبيق على ويندوز لا يعتمد على هاتين القناتين إطلاقاً (جلسة يدوية + استقصاء دوري).
# السكربت يتحقق من نجاح التعديل ويفشل البناء إن لم يُطبَّق.

$ErrorActionPreference = 'Stop'

function Get-PubDevRoot {
  $roots = @()
  if ($env:PUB_CACHE) { $roots += (Join-Path $env:PUB_CACHE 'hosted\pub.dev') }
  if ($env:LOCALAPPDATA) { $roots += (Join-Path $env:LOCALAPPDATA 'Pub\Cache\hosted\pub.dev') }
  if ($env:APPDATA) { $roots += (Join-Path $env:APPDATA 'Pub\Cache\hosted\pub.dev') }
  foreach ($r in $roots) {
    if ($r -and (Test-Path $r)) { return $r }
  }
  throw 'pub.dev cache not found (PUB_CACHE / LOCALAPPDATA\Pub\Cache)'
}

$root = Get-PubDevRoot
Write-Host "pub.dev cache: $root"
$pkgs = Get-ChildItem -Path $root -Directory -Filter 'firebase_auth_platform_interface-*'
if (-not $pkgs -or $pkgs.Count -eq 0) {
  throw 'firebase_auth_platform_interface package not found in pub cache'
}

$patchedAny = $false
foreach ($pkg in $pkgs) {
  $target = Join-Path $pkg.FullName 'lib\src\method_channel\method_channel_firebase_auth.dart'
  if (-not (Test-Path $target)) {
    Write-Host "skip (no target file): $($pkg.Name)"
    continue
  }
  $text = [System.IO.File]::ReadAllText($target)
  $original = $text

  # block 1: id-token EventChannel subscription
  $text = [regex]::Replace(
    $text,
    '(?s)\r?\n[ \t]*_api\.registerIdTokenListener\(pigeonDefault\)\.then\(\(channelName\) \{.*?\r?\n[ \t]*\}\);[ \t]*\r?\n',
    "`n    // [patched: windows] id-token EventChannel disabled (non-platform-thread send crash)`n")

  # block 2: auth-state EventChannel subscription
  $text = [regex]::Replace(
    $text,
    '(?s)\r?\n[ \t]*_api\.registerAuthStateListener\(pigeonDefault\)\.then\(\(channelName\) \{.*?\r?\n[ \t]*\}\);[ \t]*\r?\n',
    "`n    // [patched: windows] auth-state EventChannel disabled (non-platform-thread send crash)`n")

  if ($text -match 'registerIdTokenListener\s*\(' -or $text -match 'registerAuthStateListener\s*\(') {
    throw "Patch verification failed: listener registration still present in $target"
  }

  if ($text -ne $original) {
    [System.IO.File]::WriteAllText($target, $text, (New-Object System.Text.UTF8Encoding($false)))
    $patchedAny = $true
    Write-Host "PATCHED: $target"
  } else {
    Write-Host "already patched or nothing to change: $target"
  }

  # sanity: the two manual markers exist
  $check = [System.IO.File]::ReadAllText($target)
  if ($check -notmatch '\[patched: windows\] id-token EventChannel disabled' -or
      $check -notmatch '\[patched: windows\] auth-state EventChannel disabled') {
    throw "Patch markers missing after patch in $target"
  }
}

if (-not $patchedAny) {
  Write-Host 'NOTE: no files were modified (possibly already patched).'
}

Write-Host 'firebase_auth EventChannels disabled for Windows build OK'
exit 0
