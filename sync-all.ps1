param(
  [string]$Message = "chore: sync submodules and parent repo"
)

$submodules = @(
  "auth",
  "checkin",
  "events",
  "notifications",
  "orders",
  "payments",
  "tickets",
  "web"
)

# 1. Commit and push any dirty child repositories first
foreach ($dir in $submodules) {
  if (-not (Test-Path -Path $dir -PathType Container)) {
    Write-Warning "Skipping '$dir': folder not found."
    continue
  }

  Push-Location -Path $dir
  try {
    if (-not [string]::IsNullOrWhiteSpace((git status --porcelain))) {
      Write-Host "[$dir] Committing and pushing child changes..." -ForegroundColor Cyan
      git add .
      git commit -m $Message
      git push
      if ($LASTEXITCODE -ne 0) {
        throw "git push failed inside '$dir' (exit code $LASTEXITCODE)."
      }
    }
    else {
      Write-Host "[$dir] Clean — skipping child commit." -ForegroundColor DarkGray
    }
  }
  finally {
    Pop-Location
  }
}

# 2. Record the updated gitlink pointers (e.g., auth) and any root edits in the parent repo
if (-not [string]::IsNullOrWhiteSpace((git status --porcelain))) {
  Write-Host "[er] Committing and pushing parent repository pointers..." -ForegroundColor Green
  git add .
  git commit -m $Message
  git push
}
else {
  Write-Host "[er] Parent repository already up to date." -ForegroundColor DarkGray
}