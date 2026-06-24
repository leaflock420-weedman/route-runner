# Deploy Route Runner on Render (opens new Chrome tab, not new window)
$ErrorActionPreference = "Continue"
. "$PSScriptRoot\chrome.ps1"

$blueprintUrl = "https://dashboard.render.com/blueprint/new?repo=https://github.com/leaflock420-weedman/route-runner"
$staticUrl = "https://dashboard.render.com/create?type=static"
$liveUrl = "https://leaflock-route-runner.onrender.com"

Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName Microsoft.VisualBasic
Add-Type @"
using System; using System.Runtime.InteropServices;
public class M {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
  [DllImport("user32.dll")] public static extern void mouse_event(int dwFlags, int dx, int dy, int dwData, int dwExtraInfo);
  public static void Click(int x, int y) { SetCursorPos(x,y); mouse_event(0x0002,0,0,0,0); mouse_event(0x0004,0,0,0,0); }
}
"@

function Get-AllElements($parent, $depth = 0) {
  if ($depth -gt 28) { return @() }
  $list = @($parent)
  try {
    foreach ($child in $parent.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)) {
      $list += Get-AllElements $child ($depth + 1)
    }
  } catch {}
  return $list
}

function Click-Match($root, [string]$pattern) {
  foreach ($el in (Get-AllElements $root)) {
    try {
      if ($el.Current.Name -notmatch $pattern) { continue }
      try { $el.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); return $el.Current.Name } catch {}
      $rect = $el.Current.BoundingRectangle
      if ($rect.Width -gt 2) { [M]::Click([int]($rect.X+$rect.Width/2), [int]($rect.Y+$rect.Height/2)); return "$($el.Current.Name) [clicked]" }
    } catch {}
  }
  return $null
}

function Get-ChromeWindow {
  Get-Process chrome -ErrorAction SilentlyContinue |
    Where-Object { $_.MainWindowHandle -ne 0 -and $_.MainWindowTitle -match 'Render|Blueprint|Static|Deploy|Dashboard|GitHub' } |
    Sort-Object StartTime -Descending | Select-Object -First 1
}

Write-Host "Opening Render Blueprint in new tab..." -ForegroundColor Cyan
$proc = Open-ChromeTab $blueprintUrl
if ($proc) {
  [void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
  $root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
  Write-Host "Window: $($proc.MainWindowTitle)"
  Click-Match $root 'Sign in|Log in|Connect GitHub|Authorize' | Out-Null
  Start-Sleep -Seconds 5
  $proc = Get-ChromeWindow
  if ($proc) {
    [void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
    $root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
    $apply = Click-Match $root 'Apply|Deploy Blueprint|Create|Deploy'
    Write-Host "Blueprint click: $apply"
  }
}

if (-not $apply) {
  Write-Host "Trying static site wizard in new tab..." -ForegroundColor Yellow
  $proc = Open-ChromeTab $staticUrl
  if ($proc) {
    [void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
    $root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
    Click-Match $root 'Connect|GitHub|Configure' | Out-Null
    Start-Sleep -Seconds 5
    $proc = Get-ChromeWindow
    if ($proc) {
      $root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
      Click-Match $root 'route-runner' | Out-Null
      Start-Sleep -Seconds 3
      Click-Match $root 'Connect|Deploy|Create Static Site|Apply' | Out-Null
    }
  }
}

Write-Host "Polling $liveUrl ..."
Write-Host "NOTE: route-runner.onrender.com is NOT this app — only $liveUrl" -ForegroundColor Yellow
for ($i = 0; $i -lt 30; $i++) {
  Start-Sleep -Seconds 10
  try {
    $r = Invoke-WebRequest -Uri $liveUrl -UseBasicParsing -TimeoutSec 25
    if ($r.StatusCode -eq 200 -and $r.Content.Length -gt 10000 -and $r.Content -match 'Australian Route Planner') {
      Write-Host "LIVE: $liveUrl" -ForegroundColor Green
      Open-ChromeTab $liveUrl | Out-Null
      exit 0
    }
    Write-Host "  status $($r.StatusCode) len $($r.Content.Length) - waiting..."
  } catch { Write-Host "  not ready ($i)..." }
}

Write-Host "Deploy submitted. Check Render dashboard." -ForegroundColor Yellow
Open-ChromeTab "https://dashboard.render.com" | Out-Null