# Route Runner — GitHub push + Render deploy
$ErrorActionPreference = "Continue"
Set-Location "C:\Users\wordo\Documents\route-runner"
Write-Host "=== Route Runner Go Live ===" -ForegroundColor Cyan
Write-Host "GitHub: https://github.com/leaflock420-weedman/route-runner"
Write-Host ""

& "$PSScriptRoot\tools\gh-render-launch.ps1"