# fix-windhawk-dock.ps1
# Menjaga setting Windhawk tetap:
# 1) "taskbar-dock-animation":
#    ExcludeSystemButtonsMode = 3  ("Animate apps only" - cuma ikon aplikasi yang animasi;
#    tombol Start & area system tray/quick settings tidak ikut membesar).
# 2) "windows-11-taskbar-styler":
#    aktif dengan theme kosong (nggak mengubah tampilan) + 4 control style:
#    - sembunyikan tombol Start (Visibility=Collapsed)
#    - hilangkan BackgroundFill & BackgroundStroke taskbar (bening total, karena
#      TranslucentTB diblokir dari XAML diagnostics lewat xamlDiagnosticsHandling=block).
# Dijalankan oleh scheduled task "Taskbar Dock Animation Pref" (elevated, tiap logon + berkala).
# Kalau nilainya berubah, dikembalikan dan explorer di-restart supaya langsung berlaku.

$ErrorActionPreference = "SilentlyContinue"

$dockKey = "HKLM:\SOFTWARE\Windhawk\Engine\Mods\taskbar-dock-animation"
$dockSettings = "$dockKey\Settings"
$dockTarget = 3

$stylerKey = "HKLM:\SOFTWARE\Windhawk\Engine\Mods\windows-11-taskbar-styler"
$stylerSettings = "$stylerKey\Settings"
$startTarget = "Taskbar.ExperienceToggleButton#LaunchListButton[AutomationProperties.AutomationId=StartButton]"
$startStyle = "Visibility=Collapsed"

$log = Join-Path $PSScriptRoot "windhawk-dock.log"

function Write-Log($msg) {
    try { Add-Content -Path $log -Value ("[{0}] {1}" -f (Get-Date -Format "yyyy-MM-dd HH:mm:ss"), $msg) } catch { }
}

$changed = $false

# ---------- 1. taskbar-dock-animation: apps only ----------
$cur = (Get-ItemProperty -Path $dockSettings -Name ExcludeSystemButtonsMode -ErrorAction SilentlyContinue).ExcludeSystemButtonsMode
if ($null -eq $cur) {
    if (Test-Path $dockSettings) {
        Set-ItemProperty -Path $dockSettings -Name ExcludeSystemButtonsMode -Value $dockTarget -Type DWord
        Write-Log "ExcludeSystemButtonsMode: (kosong) -> $dockTarget"
        $changed = $true
    } else {
        Write-Log "key tidak ditemukan: $dockSettings"
    }
} elseif ($cur -ne $dockTarget) {
    Set-ItemProperty -Path $dockSettings -Name ExcludeSystemButtonsMode -Value $dockTarget -Type DWord
    Write-Log "ExcludeSystemButtonsMode: $cur -> $dockTarget"
    $changed = $true
}

# ---------- 2. windows-11-taskbar-styler: hide tombol Start ----------
if (Test-Path $stylerSettings) {
    $desiredStrings = [ordered]@{
        "theme"                     = ""
        "controlStyles[0].target"   = $startTarget
        "controlStyles[0].styles[0]" = $startStyle
        "controlStyles[1].target"   = "Taskbar.TaskbarFrame > Grid#RootGrid > Taskbar.TaskbarBackground > Grid > Rectangle#BackgroundFill"
        "controlStyles[1].styles[0]" = "Visibility=Collapsed"
        "controlStyles[2].target"   = "Taskbar.TaskbarBackground#HoverFlyoutBackgroundControl > Grid > Rectangle#BackgroundFill"
        "controlStyles[2].styles[0]" = "Visibility=Collapsed"
        "controlStyles[3].target"   = "Rectangle#BackgroundStroke"
        "controlStyles[3].styles[0]" = "Visibility=Collapsed"
        "xamlDiagnosticsHandling"   = "block"
    }
    $rk = Get-Item $stylerSettings
    foreach ($name in $desiredStrings.Keys) {
        $want = $desiredStrings[$name]
        # Jangan pakai Get-ItemProperty -Name untuk nama ber-bracket (dianggap wildcard).
        $have = $rk.GetValue($name)
        if ($null -eq $have) { $have = "" }
        if ([string]$have -ne [string]$want) {
            Set-ItemProperty -Path $stylerSettings -Name $name -Value $want -Type String
            Write-Log "styler ${name}: '$have' -> '$want'"
            $changed = $true
        }
    }

    $wantClick = 0
    $haveClick = (Get-ItemProperty -Path $stylerSettings -Name "clickThroughTaskbar" -ErrorAction SilentlyContinue).clickThroughTaskbar
    if ($null -eq $haveClick -or [int]$haveClick -ne $wantClick) {
        Set-ItemProperty -Path $stylerSettings -Name "clickThroughTaskbar" -Value $wantClick -Type DWord
        Write-Log "styler clickThroughTaskbar: '$haveClick' -> $wantClick"
        $changed = $true
    }

    $haveDisabled = (Get-ItemProperty -Path $stylerKey -Name "Disabled" -ErrorAction SilentlyContinue).Disabled
    if ($null -eq $haveDisabled -or [int]$haveDisabled -ne 0) {
        Set-ItemProperty -Path $stylerKey -Name "Disabled" -Value 0 -Type DWord
        Write-Log "styler Disabled: '$haveDisabled' -> 0"
        $changed = $true
    }
} else {
    Write-Log "key tidak ditemukan: $stylerSettings"
}

# ---------- 3. restart explorer kalau ada perubahan ----------
if ($changed) {
    $explorer = Get-Process -Name explorer -ErrorAction SilentlyContinue
    if ($explorer) {
        Write-Log "restart explorer"
        Stop-Process -Name explorer -Force
        Start-Sleep -Seconds 2
        if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
            Start-Process explorer.exe
        }
    } else {
        Write-Log "explorer belum jalan; perubahan berlaku saat explorer start"
    }
}
