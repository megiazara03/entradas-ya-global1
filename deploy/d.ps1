<#
.SYNOPSIS
    Automated deployment and teardown script for EntradasYa on AWS EKS.
.DESCRIPTION
    Converts the EntradasYa Markdown deployment runbook into a fail-fast executable PowerShell
    script supporting full deployment, web-only pod scaling (for t3.micro limits), and cluster teardown.
.PARAMETER Action
    The lifecycle operation to perform: 'Deploy' (default) or 'Destroy'.
.PARAMETER AwsAccessKeyId
    AWS Access Key ID (falls back to existing $env:AWS_ACCESS_KEY_ID if omitted).
.PARAMETER AwsSecretAccessKey
    AWS Secret Access Key (falls back to existing $env:AWS_SECRET_ACCESS_KEY if omitted).
.PARAMETER ConsolePrincipalArn
    IAM principal ARN granted EKS console access (defaults to account root ARN).
.PARAMETER ConsoleAccessPolicyArn
    EKS cluster access policy ARN associated with -ConsolePrincipalArn.
.PARAMETER WebOnly
    Scales backend microservices to 0 replicas to fit within the 4-pod limit of t3.micro nodes.
.EXAMPLE
    .\d.ps1 -Action Deploy -AwsAccessKeyId "AKIA..." -AwsSecretAccessKey "..." -WebOnly
.EXAMPLE
    .\d.ps1 -Action Destroy
#>

[CmdletBinding()]
param(
    [Parameter(Mandatory = $false)]
    [ValidateSet("Deploy", "Destroy")]
    [string]$Action = "Deploy",

    [Parameter(Mandatory = $false)]
    [string]$AwsAccessKeyId = $env:AWS_ACCESS_KEY_ID,

    [Parameter(Mandatory = $false)]
    [string]$AwsSecretAccessKey = $env:AWS_SECRET_ACCESS_KEY,

    [Parameter(Mandatory = $false)]
    [string]$Region = "us-east-1",

    [Parameter(Mandatory = $false)]
    [string]$ClusterName = "entradasya",

    [Parameter(Mandatory = $false)]
    [string]$GitHubOwner = "megiazara03",

    [Parameter(Mandatory = $false)]
    [string]$ConsolePrincipalArn = "arn:aws:iam::168692730615:root",

    [Parameter(Mandatory = $false)]
    [string]$ConsoleAccessPolicyArn = "arn:aws:eks::aws:cluster-access-policy/AmazonEKSClusterAdminPolicy",

    [Parameter(Mandatory = $false)]
    [string]$ManifestPath = "C:\Users\Usuario\Documents\m3\er\deploy\k8s-entradasya.yaml",

    [Parameter(Mandatory = $false)]
    [switch]$WebOnly
)

$ErrorActionPreference = "Stop"

function Invoke-CheckedStep {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [string]$StepLabel,

        [Parameter(Mandatory = $true)]
        [string]$FailureSummary,

        [Parameter(Mandatory = $true)]
        [scriptblock]$ActionBlock
    )

    try {
        & $ActionBlock
        if ($LASTEXITCODE -and $LASTEXITCODE -ne 0) {
            throw "Command exited with non-zero status code $LASTEXITCODE."
        }
    }
    catch {
        Write-Host "`n[FAILED] $StepLabel" -ForegroundColor Red
        Write-Host "What failed: $FailureSummary" -ForegroundColor Red
        Write-Host "What happened: $($_.Exception.Message)" -ForegroundColor Yellow
        Write-Host "Execution halted immediately. No subsequent deployment steps were run." -ForegroundColor Red
        exit 1
    }
}

# 1. Verify Prerequisites
Invoke-CheckedStep -StepLabel "[1/5] Verifying prerequisites" -FailureSummary "Prerequisite CLI or credential check failed." -ActionBlock {
    Write-Host "[1/5] Verifying required CLI tools..." -ForegroundColor Cyan
    $requiredTools = @("aws", "eksctl", "kubectl", "gh")
    foreach ($tool in $requiredTools) {
        if (-not (Get-Command $tool -ErrorAction SilentlyContinue)) {
            throw "Required CLI tool '$tool' is not installed or not in PATH."
        }
    }

    if ([string]::IsNullOrWhiteSpace($AwsAccessKeyId) -or [string]::IsNullOrWhiteSpace($AwsSecretAccessKey)) {
        throw "AWS credentials are missing. Provide -AwsAccessKeyId and -AwsSecretAccessKey or set `$env:AWS_ACCESS_KEY_ID and `$env:AWS_SECRET_ACCESS_KEY."
    }

    if ([string]::IsNullOrWhiteSpace($ConsolePrincipalArn)) {
        throw "ConsolePrincipalArn cannot be empty."
    }

    if ([string]::IsNullOrWhiteSpace($ConsoleAccessPolicyArn)) {
        throw "ConsoleAccessPolicyArn cannot be empty."
    }

    $env:AWS_ACCESS_KEY_ID = $AwsAccessKeyId
    $env:AWS_SECRET_ACCESS_KEY = $AwsSecretAccessKey
    $env:AWS_DEFAULT_REGION = $Region
    $global:LASTEXITCODE = 0
}

if ($Action -eq "Destroy") {
    Invoke-CheckedStep -StepLabel "[Teardown] Deleting EKS cluster" -FailureSummary "Failed to delete EKS cluster '$ClusterName' in '$Region'." -ActionBlock {
        Write-Host "[Teardown] Deleting EKS cluster '$ClusterName' in '$Region'..." -ForegroundColor Yellow
        eksctl delete cluster --name $ClusterName --region $Region
    }
    Write-Host "[Teardown] Cluster '$ClusterName' deleted successfully." -ForegroundColor Green
    exit 0
}

# 2. Create EKS Cluster (Free Tier t3.micro: max 4 pods per node) aqui se indica la cantida de NODOS
Invoke-CheckedStep -StepLabel "[2/5] Creating EKS cluster" -FailureSummary "eksctl failed to create cluster '$ClusterName' in '$Region' (check if a cluster or CloudFormation stack already exists)." -ActionBlock {
    Write-Host "[2/5] Creating EKS cluster '$ClusterName' in '$Region' (t3.micro x 2)..." -ForegroundColor Cyan
    eksctl create cluster `
        --name $ClusterName `
        --region $Region `
        --nodegroup-name workers `
        --node-type t3.micro `
        --nodes 2 `
        --managed
}

# 2b. Configure Console IAM Access Entry & Policy
Invoke-CheckedStep -StepLabel "[2b/5] Configuring console IAM access entry" -FailureSummary "Failed to create or associate EKS access entry for '$ConsolePrincipalArn'." -ActionBlock {
    Write-Host "[2b/5] Configuring console IAM access entry for $ConsolePrincipalArn..." -ForegroundColor Cyan
    $existingEntry = $false
    try {
        aws eks describe-access-entry `
            --cluster-name $ClusterName `
            --region $Region `
            --principal-arn $ConsolePrincipalArn `
            --output json 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0) {
            $existingEntry = $true
        }
    }
    catch {
        $existingEntry = $false
    }

    if (-not $existingEntry) {
        aws eks create-access-entry `
            --cluster-name $ClusterName `
            --region $Region `
            --principal-arn $ConsolePrincipalArn `
            --type STANDARD | Out-Null
    }
    else {
        Write-Host "  -> Access entry already exists for $ConsolePrincipalArn; ensuring policy is associated." -ForegroundColor Gray
    }

    aws eks associate-access-policy `
        --cluster-name $ClusterName `
        --region $Region `
        --principal-arn $ConsolePrincipalArn `
        --policy-arn $ConsoleAccessPolicyArn `
        --access-scope type=cluster | Out-Null
}

# 3. Generate kubeconfig & Update GitHub Secrets across all 8 microservices
Invoke-CheckedStep -StepLabel "[3/5] Generating kubeconfig and updating GitHub secrets" -FailureSummary "Failed to write kubeconfig for '$ClusterName' or update KUBE_CONFIG secrets in GitHub." -ActionBlock {
    Write-Host "[3/5] Writing kubeconfig and updating KUBE_CONFIG secret in GitHub..." -ForegroundColor Cyan
    eksctl utils write-kubeconfig --cluster $ClusterName --region $Region

    $kubeConfigPath = Join-Path $HOME ".kube\config"
    if (-not (Test-Path $kubeConfigPath)) {
        throw "kubeconfig file not found at $kubeConfigPath"
    }

    $kubeB64 = [Convert]::ToBase64String([IO.File]::ReadAllBytes($kubeConfigPath))
    $repos = @("auth", "checkin", "events", "notifications", "orders", "payments", "tickets", "web")

    foreach ($r in $repos) {
        Write-Host "  -> Updating KUBE_CONFIG for $GitHubOwner/$r" -ForegroundColor Gray
        gh secret set KUBE_CONFIG -R "$GitHubOwner/$r" -b $kubeB64
    }
}

# 4. Deploy Kubernetes Manifests
Invoke-CheckedStep -StepLabel "[4/5] Applying Kubernetes manifest" -FailureSummary "kubectl failed to apply '$ManifestPath' or scale deployments." -ActionBlock {
    Write-Host "[4/5] Applying Kubernetes manifest: $ManifestPath..." -ForegroundColor Cyan
    if (-not (Test-Path $ManifestPath)) {
        throw "Kubernetes manifest not found at $ManifestPath"
    }

    kubectl apply -f $ManifestPath

    if ($WebOnly) {
        Write-Host "[4b/5] -WebOnly switch enabled: Scaling backend deployments to 0 to free pod slots..." -ForegroundColor Yellow
        kubectl scale deployment `
            entradasya-auth `
            entradasya-events `
            entradasya-checkin `
            entradasya-orders `
            entradasya-payments `
            entradasya-tickets `
            --replicas=0
    }
}

# 5. Verify Deployment Status
Invoke-CheckedStep -StepLabel "[5/5] Verifying cluster resources" -FailureSummary "kubectl failed to query service or pod status from the cluster." -ActionBlock {
    Write-Host "[5/5] Checking LoadBalancer service and pod status..." -ForegroundColor Cyan
    kubectl get svc entradasya-web
    kubectl get pods
}

Write-Host "`nDeployment sequence completed successfully!" -ForegroundColor Green
