#!/bin/bash

# Exit immediately if a command exits with a non-zero status
set -e

# Locate the .env file relative to the script's directory
ENV_FILE="$(dirname "$0")/../.env"

# Check if the .env file exists
if [ -f "$ENV_FILE" ]; then
  echo "Loading environment variables from $ENV_FILE..."
  set -a                    # Automatically export all variables
  source "$ENV_FILE"        # Source the .env file
  set +a                    # Disable automatic export
else
  echo "Error: .env file not found at $ENV_FILE! Exiting."
  exit 1
fi

# Update overview page
printf "{%% docs __overview__ %%}\n" > dbt/docs/overview.md
cat README.md >> dbt/docs/overview.md
printf "\n{%% enddocs %%}\n" >> dbt/docs/overview.md

# Navigate to the dbt directory
echo "Navigating to the 'dbt' directory..."
cd "$(dirname "$0")/../dbt"

# Generate dbt documentation
echo "Generating dbt documentation..."
dbt docs generate --profiles-dir profiles --profile local_profile --target local --static

cp target/static_index.html ../docs/index.html
