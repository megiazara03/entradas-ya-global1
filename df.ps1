$ErrorActionPreference = 'Stop'

$owner = 'megiazara03'
$repos = @(
    'auth'
    'checkin'
    'events'
    'notifications'
    'orders'
    'payments'
    'tickets'
    'web'
)

# Replace each 'x' with the real credential before running
$secrets = [ordered]@{
    DOCKERHUB_TOKEN       = 'dckr_pat_iTnackbtlBD_nz1E1VNjg8IaxCU'
    DOCKERHUB_USERNAME    = 'temos42932'
    AWS_ACCESS_KEY_ID     = 'AKIASORW6ZL36VQGE254'
    AWS_SECRET_ACCESS_KEY = 'OlGr1HDRuQY5VbW4irvVyAH6BpKT7jjYR74JcaJf'
}

# Adjust the variable name if your workflow expects a different identifier
$variableName = 'DOCKER_IMAGE_REPO'

foreach ($repo in $repos) {
    $fullRepo = "$owner/${repo}1"
    Write-Host "`n==> Configuring $fullRepo" -ForegroundColor Cyan

    foreach ($entry in $secrets.GetEnumerator()) {
        $entry.Value | gh secret set $entry.Key --repo $fullRepo
        if ($LASTEXITCODE -ne 0) {
            throw "Failed to set secret '$($entry.Key)' on '$fullRepo'"
        }
    }

    $variableValue = "temos42932/entradasya-$repo"
    gh variable set $variableName --body $variableValue --repo $fullRepo
    if ($LASTEXITCODE -ne 0) {
        throw "Failed to set variable '$variableName' on '$fullRepo'"
    }
}