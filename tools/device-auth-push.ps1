param([switch]$SkipPush)

$ErrorActionPreference = "Continue"
$ProjectDir = "C:\Users\wordo\Documents\route-runner"
$git = if (Test-Path "C:\Program Files\Git\cmd\git.exe") { "C:\Program Files\Git\cmd\git.exe" } else { Join-Path $ProjectDir ".git-tools\PortableGit\cmd\git.exe" }
$gh = if (Test-Path "$env:LOCALAPPDATA\Programs\gh\gh.exe") { "$env:LOCALAPPDATA\Programs\gh\gh.exe" } else { "C:\Users\wordo\Documents\mybuddy-leaflock\tools\gh\gh.exe" }
$user = "leaflock420-weedman"
$repo = "route-runner"
$complete = "C:\Users\wordo\Documents\mybuddy-leaflock\tools\complete-github-device.ps1"

Set-Location $ProjectDir

function Read-LockedFile([string]$path) {
  if (-not (Test-Path $path)) { return "" }
  try {
    $fs = [IO.File]::Open($path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite)
    try { return (New-Object IO.StreamReader($fs)).ReadToEnd() } finally { $fs.Close() }
  } catch { return "" }
}

function Invoke-Push {
  & $gh auth setup-git
  $remotes = & $git remote 2>&1
  if ($remotes -notcontains "origin") {
    & $git remote add origin "https://github.com/$user/$repo.git"
  }
  & $git branch -M main
  & $git push -u origin main --force
}

& $gh auth status 2>&1 | Out-Null
if ($LASTEXITCODE -eq 0) {
  Write-Host "Already authenticated with gh"
  if (-not $SkipPush) { Invoke-Push }
  exit 0
}

Get-Process -Name gh -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 1

$outFile = Join-Path $ProjectDir "tools\gh-auth-out.txt"
$errFile = Join-Path $ProjectDir "tools\gh-auth-err.txt"
$codeFile = Join-Path $ProjectDir "DEVICE-CODE.txt"
Remove-Item $outFile, $errFile -ErrorAction SilentlyContinue

$null = Start-Process -FilePath $gh -ArgumentList @(
  "auth", "login", "--hostname", "github.com", "--git-protocol", "https", "--web"
) -PassThru -RedirectStandardOutput $outFile -RedirectStandardError $errFile -WindowStyle Hidden

Write-Host "Waiting for device code..."
$code = $null
for ($i = 0; $i -lt 60; $i++) {
  Start-Sleep -Seconds 1
  $text = (Read-LockedFile $outFile) + "`n" + (Read-LockedFile $errFile)
  if ($text -match '([A-F0-9]{4}-[A-F0-9]{4})') { $code = $Matches[1]; break }
}
if (-not $code) { Write-Host "Could not read device code"; exit 1 }

@"
DEVICE CODE: $code

1. If Chrome shows Verify Session - enter password first
2. Go to https://github.com/login/device
3. Enter code: $code
4. Continue as $user
5. Authorize your device
"@ | Set-Content $codeFile

Write-Host ""
Write-Host "DEVICE CODE: $code" -ForegroundColor Yellow
Write-Host "Saved to DEVICE-CODE.txt"
Write-Host ""

if (Test-Path $complete) {
  try { & $complete -Code $code | Out-Host } catch { Write-Host "Automation error: $_" }
} else {
  Start-Process "C:\Program Files\Google\Chrome\Application\chrome.exe" -ArgumentList @(
    "--new-window", "--profile-directory=Default", "https://github.com/login/device"
  )
}

Write-Host "Waiting for authorization (up to 6 min)..."
$authed = $false
for ($i = 0; $i -lt 180; $i++) {
  Start-Sleep -Seconds 2
  & $gh auth status 2>&1 | Out-Null
  if ($LASTEXITCODE -eq 0) { $authed = $true; break }
  if ($i % 15 -eq 14) { Write-Host "  still waiting... ($([int]($i*2))s)" }
}

if (-not $authed) {
  Write-Host "Not authorized yet" -ForegroundColor Red
  exit 1
}

Write-Host "GitHub CLI authenticated!" -ForegroundColor Green
& $gh auth status

if (-not $SkipPush) { Invoke-Push }
exit 0