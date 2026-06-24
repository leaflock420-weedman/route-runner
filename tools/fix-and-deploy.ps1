# Fix empty GitHub repo + deploy Render static site
$ErrorActionPreference = "Continue"
$ProjectDir = "C:\Users\wordo\Documents\route-runner"
$user = "leaflock420-weedman"
$repo = "route-runner"
$liveUrl = "https://leaflock-route-runner.onrender.com"
$uploadUrl = "https://github.com/$user/$repo/upload/main"
$newRepoUrl = "https://github.com/new?name=$repo&description=Route+Runner+delivery+planner&visibility=public"

Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName Microsoft.VisualBasic
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System; using System.Runtime.InteropServices;
public class M {
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int X, int Y);
  [DllImport("user32.dll")] public static extern void mouse_event(int dwFlags, int dx, int dy, int dwData, int dwExtraInfo);
  public static void Click(int x, int y) { SetCursorPos(x,y); mouse_event(0x0002,0,0,0,0); mouse_event(0x0004,0,0,0,0); }
}
"@

function Get-AllElements($parent, $depth = 0) {
  if ($depth -gt 30) { return @() }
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

function Open-Chrome([string]$url) {
  Start-Process "C:\Program Files\Google\Chrome\Application\chrome.exe" -ArgumentList @("--new-window", "--profile-directory=Default", $url)
  Start-Sleep -Seconds 14
  return Get-Process chrome | Where-Object { $_.MainWindowHandle -ne 0 } | Sort-Object StartTime -Descending | Select-Object -First 1
}

$files = @(
  "$ProjectDir\index.html", "$ProjectDir\manifest.json", "$ProjectDir\sw.js",
  "$ProjectDir\render.yaml", "$ProjectDir\README.md", "$ProjectDir\.gitignore",
  "$ProjectDir\icons\icon.svg", "$ProjectDir\icons\icon-192.svg"
) | Where-Object { Test-Path $_ }

Write-Host "=== 1. Ensure GitHub repo exists ===" -ForegroundColor Cyan
$proc = Open-Chrome $newRepoUrl
[void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
Click-Match $root 'Create repository' | Out-Null
Start-Sleep -Seconds 6

Write-Host "=== 2. Upload all files ===" -ForegroundColor Cyan
$proc = Open-Chrome $uploadUrl
[void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
Start-Sleep -Seconds 4
$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)

# Click file input area
$input = (Get-AllElements $root) | Where-Object {
  try { $_.Current.ControlType.ProgrammaticName -eq 'ControlType.Edit' -and $_.Current.Name -match 'choose|files' } catch { $false }
} | Select-Object -First 1
if (-not $input) {
  $drop = (Get-AllElements $root) | Where-Object { try { $_.Current.Name -match 'choose your files|drag' } catch { $false } } | Select-Object -First 1
  if ($drop) {
    $rect = $drop.Current.BoundingRectangle
    [M]::Click([int]($rect.X+$rect.Width/2), [int]($rect.Y+$rect.Height/2))
  }
}
Start-Sleep -Seconds 2

# File dialog via clipboard paths
Add-Type -AssemblyName System.Windows.Forms
$paths = ($files -join '" "')
[System.Windows.Forms.Clipboard]::SetText($paths)
Start-Sleep -Milliseconds 300
[System.Windows.Forms.SendKeys]::SendWait('^v{ENTER}')
Start-Sleep -Seconds 8

$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
$summary = (Get-AllElements $root) | Where-Object { try { $_.Current.AutomationId -eq 'commit-summary-input' } catch { $false } } | Select-Object -First 1
if ($summary) {
  try { $summary.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).SetValue("Deploy Route Runner static site") } catch {}
}
Start-Sleep -Seconds 1

$commit = Click-Match $root '^Commit changes$'
if (-not $commit) { $commit = Click-Match $root 'Commit changes' }
Write-Host "Commit: $commit"
Start-Sleep -Seconds 12

# Verify GitHub
Write-Host "=== 3. Verify GitHub ===" -ForegroundColor Cyan
$ok = $false
for ($i = 0; $i -lt 12; $i++) {
  try {
    $r = Invoke-WebRequest -Uri "https://raw.githubusercontent.com/$user/$repo/main/index.html" -UseBasicParsing -TimeoutSec 15
    if ($r.StatusCode -eq 200 -and $r.Content.Length -gt 5000) { $ok = $true; Write-Host "GitHub OK: $($r.Content.Length) bytes"; break }
  } catch {}
  Start-Sleep -Seconds 5
}
if (-not $ok) { Write-Host "GitHub upload may still be processing - continuing to Render" -ForegroundColor Yellow }

Write-Host "=== 4. Render static site ===" -ForegroundColor Cyan
$staticUrl = "https://dashboard.render.com/create?type=static"
$blueprintUrl = "https://dashboard.render.com/blueprint/new?repo=https://github.com/$user/$repo"
$proc = Open-Chrome $blueprintUrl
[void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
Start-Sleep -Seconds 4
Click-Match $root 'Sign in|Log in|Connect|Authorize' | Out-Null
Start-Sleep -Seconds 6
$proc = Get-Process chrome | Where-Object { $_.MainWindowHandle -ne 0 } | Sort-Object StartTime -Descending | Select-Object -First 1
[void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
$apply = Click-Match $root 'Apply|Deploy Blueprint|Create|Deploy'
Write-Host "Blueprint: $apply"
Start-Sleep -Seconds 8

# Fallback: manual static site wizard
if (-not $apply) {
  $proc = Open-Chrome $staticUrl
  [void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
  $root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
  Click-Match $root 'Connect|GitHub' | Out-Null
  Start-Sleep -Seconds 5
  $root = [System.Windows.Automation.AutomationElement]::FromHandle((Get-Process chrome | Where-Object { $_.MainWindowHandle -ne 0 } | Sort-Object StartTime -Descending | Select-Object -First 1).MainWindowHandle)
  Click-Match $root $repo | Out-Null
  Start-Sleep -Seconds 3
  Click-Match $root 'Connect|Deploy|Create' | Out-Null
}

Write-Host "=== 5. Poll live URL ===" -ForegroundColor Cyan
for ($i = 0; $i -lt 30; $i++) {
  Start-Sleep -Seconds 10
  try {
    $r = Invoke-WebRequest -Uri $liveUrl -UseBasicParsing -TimeoutSec 25
    if ($r.StatusCode -eq 200 -and $r.Content.Length -gt 10000 -and $r.Content -match 'Australian Route Planner') {
      Write-Host "LIVE: $liveUrl" -ForegroundColor Green
      Start-Process $liveUrl
      exit 0
    }
    Write-Host "  $($r.StatusCode) len=$($r.Content.Length) (waiting...)"
  } catch { Write-Host "  not ready yet ($i)" }
}

Write-Host "Deploy submitted. Check Render dashboard - URL will be: $liveUrl" -ForegroundColor Yellow
Start-Process "https://dashboard.render.com"
exit 1