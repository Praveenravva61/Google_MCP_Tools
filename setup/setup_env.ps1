<#
.SYNOPSIS
  Windows PowerShell version of LaunchMyBakery env setup.
#>

# Allow passing a project id optionally
param(
    [string]$ProjectId
)

# Helper to run a command and write header
function Run-Info($msg) {
    Write-Host "`n=== $msg ===" -ForegroundColor Cyan
}

Run-Info "Starting LaunchMyBakery environment setup"

# Get Project ID from gcloud if not provided
if (-not $ProjectId -or $ProjectId.Trim() -eq "") {
    $ProjectId = (& gcloud config get-value project 2>$null) -join "`n"
    if ($?) { $ProjectId = $ProjectId.Trim() } else { $ProjectId = $null }
}

if (-not $ProjectId) {
    Write-Error "Could not determine Google Cloud Project ID. Run `gcloud config set project YOUR_PROJECT_ID` first or pass -ProjectId."
    exit 1
}

Write-Host "Using project: $ProjectId"

# Enable required APIs
Run-Info "Enabling required Google Cloud APIs (may take a minute)"
& gcloud services enable aiplatform.googleapis.com --project=$ProjectId
& gcloud services enable apikeys.googleapis.com --project=$ProjectId
& gcloud services enable mapstools.googleapis.com --project=$ProjectId

if ($LASTEXITCODE -ne 0) {
    Write-Warning "One or more 'gcloud services enable' commands returned a non-zero exit code. Check output above."
}

# Check & enable MCP services
Run-Info "Checking MCP services"
$enabledServices = & gcloud beta services mcp list --enabled --format="value(name.basename())" --project=$ProjectId 2>$null
if ($LASTEXITCODE -ne 0) { $enabledServices = "" }

if ($enabledServices -notmatch "mapstools.googleapis.com") {
    Write-Host "Enabling MCP service: mapstools.googleapis.com"
    & gcloud beta services mcp enable mapstools.googleapis.com --project=$ProjectId
}
if ($enabledServices -notmatch "bigquery.googleapis.com") {
    Write-Host "Enabling MCP service: bigquery.googleapis.com"
    & gcloud beta services mcp enable bigquery.googleapis.com --project=$ProjectId
}

# Create API Key (Maps)
Run-Info "Creating Google Maps Platform API Key (using gcloud alpha)"
$apiKeyName = "bakery-demo-key-{0}" -f ([int][double]::Parse((Get-Date -UFormat %s)))
# Try to create with format value(keyString) to simplify parsing
$apiKey = & gcloud alpha services api-keys create --display-name="$apiKeyName" --api-target=service=mapstools.googleapis.com --format="value(keyString)" 2>$null

if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrWhiteSpace($apiKey)) {
    Write-Warning "Automatic API key creation failed or returned empty. You can create a key manually in the GCP Console and paste it when prompted."
    $apiKey = Read-Host -Prompt "Enter your Google Maps API Key (paste here)"
}

if ([string]::IsNullOrWhiteSpace($apiKey)) {
    Write-Error "API Key cannot be empty. Exiting."
    exit 1
}

Write-Host "Using Maps API Key: $($apiKey.Substring(0,8) + '...' )"

# Create .env file
Run-Info "Writing .env file"

$scriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$envPath = Join-Path $scriptDir "..\adk_agent\mcp_bakery_app\.env"
$envDir = Split-Path $envPath -Parent

if (-not (Test-Path $envDir)) {
    New-Item -ItemType Directory -Path $envDir -Force | Out-Null
}

@"
GOOGLE_GENAI_USE_VERTEXAI=1
GOOGLE_CLOUD_PROJECT=$ProjectId
GOOGLE_CLOUD_LOCATION=global
MAPS_API_KEY=$apiKey
"@ | Out-File -FilePath $envPath -Encoding UTF8 -Force

Write-Host ""
Write-Host "✅ Environment setup completed!"
Write-Host "Created file: $envPath"

Write-Host ""
Write-Host "Next steps:"
Write-Host "  1) Run: gcloud auth application-default login"
Write-Host "  2) Ensure Billing is enabled for project: $ProjectId"
Write-Host "  3) If you hit permission/alpha-component errors, run: gcloud components update"