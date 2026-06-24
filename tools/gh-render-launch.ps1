# gh auth -> git push -> Render launch
$ErrorActionPreference = "Continue"
$ProjectDir = Split-Path $PSScriptRoot -Parent
$git = Join-Path $ProjectDir ".git-tools\PortableGit\cmd\git.exe"
$gh = "C:\Users\wordo\Documents\mybuddy-leaflock\tools\gh\gh.exe"
$user = "leaflock420-weedman"
$repo = "route-runner"
$tokenFile = Join-Path $ProjectDir "tools\github-token.txt"

Set-Location $ProjectDir

function Ensure-GhAuth {
  & $gh auth status 2>&1 | Out-Null
  if ($LASTEXITCODE -eq 0) { return $true }

  Write-Host "=== GitHub CLI login ===" -ForegroundColor Cyan
  Write-Host "If Chrome shows Verify Session, enter your password first." -ForegroundColor Yellow

  if (Test-Path $tokenFile) {
    Get-Content $tokenFile -Raw | & $gh auth login --with-token 2>&1 | Out-Null
    & $gh auth status 2>&1 | Out-Null
    if ($LASTEXITCODE -eq 0) { return $true }
  }

  & "$ProjectDir\tools\device-auth-push.ps1" -SkipPush
  return ($LASTEXITCODE -eq 0)
}

# Commit deploy tooling
& $git add -A 2>&1 | Out-Null
$dirty = & $git status --porcelain 2>&1
if ($dirty) {
  & $git -c user.email="$user@users.noreply.github.com" -c user.name="$user" commit -m "Add gh/render deploy scripts and tooling" 2>&1 | Out-Null
}

if (-not (Ensure-GhAuth)) {
  Write-Host ""
  Write-Host "Auth incomplete. Options:" -ForegroundColor Yellow
  Write-Host "1. Complete device login in Chrome, then re-run: .\tools\gh-render-launch.ps1"
  Write-Host "2. Or save a GitHub token to tools\github-token.txt and re-run"
  exit 1
}

& $gh auth setup-git

$remotes = & $git remote 2>&1
if ($remotes -notcontains "origin") {
  & $git remote add origin "https://github.com/$user/$repo.git"
}

& $git branch -M main

Write-Host "=== Pushing to GitHub ===" -ForegroundColor Cyan
& $git push -u origin main --force
if ($LASTEXITCODE -ne 0) {
  Write-Host "Push failed" -ForegroundColor Red
  exit 1
}

Write-Host "Pushed: https://github.com/$user/$repo" -ForegroundColor Green

Write-Host "=== Render launch ===" -ForegroundColor Cyan
& "$ProjectDir\tools\deploy-render.ps1"

Write-Host ""
Write-Host "Done." -ForegroundColor Green
Write-Host "App:  https://leaflock-route-runner.onrender.com"
Write-Host "Repo: https://github.com/$user/$repo"