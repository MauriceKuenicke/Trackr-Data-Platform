{{
    config(
        materialized='view',
        tags=['clean','history','candles']
    )
}}

-- Model: polygon__daily_candles_hist
-- Purpose: Adds validity window (valid_from, valid_to) to cleaned daily candles for slowly changing history navigation.
-- Notes: valid_to is NULL for the current/latest record per ticker+date.

-- Step 1: Add VALID_TO column using a window function
WITH candle_history AS (
    SELECT
        ticker,
        date_id,
        open,
        high,
        low,
        close,
        volume,
        vwap,
        transactions,
        dwh_record_hash,
        dwh_load_ts,
        date_id AS valid_from,
        LEAD(date_id) OVER (PARTITION BY ticker, date_id ORDER BY date_id, dwh_load_ts) AS valid_to
    FROM {{ ref('polygon__daily_candles') }}
)

-- Step 2: Final output
SELECT *
FROM candle_history
