# Hide Taskbar and Animation

Backup konfigurasi taskbar Windows 11 milik Pemilik:

- Taskbar **auto-hide** (sembunyi, muncul cuma saat kursor ke tepi bawah)
- Taskbar **bening total / clear** (wallpaper atau app di belakang kelihatan tembus)
- Tombol **Start disembunyikan**
- Animasi dock **cuma di ikon aplikasi**; tombol sistem (Search/Task View/Widgets) dan area system tray tidak ikut membesar
- Semua setting dikunci scheduled task supaya tidak berubah sendiri

## Komponen

### 1. TranslucentTB (Store app)
- `desktop_appearance.accent = "clear"`
- Config: `%LOCALAPPDATA%\Packages\28017CharlesMilette.TranslucentTB_v826wp6bftszj\RoamingState\settings.json`
- Catatan: karena XAML diagnostics-nya diblokir oleh Taskbar Styler, efek bening visual sekarang diatur oleh Taskbar Styler (lihat bawah). TranslucentTB tetap jalan untuk mode clear-nya.

### 2. Windhawk — `taskbar-dock-animation`
Setting registry:
```
HKLM\SOFTWARE\Windhawk\Engine\Mods\taskbar-dock-animation\Settings
  ExcludeSystemButtonsMode = 3  (DWORD, "Animate apps only")
```
Mod lain (`taskbar-auto-hide-speed`, `taskbar-auto-hide-when-maximized`) disabled.

### 3. Windhawk — `windows-11-taskbar-styler`
Dipakai dengan `theme = ""` (tidak mengganti theme) + control styles:
```
HKLM\SOFTWARE\Windhawk\Engine\Mods\windows-11-taskbar-styler
  Disabled = 0 (DWORD)
HKLM\SOFTWARE\Windhawk\Engine\Mods\windows-11-taskbar-styler\Settings
  theme = ""
  clickThroughTaskbar = 0 (DWORD)
  xamlDiagnosticsHandling = "block"
  controlStyles[0].target    = Taskbar.ExperienceToggleButton#LaunchListButton[AutomationProperties.AutomationId=StartButton]
  controlStyles[0].styles[0] = Visibility=Collapsed
  controlStyles[1].target    = Taskbar.TaskbarFrame > Grid#RootGrid > Taskbar.TaskbarBackground > Grid > Rectangle#BackgroundFill
  controlStyles[1].styles[0] = Visibility=Collapsed
  controlStyles[2].target    = Taskbar.TaskbarBackground#HoverFlyoutBackgroundControl > Grid > Rectangle#BackgroundFill
  controlStyles[2].styles[0] = Visibility=Collapsed
  controlStyles[3].target    = Rectangle#BackgroundStroke
  controlStyles[3].styles[0] = Visibility=Collapsed
```
Fungsi:
- Style 0: menyembunyikan tombol Start
- Style 1-3: menghapus background fill + stroke taskbar → taskbar bening total

`xamlDiagnosticsHandling = "block"` mencegah dialog bentrok XAML diagnostics dengan TranslucentTB (ExplorerTAP.dll).

### 4. Windows auto-hide
```
HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\StuckRects3
  Settings byte ke-8 = 0x03 (auto-hide ON; 0x02 = OFF)
```
Bisa juga lewat Settings → Personalization → Taskbar → **Automatically hide the taskbar**.

## File

- `fix-windhawk-dock.ps1` — penjaga setting Windhawk (dock animation + Taskbar Styler). Dijalankan scheduled task **Taskbar Dock Animation Pref** (elevated, tiap logon + tiap 15 menit). Kalau setting berubah, dikembalikan dan explorer di-restart.
- `fix-taskbar-pref.ps1` — penjaga TranslucentTB clear + auto-hide ON. Dijalankan scheduled task **Taskbar Preferensi** (elevated, tiap logon). Kalau auto-hide sudah ON, script tidak memanggil `ABM_SETSTATE` (panggilan itu saat logon bisa bikin taskbar nyangkut selalu kelihatan).
- `reset-autohide.ps1` — jalanin manual (user biasa) kalau taskbar stuck selalu kelihatan walau auto-hide ON: toggle off/on checkbox "Automatically hide the taskbar" lewat UI Automation, lalu restart explorer dengan kursor di tengah layar.

## Troubleshooting

**Taskbar stuck selalu kelihatan / auto-hide terasa hilang**
Jalankan:
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\reset-autohide.ps1
```
Atau manual: Settings → Personalization → Taskbar → uncheck lalu check lagi **Automatically hide the taskbar**, lalu restart explorer dengan kursor di tengah layar:
```powershell
Stop-Process -Name explorer -Force; Start-Sleep 2; Start-Process explorer.exe
```

**Muncul dialog "Windows 11 Taskbar Styler - Windhawk ... trying to use XAML diagnostics"**
Itu bentrok dengan TranslucentTB. Pilih **Yes** (block), dan pastikan `xamlDiagnosticsHandling = "block"` di setting Taskbar Styler supaya tidak muncul lagi.

**Catatan path**
Script memakai path user `mmaul` (`C:\Users\mmaul\...`). Kalau dipakai di akun lain, sesuaikan path-nya.
