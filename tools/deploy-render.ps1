# Deploy Route Runner static site on Render via Chrome
$blueprintUrl = "https://dashboard.render.com/blueprint/new?repo=https://github.com/leaflock420-weedman/route-runner"
$liveUrl = "https://leaflock-route-runner.onrender.com"

Copy-Item "C:\Users\wordo\Documents\mybuddy-leaflock\tools\deploy-render.ps1" -Destination "$env:TEMP\deploy-render-base.ps1" -Force
$script = Get-Content "$env:TEMP\deploy-render-base.ps1" -Raw
$script = $script -replace 'mybuddy-leaflock', 'route-runner'
$script = $script -replace 'MyBuddy\|LeafLock\|pharmacy', 'Route Runner\|route-runner\|Begin Delivery'
$script | Set-Content "$PSScriptRoot\deploy-render-run.ps1"
& "$PSScriptRoot\deploy-render-run.ps1"

Write-Host "Polling $liveUrl ..."
for ($i = 0; $i -lt 24; $i++) {
  Start-Sleep -Seconds 10
  try {
    $r = Invoke-WebRequest -Uri $liveUrl -UseBasicParsing -TimeoutSec 20
    if ($r.StatusCode -eq 200 -and $r.Content -match 'Route Runner|Begin Delivery|Australian Route Planner') {
      Write-Host "LIVE: $liveUrl" -ForegroundColor Green
      Start-Process $liveUrl
      exit 0
    }
  } catch {}
}
Write-Host "Deploy submitted - check dashboard.render.com"