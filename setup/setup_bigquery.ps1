$PROJECT_ID = (gcloud config get-value project).Trim()
$DATASET_NAME = "mcp_bakery"
$LOCATION = "US"

$BUCKET_NAME = "gs://mcp-bakery-data-$PROJECT_ID"

Write-Host "------------------------------------------------"
Write-Host "MCP Bakery Demo Setup"
Write-Host "Project: $PROJECT_ID"
Write-Host "Dataset: $DATASET_NAME"
Write-Host "Bucket:  $BUCKET_NAME"
Write-Host "------------------------------------------------"

# 1. Bucket Setup
Write-Host "[1/7] Checking bucket..."
gcloud storage buckets describe $BUCKET_NAME 2>$null

if ($LASTEXITCODE -eq 0) {
    Write-Host "Bucket already exists."
} else {
    Write-Host "Creating bucket..."
    gcloud storage buckets create $BUCKET_NAME --location=$LOCATION
}

# 2. Upload CSV
Write-Host "[2/7] Uploading CSV files..."
gcloud storage cp data/*.csv $BUCKET_NAME

# 3. Dataset Setup
Write-Host "[3/7] Creating dataset..."
bq show "$($PROJECT_ID):$($DATASET_NAME)" 2>$null

if ($LASTEXITCODE -eq 0) {
    Write-Host "Dataset already exists."
} else {
    Write-Host "Creating dataset..."
    bq mk --location=$LOCATION --dataset "$($PROJECT_ID):$($DATASET_NAME)"
}

# Table Paths — plain strings, no backticks needed here
$DEMOGRAPHICS_TABLE = "$PROJECT_ID.$DATASET_NAME.demographics"
$PRICES_TABLE       = "$PROJECT_ID.$DATASET_NAME.bakery_prices"
$SALES_TABLE        = "$PROJECT_ID.$DATASET_NAME.sales_history_weekly"
$TRAFFIC_TABLE      = "$PROJECT_ID.$DATASET_NAME.foot_traffic"

# 4. Demographics
Write-Host "[4/7] Creating demographics table..."
$QUERY = "CREATE OR REPLACE TABLE ``$($DEMOGRAPHICS_TABLE)`` (
    zip_code STRING,
    city STRING,
    neighborhood STRING,
    total_population INT64,
    median_age FLOAT64,
    bachelors_degree_pct FLOAT64,
    foot_traffic_index FLOAT64
);"
bq query --use_legacy_sql=false $QUERY

bq load --source_format=CSV --skip_leading_rows=1 --replace --autodetect `
    "$($PROJECT_ID):$($DATASET_NAME).demographics" `
    "$BUCKET_NAME/demographics.csv"

# 5. Bakery Prices
Write-Host "[5/7] Creating bakery_prices table..."
$QUERY = "CREATE OR REPLACE TABLE ``$($PRICES_TABLE)`` (
    store_name STRING,
    product_type STRING,
    price FLOAT64,
    region STRING,
    is_organic BOOL
);"
bq query --use_legacy_sql=false $QUERY

bq load --source_format=CSV --skip_leading_rows=1 --replace --autodetect `
    "$($PROJECT_ID):$($DATASET_NAME).bakery_prices" `
    "$BUCKET_NAME/bakery_prices.csv"

# 6. Sales History
Write-Host "[6/7] Creating sales_history_weekly table..."
$QUERY = "CREATE OR REPLACE TABLE ``$($SALES_TABLE)`` (
    week_start_date DATE,
    store_location STRING,
    product_type STRING,
    quantity_sold INT64,
    total_revenue FLOAT64
);"
bq query --use_legacy_sql=false $QUERY

bq load --source_format=CSV --skip_leading_rows=1 --replace --autodetect `
    "$($PROJECT_ID):$($DATASET_NAME).sales_history_weekly" `
    "$BUCKET_NAME/sales_history_weekly.csv"

# 7. Foot Traffic
Write-Host "[7/7] Creating foot_traffic table..."
$QUERY = "CREATE OR REPLACE TABLE ``$($TRAFFIC_TABLE)`` (
    zip_code STRING,
    time_of_day STRING,
    foot_traffic_score FLOAT64
);"
bq query --use_legacy_sql=false $QUERY

bq load --source_format=CSV --skip_leading_rows=1 --replace --autodetect `
    "$($PROJECT_ID):$($DATASET_NAME).foot_traffic" `
    "$BUCKET_NAME/foot_traffic.csv"

Write-Host ""
Write-Host "----------------------------------------------"
Write-Host "Setup Complete!"
Write-Host "----------------------------------------------"