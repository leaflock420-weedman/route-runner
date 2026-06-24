# Render deploy only (skip gh — repo already on GitHub)
$ErrorActionPreference = "Continue"
Write-Host "=== Render deploy only ===" -ForegroundColor Cyan
Write-Host "Repo: https://github.com/leaflock420-weedman/route-runner"
& "$PSScriptRoot\deploy-render.ps1"