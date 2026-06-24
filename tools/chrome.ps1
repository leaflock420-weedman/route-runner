# Open URL in a new Chrome tab (same window, not a new window)
function Open-ChromeTab([string]$Url) {
  Start-Process "C:\Program Files\Google\Chrome\Application\chrome.exe" -ArgumentList @(
    "--profile-directory=Default", "--new-tab", $Url
  )
  Start-Sleep -Seconds 10
  return Get-Process chrome -ErrorAction SilentlyContinue |
    Where-Object { $_.MainWindowHandle -ne 0 } |
    Sort-Object StartTime -Descending |
    Select-Object -First 1
}