{{
    config(
        materialized='view',
        tags=['clean','history','tickers']
    )
}}

-- Model: polygon__tickers_hist
-- Purpose: Adds validity window (valid_from, valid_to) to cleaned ticker reference data for slowly changing history navigation.
-- Notes: valid_to is NULL for the current/latest record per ticker.

-- Step 1: Add VALID_TO column using a window function
WITH ticker_history AS (
    SELECT
        ticker,
        name,
        date_id,
        type,
        primary_eychange,
        locale,
        cik,
        currency,
        active,
        dwh_record_hash,
        dwh_load_ts,
        date_id AS valid_from,
        LEAD(date_id) OVER (PARTITION BY ticker ORDER BY date_id, dwh_load_ts) AS valid_to
    FROM {{ ref('polygon__tickers') }}
)

-- Step 2: Final output
SELECT *
FROM ticker_history
