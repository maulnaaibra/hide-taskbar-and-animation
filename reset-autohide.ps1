$ErrorActionPreference = 'SilentlyContinue'

Add-Type @"
using System;
using System.Runtime.InteropServices;
public class AhMove {
  [StructLayout(LayoutKind.Sequential)] struct MOUSEINPUT { public int dx,dy; public uint mouseData,dwFlags,time; public IntPtr dwExtraInfo; }
  [StructLayout(LayoutKind.Sequential)] struct INPUT { public uint type; public MOUSEINPUT mi; }
  [DllImport("user32.dll")] static extern uint SendInput(uint n, INPUT[] inputs, int size);
  [DllImport("user32.dll")] static extern bool GetCursorPos(out POINT p);
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X,Y; }
  [DllImport("user32.dll")] static extern bool SetProcessDPIAware();
  [DllImport("user32.dll")] static extern int GetSystemMetrics(int n);
  public static void Init(){ SetProcessDPIAware(); }
  public static void Move(int x,int y,int steps){ POINT p; GetCursorPos(out p); int sx=p.X, sy=p.Y; int sw=GetSystemMetrics(0),sh=GetSystemMetrics(1); for(int i=1;i<=steps;i++){ int cx=sx+(x-sx)*i/steps, cy=sy+(y-sy)*i/steps; INPUT[] a=new INPUT[1]; a[0].type=0; a[0].mi.dx=(int)Math.Round(cx*65535.0/(sw-1)); a[0].mi.dy=(int)Math.Round(cy*65535.0/(sh-1)); a[0].mi.dwFlags=0x0001|0x8000; SendInput(1,a,Marshal.SizeOf(typeof(INPUT))); System.Threading.Thread.Sleep(10);} }
}
"@

[AhMove]::Init()
[AhMove]::Move(960,400,25)
Start-Sleep -Milliseconds 300

Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes

Start-Process "ms-settings:taskbar"
Start-Sleep -Seconds 3

$root = [System.Windows.Automation.AutomationElement]::RootElement
$targetWin = $null
foreach ($w in $root.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)) {
  if ($w.Current.Name -eq 'Settings') { $targetWin = $w; break }
}
if (-not $targetWin) { Write-Output "settings window not found"; exit 1 }

$condCb = New-Object System.Windows.Automation.PropertyCondition([System.Windows.Automation.AutomationElement]::NameProperty, 'Automatically hide the taskbar')
$cb = $targetWin.FindFirst([System.Windows.Automation.TreeScope]::Descendants, $condCb)
if (-not $cb) { Write-Output "checkbox not found"; exit 1 }

try { $cb.GetCurrentPattern([System.Windows.Automation.ScrollItemPattern]::Pattern).ScrollIntoView() } catch { }
Start-Sleep -Milliseconds 400

$tp = $cb.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
$state0 = $tp.Current.ToggleState
Write-Output "initial=$state0"
if ($state0 -eq [System.Windows.Automation.ToggleState]::On) {
  $tp.Toggle()
  Start-Sleep -Milliseconds 600
}
$tp2 = $cb.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
$stateMid = $tp2.Current.ToggleState
Write-Output "after_off=$stateMid"
if ($stateMid -ne [System.Windows.Automation.ToggleState]::On) {
  $tp2.Toggle()
  Start-Sleep -Milliseconds 800
}
$tp3 = $cb.GetCurrentPattern([System.Windows.Automation.TogglePattern]::Pattern)
Write-Output "after_on=$($tp3.Current.ToggleState)"

# close settings
Get-Process -Name SystemSettings | Stop-Process -Force
Start-Sleep -Milliseconds 500

# make sure cursor is center then restart explorer (retry kalau masih stuck shown)
Add-Type @"
using System;
using System.Runtime.InteropServices;
public class AhRect {
  [StructLayout(LayoutKind.Sequential)] public struct RECT { public int L,T,R,B; }
  [DllImport("user32.dll")] public static extern IntPtr FindWindow(string c, string w);
  [DllImport("user32.dll")] public static extern bool GetWindowRect(IntPtr h, out RECT r);
  [DllImport("user32.dll")] public static extern int GetSystemMetrics(int n);
  [DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
  public static void Init(){ SetProcessDPIAware(); }
  public static string R(){ IntPtr t=FindWindow("Shell_TrayWnd",null); if(t==IntPtr.Zero) return "no taskbar"; RECT r; GetWindowRect(t,out r); return "tb="+r.L+","+r.T+","+r.R+","+r.B; }
  public static bool Hidden(){ IntPtr t=FindWindow("Shell_TrayWnd",null); if(t==IntPtr.Zero) return false; RECT r; GetWindowRect(t,out r); return r.B > GetSystemMetrics(1); }
}
"@
[AhRect]::Init()

function Restart-Explorer {
  [AhMove]::Move(960,400,15)
  Start-Sleep -Milliseconds 300
  Stop-Process -Name explorer -Force
  Start-Sleep -Seconds 2
  if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe }
  Start-Sleep -Seconds 6
}

Restart-Explorer
for ($i = 1; $i -le 2; $i++) {
  if ([AhRect]::Hidden()) { break }
  Write-Output "retry$i=still-shown"
  Restart-Explorer
}

# pastikan TranslucentTB jalan lagi kalau tadi ikut mati
if (-not (Get-Process -Name TranslucentTB -ErrorAction SilentlyContinue)) {
  Start-Process "explorer.exe" "shell:AppsFolder\28017CharlesMilette.TranslucentTB_v826wp6bftszj!TranslucentTB"
  Start-Sleep -Seconds 3
}

Write-Output ("final=" + [AhRect]::R() + " hidden=" + [AhRect]::Hidden())
