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
  $summary = gh run list -R $repo --limit 1 --json status,conclusion,headBranch,workflowName,databaseId `
    --jq 'if length == 0 then "no runs" else "\(.[0].status) / \(.[0].conclusion // "pending") | \(.[0].headBranch) | \(.[0].workflowName) | ID \(.[0].databaseId)" end'
  "{0,-28} {1}" -f $repo, $summary
}