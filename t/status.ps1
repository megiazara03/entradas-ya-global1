$repos = @(
  "megiazara03/web1",
  "megiazara03/tickets1",
  "megiazara03/payments1",
  "megiazara03/orders1",
  "megiazara03/notifications1",
  "megiazara03/events1",
  "megiazara03/checkin1",
  "megiazara03/auth1"
)

foreach ($repo in $repos) {
  $raw = gh run list -R $repo --limit 1 --json status,conclusion,headBranch,workflowName,databaseId,createdAt,updatedAt
  $runs = $raw | ConvertFrom-Json

  if (-not $runs -or $runs.Count -eq 0) {
    "{0,-28} no runs" -f $repo
    continue
  }

  $r = $runs[0]
  $started    = ([datetime]$r.createdAt).ToLocalTime()
  $finished   = ([datetime]$r.updatedAt).ToLocalTime()
  $startStr   = $started.ToString("yyyy-MM-dd HH:mm:ss")
  $finishStr  = if ($r.status -eq "completed") { $finished.ToString("HH:mm:ss") } else { "in-flight" }
  $elapsedSec = [math]::Max(0, [int]($finished - $started).TotalSeconds)
  $conclusion = if ($r.conclusion) { $r.conclusion } else { "pending" }

  $line = "{0} -> {1} ({2,3}s) | {3} / {4} | {5} | {6} | ID {7}" -f `
    $startStr, $finishStr, $elapsedSec, $r.status, $conclusion, $r.headBranch, $r.workflowName, $r.databaseId

  "{0,-28} {1}" -f $repo, $line
}