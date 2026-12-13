# Deploys the SeatWise backend (Cloud Functions + Firestore rules/indexes).
# Run from the project root in the VS Code terminal:
#   powershell -ExecutionPolicy Bypass -File .\scripts\deploy_backend.ps1
# You need: Node.js 22, the Firebase CLI (npm i -g firebase-tools), `firebase login`,
# and the project on the Blaze (pay-as-you-go) plan. See docs/SECURITY.md.
param([string]$Project = 'seatwise-94bc5')
$ErrorActionPreference = 'Stop'

Write-Host "1/5  Installing and testing the functions..." -ForegroundColor Cyan
npm --prefix functions install
npm --prefix functions test
if ($LASTEXITCODE -ne 0) { throw 'Function tests failed. Fix them before deploying.' }

Write-Host "2/5  Setting secrets (press Enter to keep an existing value)..." -ForegroundColor Cyan
foreach ($name in 'OPEN_ROUTE_API_KEY','OPEN_WEATHER_API_KEY','OPENCELLID_API_KEY','REPORT_SALT') {
    $answer = Read-Host "Set $name now? (y/N)"
    if ($answer -eq 'y') { firebase functions:secrets:set $name --project $Project }
}

Write-Host "3/5  Deploying Firestore rules and indexes..." -ForegroundColor Cyan
firebase deploy --only firestore:rules,firestore:indexes --project $Project

Write-Host "4/5  Deploying Cloud Functions..." -ForegroundColor Cyan
firebase deploy --only functions --project $Project

Write-Host "5/5  Done. Verify with docs/SECURITY.md section 'Verify the deployment'." -ForegroundColor Green
