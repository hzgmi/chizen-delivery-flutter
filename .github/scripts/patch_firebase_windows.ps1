# Rebuilds Snappy inside the prebuilt Firebase C++ SDK Windows library so it
# does not contain BMI2/AVX instructions. Firebase's Snappy 1.2.1 build
# enables SNAPPY_HAVE_BMI2 on MSVC (without runtime CPU detection), which
# crashes with STATUS_ILLEGAL_INSTRUCTION on older x64 CPUs (e.g. Westmere).
param(
  [string]$SdkVersion = '12.7.0',
  [string]$SnappyVersion = '1.2.1',
  [string]$SnappyMemberName = '4d91d5209ff2d7c8b1724d2c79507217_snappy.dir_Release_snappy.obj'
)

$ErrorActionPreference = 'Stop'

if (-not (Get-Command cl.exe -ErrorAction SilentlyContinue)) {
  throw "cl.exe not found in PATH; run this script after setting up MSVC."
}
if (-not (Get-Command lib.exe -ErrorAction SilentlyContinue)) {
  throw "lib.exe not found in PATH; run this script after setting up MSVC."
}

$workDir = Join-Path $env:RUNNER_TEMP "firebase-sdk-$SdkVersion-patched"
if (Test-Path $workDir) { Remove-Item -Recurse -Force $workDir }
New-Item -ItemType Directory -Force -Path $workDir | Out-Null

$sdkZip = Join-Path $workDir "firebase_cpp_sdk_windows_$SdkVersion.zip"
Write-Host "Downloading Firebase C++ SDK $SdkVersion..."
& curl.exe -fL --retry 4 --retry-delay 3 --silent --show-error -o $sdkZip "https://dl.google.com/firebase/sdk/cpp/firebase_cpp_sdk_windows_$SdkVersion.zip"
if ($LASTEXITCODE -ne 0) { throw "Failed to download Firebase SDK (curl exit $LASTEXITCODE)" }

Write-Host "Extracting Firebase SDK..."
Expand-Archive -LiteralPath $sdkZip -DestinationPath $workDir -Force
$sdkDir = Join-Path $workDir 'firebase_cpp_sdk_windows'
if (-not (Test-Path (Join-Path $sdkDir 'include\firebase\version.h'))) {
  throw "Firebase SDK extraction did not produce expected layout at $sdkDir"
}

Write-Host "Downloading Snappy $SnappyVersion source..."
$snappyZip = Join-Path $workDir "snappy-$SnappyVersion.zip"
& curl.exe -fL --retry 4 --retry-delay 3 --silent --show-error -o $snappyZip "https://github.com/google/snappy/archive/refs/tags/$SnappyVersion.zip"
if ($LASTEXITCODE -ne 0) { throw "Failed to download Snappy source (curl exit $LASTEXITCODE)" }

$snappySrcRoot = Join-Path $workDir 'snappy-src'
Expand-Archive -LiteralPath $snappyZip -DestinationPath $snappySrcRoot -Force
$snappySrc = Join-Path $snappySrcRoot "snappy-$SnappyVersion"
$templatePath = Join-Path $snappySrc 'snappy-stubs-public.h.in'
if (-not (Test-Path $templatePath)) { throw "Snappy source layout unexpected: $templatePath missing" }

# Generated header normally produced by Snappy's CMake configure_file().
$genDir = Join-Path $workDir 'snappy-gen'
New-Item -ItemType Directory -Force -Path $genDir | Out-Null
$stubs = Get-Content -Raw -LiteralPath $templatePath
$stubs = $stubs.Replace('${HAVE_SYS_UIO_H_01}', '0')
$stubs = $stubs.Replace('${PROJECT_VERSION_MAJOR}', '1')
$stubs = $stubs.Replace('${PROJECT_VERSION_MINOR}', '2')
$stubs = $stubs.Replace('${PROJECT_VERSION_PATCH}', '1')
Set-Content -LiteralPath (Join-Path $genDir 'snappy-stubs-public.h') -Value $stubs -Encoding ascii

# Compile snappy.cc without HAVE_CONFIG_H (so no SNAPPY_HAVE_BMI2/SSSE3/CRC32)
# and with the same third-party namespace prefix used by Firebase's SDK.
$snappyOutDir = Join-Path $workDir 'snappy-build'
New-Item -ItemType Directory -Force -Path $snappyOutDir | Out-Null
$newObj = Join-Path $snappyOutDir $SnappyMemberName

Write-Host "Compiling patched snappy.obj..."
& cl.exe /nologo /c /O2 /Ob2 /Oi /Ot /Oy /MD /DNDEBUG /EHs-c- /D_HAS_EXCEPTIONS=0 /Dsnappy=f_b_snappy "/I$snappySrc" "/I$genDir" "/Fo$newObj" (Join-Path $snappySrc 'snappy.cc')
if ($LASTEXITCODE -ne 0) { throw "cl.exe failed (exit $LASTEXITCODE)" }
if (-not (Test-Path $newObj)) { throw "snappy.obj was not produced at $newObj" }

$sdkLib = Join-Path $sdkDir 'libs\windows\VS2019\MD\x64\Release\firebase_app.lib'
if (-not (Test-Path $sdkLib)) { throw "firebase_app.lib not found at $sdkLib" }

$patchedDir = Join-Path $workDir 'patched-libs'
New-Item -ItemType Directory -Force -Path $patchedDir | Out-Null
$patchedLib = Join-Path $patchedDir 'firebase_app.lib'
$withoutSnappyLib = Join-Path $patchedDir 'firebase_app_without_snappy.lib'

# First remove the prebuilt BMI2 snappy member, then add the rebuilt one by its
# relative file name so its archive member name matches the original.
Push-Location $snappyOutDir
try {
  & lib.exe /nologo "/out:$withoutSnappyLib" $sdkLib "/remove:$SnappyMemberName"
  if ($LASTEXITCODE -ne 0) { throw "lib.exe /remove failed (exit $LASTEXITCODE)" }

  $withoutList = & lib.exe /nologo /list $withoutSnappyLib
  if ($LASTEXITCODE -ne 0) { throw "lib.exe /list (after remove) failed (exit $LASTEXITCODE)" }
  $remaining = @($withoutList | Where-Object { $_.Trim() -eq $SnappyMemberName })
  if ($remaining.Count -ne 0) {
    throw "Failed to remove the prebuilt snappy member from firebase_app.lib"
  }

  & lib.exe /nologo "/out:$patchedLib" $withoutSnappyLib $SnappyMemberName
  if ($LASTEXITCODE -ne 0) { throw "lib.exe /add failed (exit $LASTEXITCODE)" }
} finally {
  Pop-Location
}
if (-not (Test-Path $patchedLib)) { throw "Patched firebase_app.lib was not produced" }

$list = & lib.exe /nologo /list $patchedLib
if ($LASTEXITCODE -ne 0) { throw "lib.exe /list failed (exit $LASTEXITCODE)" }
$snappyEntries = @($list | Where-Object { $_.Trim() -eq $SnappyMemberName })
Write-Host "Snappy member entries in patched firebase_app.lib: $($snappyEntries.Count)"
if ($snappyEntries.Count -ne 1) {
  $list | Where-Object { $_ -match 'snappy' } | ForEach-Object { Write-Host "  $_" }
  throw "Expected exactly one patched snappy member, found $($snappyEntries.Count)"
}

Copy-Item -LiteralPath $patchedLib -Destination $sdkLib -Force

$sdkDirForEnv = $sdkDir.Replace('\', '/')
"FIREBASE_CPP_SDK_DIR=$sdkDirForEnv" | Out-File -FilePath $env:GITHUB_ENV -Append -Encoding utf8
Write-Host "Patched Firebase SDK ready at $sdkDirForEnv"
