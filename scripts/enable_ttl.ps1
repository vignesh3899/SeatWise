# OPTIONAL: turns on Firestore TTL policies so expired community data is deleted
# by Firestore itself. The daily purgeExpiredReports function ALREADY removes
# expired data, so this is a second safety net. Needs the gcloud CLI.
#   powershell -ExecutionPolicy Bypass -File .\scripts\enable_ttl.ps1
param([string]$Project = 'seatwise-94bc5')
$ErrorActionPreference = 'Stop'
foreach ($group in 'route_reports','stop_crowd_reports','report_flags') {
    gcloud firestore fields ttls update expireAt --collection-group=$group --enable-ttl --project=$Project
}
Write-Host 'TTL policies requested. They can take a few minutes to become active.'
