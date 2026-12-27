# fix-taskbar-pref.ps1
# Mengunci preferensi taskbar pemilik:
#   - TranslucentTB mode "clear" (bening)
#   - Windows auto-hide AKTIF
# Dijalankan otomatis saat login.

$ErrorActionPreference = "SilentlyContinue"

$cfg   = "C:\Users\mmaul\AppData\Local\Packages\28017CharlesMilette.TranslucentTB_v826wp6bftszj\RoamingState\settings.json"
$aumid = "28017CharlesMilette.TranslucentTB_v826wp6bftszj!TranslucentTB"
$log   = Join-Path $PSScriptRoot "taskbar-pref.log"

function Write-Log($msg) {
    try { Add-Content -Path $log -Value ("[{0}] {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg) } catch { }
}

# ---------- 1. TranslucentTB harus "clear" ----------
if (Test-Path $cfg) {
    $t = Get-Content $cfg -Raw
    $sudahClear = $t -match '"desktop_appearance"\s*:\s*\{[^}]*?"accent"\s*:\s*"clear"'
    if (-not $sudahClear) {
        Stop-Process -Name TranslucentTB -Force -ErrorAction SilentlyContinue
        Start-Sleep -Seconds 2
        $t2 = [regex]::Replace($t, '("desktop_appearance"\s*:\s*\{[^}]*?"accent"\s*:\s*")[a-z]+(")', '${1}clear${2}', 'Singleline')
        Set-Content -Path $cfg -Value $t2 -NoNewline -Encoding UTF8
        Start-Process "explorer.exe" "shell:AppsFolder\$aumid"
        Write-Log "translucentTB: dipaksa clear"
        Start-Sleep -Seconds 3
    } else {
        Write-Log "translucentTB: sudah clear"
    }

    if (-not (Get-Process TranslucentTB -ErrorAction SilentlyContinue)) {
        Start-Process "explorer.exe" "shell:AppsFolder\$aumid"
        Write-Log "translucentTB: dinyalakan"
        Start-Sleep -Seconds 3
    }
} else {
    Write-Log "translucentTB: config tidak ditemukan"
}

# ---------- 2. auto-hide ON ----------
$path = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3"
$s = (Get-ItemProperty $path).Settings
$autoHideChanged = $false
if ($s -and -not ($s[8] -band 0x01)) {
    $s[8] = $s[8] -bor 0x01
    Set-ItemProperty $path -Name Settings -Value $s
    Write-Log ("registry: auto-hide ON (byte8=0x{0:X2})" -f $s[8])
    $autoHideChanged = $true
}

# ---------- 3. terapkan ke taskbar yang hidup (hanya kalau baru diubah) ----------
# Jangan panggil ABM_SETSTATE kalau auto-hide sudah ON: panggilan ini saat logon
# bisa bikin taskbar nyangkut kelihatan terus (stuck shown).
if ($autoHideChanged) {
    Add-Type @"
using System;
using System.Runtime.InteropServices;
public class TBPref {
    [StructLayout(LayoutKind.Sequential)]
    public struct APPBARDATA { public int cbSize; public IntPtr hWnd; public uint uCallbackMessage; public uint uEdge; public RECT rc; public IntPtr lParam; }
    [StructLayout(LayoutKind.Sequential)]
    public struct RECT { public int left, top, right, bottom; }
    [DllImport("shell32.dll")] public static extern UIntPtr SHAppBarMessage(uint msg, ref APPBARDATA d);
    [DllImport("user32.dll", CharSet = CharSet.Auto)] public static extern IntPtr FindWindow(string c, string w);
}
"@

$ok = 0
foreach ($cls in @("Shell_TrayWnd", "Shell_SecondaryTrayWnd")) {
    $h = [TBPref]::FindWindow($cls, $null)
    if ($h -ne [IntPtr]::Zero) {
        $d = New-Object TBPref+APPBARDATA
        $d.cbSize = [System.Runtime.InteropServices.Marshal]::SizeOf($d)
        $d.hWnd = $h
        $d.lParam = [IntPtr]1   # ABS_AUTOHIDE
        [void][TBPref]::SHAppBarMessage(0x0000000A, [ref]$d)
        $ok++
    }
}
Write-Log "appbar: autohide diterapkan ke $ok taskbar"
}
