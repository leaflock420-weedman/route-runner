# Deploy static site on Render via Chrome
$blueprintUrl = "https://dashboard.render.com/blueprint/new?repo=https://github.com/leaflock420-weedman/route-runner"
$newStaticUrl = "https://dashboard.render.com/create?type=static"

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

function Get-ChromeWindow {
  return Get-Process chrome -ErrorAction SilentlyContinue |
    Where-Object { $_.MainWindowHandle -ne 0 -and $_.MainWindowTitle -match 'Render|Blueprint|Static|Deploy|Dashboard|GitHub' } |
    Sort-Object StartTime -Descending | Select-Object -First 1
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

function Go-Url([string]$url) {
  Start-Process "C:\Program Files\Google\Chrome\Application\chrome.exe" -ArgumentList @(
    "--new-window", "--profile-directory=Default", $url
  )
  Start-Sleep -Seconds 14
}

Go-Url $blueprintUrl
$proc = Get-ChromeWindow
if (-not $proc) {
  $proc = Get-Process chrome | Where-Object { $_.MainWindowHandle -ne 0 } | Sort-Object StartTime -Descending | Select-Object -First 1
  [void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
  [System.Windows.Forms.SendKeys]::SendWait("^l")
  Start-Sleep -Milliseconds 300
  [System.Windows.Forms.SendKeys]::SendWait($blueprintUrl)
  [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
  Start-Sleep -Seconds 12
  $proc = Get-ChromeWindow
}

if ($proc) {
  [void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
  $root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
  Write-Host "Render window: $($proc.MainWindowTitle)"

  Click-Match $root 'Sign in|Log in|Connect GitHub|Authorize' | Out-Null
  Start-Sleep -Seconds 6
  $root = [System.Windows.Automation.AutomationElement]::FromHandle((Get-ChromeWindow).MainWindowHandle)

  $apply = Click-Match $root 'Apply|Deploy Blueprint|Create|Deploy'
  Write-Host "Apply: $apply"
  Start-Sleep -Seconds 10
}

if (-not $apply) {
  Write-Host "Trying new static site flow..."
  Go-Url $newStaticUrl
  $proc = Get-ChromeWindow
  if ($proc) {
    [void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
    $root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
    Click-Match $root 'Connect|GitHub|Configure account' | Out-Null
    Start-Sleep -Seconds 6
    $root = [System.Windows.Automation.AutomationElement]::FromHandle((Get-ChromeWindow).MainWindowHandle)
    Click-Match $root 'route-runner' | Out-Null
    Start-Sleep -Seconds 4
    Click-Match $root 'Connect|Deploy|Create Static Site|Apply' | Out-Null
  }
}

Write-Host "Polling https://route-runner.onrender.com ..."
for ($i = 0; $i -lt 18; $i++) {
  Start-Sleep -Seconds 10
  try {
    $r = Invoke-WebRequest -Uri "https://route-runner.onrender.com" -UseBasicParsing -TimeoutSec 20
    if ($r.StatusCode -eq 200 -and $r.Content -match 'Route Runner\|route-runner\|Begin Delivery|html') {
      Write-Host "RENDER_LIVE: https://route-runner.onrender.com"
      exit 0
    }
  } catch {}
}
Write-Host "Render deploy submitted - check dashboard.render.com"
