param(
  [string]$Message = "chore: trigger pipeline ($(Get-Date -Format 'yyyy-MM-dd HH:mm:ss'))"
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

foreach ($dir in $submodules) {
  if (-not (Test-Path -Path $dir -PathType Container)) {
    Write-Warning "Skipping '$dir': folder not found."
    continue
  }

  Write-Host "[$dir] Triggering pipeline..." -ForegroundColor Cyan
  git -C $dir commit --allow-empty -m $Message
  if ($LASTEXITCODE -ne 0) {
    throw "git commit failed inside '$dir' (exit code $LASTEXITCODE)."
  }

  git -C $dir push
  if ($LASTEXITCODE -ne 0) {
    throw "git push failed inside '$dir' (exit code $LASTEXITCODE)."
  }
}

Write-Host "Done! All 8 pipelines triggered." -ForegroundColor Green
