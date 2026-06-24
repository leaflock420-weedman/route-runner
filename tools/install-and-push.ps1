# Uses system Git + installed gh CLI
$ErrorActionPreference = "Continue"
$ProjectDir = "C:\Users\wordo\Documents\route-runner"
$git = "C:\Program Files\Git\cmd\git.exe"
$gh = "$env:LOCALAPPDATA\Programs\gh\gh.exe"
$user = "leaflock420-weedman"
$repo = "route-runner"

# Add to user PATH permanently
$gitCmd = "C:\Program Files\Git\cmd"
$gitUsr = "C:\Program Files\Git\usr\bin"
$ghDir = "$env:LOCALAPPDATA\Programs\gh"
$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
foreach ($p in @($gitCmd, $gitUsr, $ghDir)) {
  if ($userPath -notlike "*$p*") { $userPath = "$p;$userPath" }
}
[Environment]::SetEnvironmentVariable("Path", $userPath, "User")
$env:Path = "$gitCmd;$gitUsr;$ghDir;" + $env:Path

Set-Location $ProjectDir
& $git add -A
& $git -c user.email="$user@users.noreply.github.com" -c user.name="$user" commit -m "Route Runner - full app + Render config" 2>&1 | Out-Null

& $gh auth status 2>&1 | Out-Null
if ($LASTEXITCODE -ne 0) {
  Write-Host "Starting GitHub login in Chrome..." -ForegroundColor Cyan
  & "$ProjectDir\tools\device-auth-push.ps1" -SkipPush
  if ($LASTEXITCODE -ne 0) { exit 1 }
}

& $gh auth setup-git
$remotes = & $git remote 2>&1
if ($remotes -notcontains "origin") {
  & $git remote add origin "https://github.com/$user/$repo.git"
}
& $git branch -M main
& $git push -u origin main --force

if ($LASTEXITCODE -eq 0) {
  Write-Host "Pushed: https://github.com/$user/$repo" -ForegroundColor Green
  & "$ProjectDir\tools\deploy-only.ps1"
} else {
  Write-Host "Push failed" -ForegroundColor Red
  exit 1
}