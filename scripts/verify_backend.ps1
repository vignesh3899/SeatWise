# Quick check that the deployed backend is alive. Run after deploy_backend.ps1.
#   powershell -ExecutionPolicy Bypass -File .\scripts\verify_backend.ps1
param([string]$Project = 'seatwise-94bc5')
Write-Host 'Deployed functions and their runtime:' -ForegroundColor Cyan
firebase functions:list --project $Project
Write-Host ''
Write-Host 'Every function should show runtime nodejs22 (or newer) and region us-central1.' -ForegroundColor Yellow
Write-Host 'Then, in the app (debug build, signed in), open Profile and check no errors in the' -ForegroundColor Yellow
Write-Host 'debug console; a route search proves orsRoute + weatherProxy work end to end.' -ForegroundColor Yellow
Write-Host 'Logs: firebase functions:log --project' $Project
