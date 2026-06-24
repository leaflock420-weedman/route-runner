param([string]$Code)
. "$PSScriptRoot\chrome.ps1"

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
      if ($rect.Width -gt 2) { [MouseOps]::Click([int]($rect.X+$rect.Width/2), [int]($rect.Y+$rect.Height/2)); return $el.Current.Name }
    } catch {}
  }
  return $null
}

Open-ChromeTab "https://github.com/login/device" | Out-Null
Start-Sleep -Seconds 6

$proc = Get-Process chrome | Where-Object { $_.MainWindowHandle -ne 0 } | Sort-Object StartTime -Descending | Select-Object -First 1
[void][Microsoft.VisualBasic.Interaction]::AppActivate($proc.Id)
$root = [System.Windows.Automation.AutomationElement]::FromHandle($proc.MainWindowHandle)

$edit = (Get-AllElements $root) | Where-Object { try { $_.Current.ControlType.ProgrammaticName -eq 'ControlType.Edit' } catch { $false } } | Select-Object -First 1
if ($edit) {
  $edit.GetCurrentPattern([System.Windows.Automation.ValuePattern]::Pattern).SetValue($Code)
  [System.Windows.Forms.SendKeys]::SendWait("{ENTER}")
}
Write-Output "Code entered: $Code"
Start-Sleep -Seconds 4

Click-Name $root 'Continue as' | Out-Null
Start-Sleep -Seconds 4
Click-Name $root 'Authorize your device' | Out-Null