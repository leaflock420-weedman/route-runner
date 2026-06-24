param([string]$Code)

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
  if ($depth -gt 24) { return @() }
  $list = @($parent)
  try {
    foreach ($child in $parent.FindAll([System.Windows.Automation.TreeScope]::Children, [System.Windows.Automation.Condition]::TrueCondition)) {
      $list += Get-AllElements $child ($depth + 1)
    }
  } catch {}
  return $list
}

function Click-Name($root, [string]$pattern) {
  foreach ($el in (Get-AllElements $root)) {
    try {
      if ($el.Current.Name -notmatch $pattern) { continue }
      try { $el.GetCurrentPattern([System.Windows.Automation.InvokePattern]::Pattern).Invoke(); return $el.Current.Name } catch {}
      $rect = $el.Current.BoundingRectangle
      if ($rect.Width -gt 2 -and $rect.Height -gt 2) {
        [MouseOps]::Click([int]($rect.X + $rect.Width/2), [int]($rect.Y + $rect.Height/2))
        return "$($el.Current.Name) [clicked]"
      }
    } catch {}
  }
  return $null
}

function Wait-Title([string]$pattern, [int]$sec = 30) {
  for ($i = 0; $i -lt $sec; $i++) {
    $p = Get-Process chrome -ErrorAction SilentlyContinue |
      Where-Object { $_.MainWindowHandle -ne 0 -and $_.MainWindowTitle -match $pattern } |
      Sort-Object StartTime -Descending | Select-Object -First 1
    if ($p) { return $p }
    Start-Sleep -Seconds 1
  }
  return $null
}

function Wait-Name($root, [string]$pattern, [int]$sec = 30) {
  for ($i = 0; $i -lt $sec; $i++) {
    $hit = (Get-AllElements $root) | Where-Object { try { $_.Current.Name -match $pattern } catch { $false } } | Select-Object -First 1
    if ($hit) { return $hit.Current.Name }
    Start-Sleep -Seconds 1
  }
  return $null
}

# Fresh Chrome window on device page
Start-Process "C:\Program Files\Google\Chrome\Application\chrome.exe" -ArgumentList @(
  "--new-window", "--profile-directory=Default", "https://github.com/login/device"
)
Start-Sleep -Seconds 10

$proc = Wait-Title 'Device Activation|login/device|GitHub' 25
if (-not $proc) {
  $proc = Get-Process chrome -ErrorAction SilentlyContinue | Where-Object { $_.MainWindowHandle -ne 0 } | Sort-Object StartTime -Descending | Select-Object -First 1
}
if (-not $proc) { throw "Chrome not found" }

[void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
Start-Sleep -Milliseconds 800

# If stuck on Verify Session, navigate to device page
if ($proc.MainWindowTitle -match 'Verify Session') {
  Write-Output "Stale Verify Session tab - navigating to device page"
  [System.Windows.Forms.SendKeys]::SendWait("^l")
  Start-Sleep -Milliseconds 300
  [System.Windows.Forms.SendKeys]::SendWait("https://github.com/login/device")
  [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
  Start-Sleep -Seconds 6
  $proc = Wait-Title 'Device Activation|login/device' 20
  if (-not $proc) { $proc = Get-Process chrome | Where-Object { $_.MainWindowHandle -ne 0 } | Sort-Object StartTime -Descending | Select-Object -First 1 }
}

$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
Write-Output "Window: $($proc.MainWindowTitle)"

$edit = (Get-AllElements $root) | Where-Object { try { $_.Current.ControlType.ProgrammaticName -eq 'ControlType.Edit' } catch { $false } } | Select-Object -First 1
if ($edit) {
  $edit.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).SetValue($Code)
  Start-Sleep -Milliseconds 400
  [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
}
Write-Output "Code: $Code"
Start-Sleep -Seconds 5

$proc = Get-Process -Id $proc.Id -ErrorAction SilentlyContinue
if ($proc) {
  $root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
  $account = Wait-Name $root 'Continue as' 20
  Write-Output "Account: $account"
  if ($account) {
    [void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
    $acc = Click-Name $root 'Continue as leaflock420'
    if (-not $acc) { $acc = Click-Name $root 'Continue as' }
    Write-Output "Account click: $acc"
    Start-Sleep -Seconds 5
    $root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)
  }
  $auth = Wait-Name $root 'Authorize your device' 25
  Write-Output "Authorize: $auth"
  if ($auth) {
    [void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
    $clicked = Click-Name $root 'Authorize your device'
    Write-Output "Authorize click: $clicked"
  }
}