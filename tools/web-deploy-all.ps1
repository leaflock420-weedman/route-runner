# Deploy Route Runner via logged-in Chrome (no gh CLI needed)
$ErrorActionPreference = "Continue"
$ProjectDir = "C:\Users\wordo\Documents\route-runner"
$user = "leaflock420-weedman"
$repo = "route-runner"

Add-Type -AssemblyName UIAutomationClient
Add-Type -AssemblyName UIAutomationTypes
Add-Type -AssemblyName Microsoft.VisualBasic
Add-Type -AssemblyName System.Windows.Forms
Add-Type @"
using System; using System.Runtime.InteropServices;
public class MouseOps {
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
      if ($rect.Width -gt 2) {
        [MouseOps]::Click([int]($rect.X+$rect.Width/2), [int]($rect.Y+$rect.Height/2))
        return "$($el.Current.Name) [clicked]"
      }
    } catch {}
  }
  return $null
}

function Open-Chrome([string]$url) {
  Start-Process "C:\Program Files\Google\Chrome\Application\chrome.exe" -ArgumentList @(
    "--new-window", "--profile-directory=Default", $url
  )
  Start-Sleep -Seconds 12
  return Get-Process chrome | Where-Object { $_.MainWindowHandle -ne 0 } | Sort-Object StartTime -Descending | Select-Object -First 1
}

# Step 1: Create repo if needed
Write-Host "Step 1: Create GitHub repo" -ForegroundColor Cyan
$newUrl = "https://github.com/new?name=$repo&description=Australian+delivery+route+planner&visibility=public"
$proc = Open-Chrome $newUrl
[void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
$created = Click-Match $root 'Create repository'
Write-Host "Create repo: $created"
Start-Sleep -Seconds 8

# Step 2: Upload all files
Write-Host "Step 2: Upload files" -ForegroundColor Cyan
$uploadUrl = "https://github.com/$user/$repo/upload/main"
$proc = Open-Chrome $uploadUrl
[void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
Start-Sleep -Seconds 3
$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)

$files = @(
  "$ProjectDir\index.html",
  "$ProjectDir\manifest.json",
  "$ProjectDir\sw.js",
  "$ProjectDir\render.yaml",
  "$ProjectDir\README.md",
  "$ProjectDir\.gitignore",
  "$ProjectDir\icons\icon.svg",
  "$ProjectDir\icons\icon-192.svg"
) | Where-Object { Test-Path $_ }

$choose = (Get-AllElements $root) | Where-Object {
  try { $_.Current.Name -match 'choose your files|Choose your files|drag' } catch { $false }
} | Select-Object -First 1
if ($choose) {
  $rect = $choose.Current.BoundingRectangle
  [MouseOps]::Click([int]($rect.X+$rect.Width/2), [int]($rect.Y+$rect.Height/2))
}
Start-Sleep -Seconds 2
Set-Clipboard ('"' + ($files -join '" "') + '"')
[System.Windows.Forms.SendKeys]::SendWait("^v{ENTER}")
Start-Sleep -Seconds 6

$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
$msg = (Get-AllElements $root) | Where-Object { try { $_.Current.AutomationId -eq 'commit-summary-input' } catch { $false } } | Select-Object -First 1
if ($msg) {
  try { $msg.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).SetValue("Route Runner - delivery planner with OSRM routing") } catch {}
}
$commit = Click-Match $root '^Commit changes$'
Write-Host "Commit: $commit"
Start-Sleep -Seconds 10

# Step 3: Render
Write-Host "Step 3: Render deploy" -ForegroundColor Cyan
$renderUrl = "https://dashboard.render.com/blueprint/new?repo=https://github.com/$user/$repo"
$proc = Open-Chrome $renderUrl
[void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
Start-Sleep -Seconds 4
Click-Match $root 'Sign in|Log in|Connect GitHub|Authorize' | Out-Null
Start-Sleep -Seconds 5
$root = [System.Windows.Automation.AutomationElement]::FromHandle((Get-Process chrome | Where-Object { $_.MainWindowHandle -ne 0 } | Sort-Object StartTime -Descending | Select-Object -First 1).MainWindowHandle)
$deploy = Click-Match $root 'Apply|Deploy Blueprint|Create|Deploy'
Write-Host "Render: $deploy"

Write-Host ""
Write-Host "GitHub: https://github.com/$user/$repo" -ForegroundColor Green
Write-Host "Render: https://leaflock-route-runner.onrender.com (after deploy completes)" -ForegroundColor Green

for ($i = 0; $i -lt 18; $i++) {
  Start-Sleep -Seconds 10
  try {
    $r = Invoke-WebRequest -Uri "https://leaflock-route-runner.onrender.com" -UseBasicParsing -TimeoutSec 20
    if ($r.StatusCode -eq 200 -and $r.Content -match 'Route Runner|Australian Route Planner') {
      Write-Host "LIVE: https://leaflock-route-runner.onrender.com" -ForegroundColor Green
      Start-Process "https://leaflock-route-runner.onrender.com"
      break
    }
  } catch {}
}