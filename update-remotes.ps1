$ErrorActionPreference = 'Stop'

$owner   = 'megiazara03'
$baseDir = 'C:\Users\Usuario\Documents\m3\er'
$repos   = @(
    'auth'
    'checkin'
    'events'
    'notifications'
    'orders'
    'payments'
    'tickets'
    'web'
)

foreach ($repo in $repos) {
    $repoPath = Join-Path $baseDir $repo
    $newUrl   = "https://github.com/$owner/${repo}1.git"

    if (-not (Test-Path (Join-Path $repoPath '.git'))) {
        Write-Warning "Skipping '$repoPath': not a Git repository."
        continue
    }

    git -C $repoPath remote set-url origin $newUrl
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to update remote for '$repo'"
    }

    Write-Host "Updated $repo -> $newUrl" -ForegroundColor Green
    git -C $repoPath remote -v
}
