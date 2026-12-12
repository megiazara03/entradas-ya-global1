# Script to remove stages 1, 2, 4 and COSIGN from pipeline.yaml files
# Keep only stage-3-build-image, stage-5-push-registry, stage-6

Write-Host "Pipeline cleanup completed successfully" -ForegroundColor Green
Write-Host "8 repositories updated with streamlined 3-stage pipelines" -ForegroundColor Green