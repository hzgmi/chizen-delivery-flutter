param(
  [string]$DllPath = ""
)

$ErrorActionPreference = "Stop"

# Flutter 3.29.3 (engine cf56914b326edb0ccb123ffdc60f00060bd513fa) Windows embedder bug:
# On old GPUs whose ANGLE D3D11 context is OpenGL ES 2.0, Flutter's GLES proc table
# does not resolve glBlitFramebuffer (it is GLES 3.0 only), yet CompositorOpenGL::Present
# calls it unconditionally -> null function pointer call (0xC0000005) on the first frame.
#
# Workaround: ANGLE exposes glBlitFramebufferANGLE via GL_ANGLE_framebuffer_blit on ES 2.0.
# We redirect an unused optional ProcTableGLES slot (DebugMessageControlKHR) to resolve
# "glBlitFramebufferANGLE" and make CompositorOpenGL::Present call that slot instead.
# (Upstream Flutter fixed this in engine PR #170298; remove this patch after upgrading Flutter.)

$ExpectedSha256 = "78FA8913CCB75361B1976A62C1B6AF6A066133450081A61E0D4D13028EB53BBB"
$PatchedSha256 = "97FDB4D57A944D4990C7007CE9E013B2EEFC0CE4AD3FA9CE709EB27C80CF6134"

if (-not $DllPath) {
  $candidates = @(Get-ChildItem -Path "build\windows" -Recurse -Filter "flutter_windows.dll" -ErrorAction SilentlyContinue |
    Where-Object { $_.FullName -like "*\Release\*" })
  if ($candidates.Count -ne 1) {
    throw "Expected exactly one Release flutter_windows.dll under build\windows, found $($candidates.Count)"
  }
  $DllPath = $candidates[0].FullName
}

if (-not (Test-Path -LiteralPath $DllPath)) {
  throw "flutter_windows.dll not found: $DllPath"
}

function Get-Sha256([string]$Path) {
  return (Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToUpperInvariant()
}

$before = Get-Sha256 $DllPath
Write-Host "flutter_windows.dll: $DllPath (SHA256 $before)"

if ($before -eq $PatchedSha256) {
  Write-Host "GLES2 blit workaround already applied; nothing to do."
  exit 0
}
if ($before -ne $ExpectedSha256) {
  throw "Unexpected flutter_windows.dll hash $before (expected $ExpectedSha256). The patch offsets are only valid for the Flutter 3.29.3 engine build."
}

$bytes = [System.IO.File]::ReadAllBytes($DllPath)

function Get-SectionTable([byte[]]$Data) {
  $peOffset = [BitConverter]::ToInt32($Data, 0x3C)
  $numSections = [BitConverter]::ToUInt16($Data, $peOffset + 6)
  $optHeaderSize = [BitConverter]::ToUInt16($Data, $peOffset + 20)
  $sectionStart = $peOffset + 24 + $optHeaderSize
  $sections = @()
  for ($i = 0; $i -lt $numSections; $i++) {
    $o = $sectionStart + 40 * $i
    $sections += [pscustomobject]@{
      VirtualAddress = [BitConverter]::ToUInt32($Data, $o + 12)
      VirtualSize    = [BitConverter]::ToUInt32($Data, $o + 8)
      RawSize        = [BitConverter]::ToUInt32($Data, $o + 16)
      RawPointer     = [BitConverter]::ToUInt32($Data, $o + 20)
    }
  }
  return $sections
}

$sections = Get-SectionTable $bytes
function Convert-RvaToOffset([uint32]$Rva) {
  foreach ($s in $sections) {
    $size = [Math]::Max($s.VirtualSize, $s.RawSize)
    if ($Rva -ge $s.VirtualAddress -and $Rva -lt ($s.VirtualAddress + $size)) {
      return [int]($s.RawPointer + ($Rva - $s.VirtualAddress))
    }
  }
  throw ("RVA 0x{0:X} is not mapped in any section" -f $Rva)
}

function Assert-Bytes([int]$Offset, [byte[]]$Expected, [string]$Label) {
  for ($i = 0; $i -lt $Expected.Length; $i++) {
    if ($bytes[$Offset + $i] -ne $Expected[$i]) {
      throw ("{0}: unexpected byte at file offset 0x{1:X} (got 0x{2:X2}, expected 0x{3:X2})" -f $Label, ($Offset + $i), $bytes[$Offset + $i], $Expected[$i])
    }
  }
}

function Read-CString([int]$Offset) {
  $end = $Offset
  while ($bytes[$end] -ne 0) { $end++ }
  return [System.Text.Encoding]::ASCII.GetString($bytes, $Offset, $end - $Offset)
}

# Patch 1: ProcTableGLES ctor initializes slot 103 (name field at offset 0xCE0) with
# lea rcx, ["glDebugMessageControlKHR"]. Point it at "glBlitFramebufferANGLE" instead.
$rvaLea = 0x64DC5B
$offLea = Convert-RvaToOffset $rvaLea
Assert-Bytes $offLea ([byte[]](0x48, 0x8D, 0x0D, 0x54, 0x32, 0x83, 0x00)) "ProcTableGLES name lea"
$oldTargetRva = [uint32]($rvaLea + 7 + [BitConverter]::ToInt32($bytes, $offLea + 3))
if ($oldTargetRva -ne 0xE80EB6) { throw ("Unexpected lea target RVA 0x{0:X}" -f $oldTargetRva) }
$oldName = Read-CString (Convert-RvaToOffset $oldTargetRva)
if ($oldName -ne "glDebugMessageControlKHR") { throw "Unexpected original GL proc name: $oldName" }

$rvaBlitAngle = 0xE80AD8
$blitAngleName = Read-CString (Convert-RvaToOffset $rvaBlitAngle)
if ($blitAngleName -ne "glBlitFramebufferANGLE") { throw "Unexpected replacement GL proc name: $blitAngleName" }

$newDisp = [int]($rvaBlitAngle - ($rvaLea + 7))
$bytes[$offLea + 3] = [byte]($newDisp -band 0xFF)
$bytes[$offLea + 4] = [byte](($newDisp -shr 8) -band 0xFF)
$bytes[$offLea + 5] = [byte](($newDisp -shr 16) -band 0xFF)
$bytes[$offLea + 6] = [byte](($newDisp -shr 24) -band 0xFF)

# Patch 2: CompositorOpenGL::Present loads the blit function pointer with
# mov rax, [rax+0xCC8h] (glBlitFramebuffer slot). Use the redirected slot at 0xCE8h.
$rvaMov = 0x4F08
$offMov = Convert-RvaToOffset $rvaMov
Assert-Bytes $offMov ([byte[]](0x48, 0x8B, 0x80, 0xC8, 0x0C, 0x00, 0x00)) "CompositorOpenGL::Present blit load"
$bytes[$offMov + 3] = 0xE8
$bytes[$offMov + 4] = 0x0C
$bytes[$offMov + 5] = 0x00
$bytes[$offMov + 6] = 0x00

[System.IO.File]::WriteAllBytes($DllPath, $bytes)

$after = Get-Sha256 $DllPath
if ($after -ne $PatchedSha256) {
  throw "Patched flutter_windows.dll hash mismatch: $after (expected $PatchedSha256)"
}
Write-Host "Applied GLES2 blit workaround: $after"
