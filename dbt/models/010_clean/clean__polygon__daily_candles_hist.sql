{{
    config(
        materialized='view',
        tags=['clean','history','candles']
    )
}}

-- Model: clean__polygon__daily_candles_hist
-- Purpose: Tracks revision history per ticker+date_id. Each date_id remains valid unless a new version is loaded for that same date.
-- Notes: valid_to is 0 for the current/latest version of each ticker+date_id combination.
--        This allows tracking corrections/revisions to historical data while keeping each date valid independently.

-- Step 1: Add VALID_TO column tracking revisions per ticker+date_id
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
        dwh_load_ts AS valid_from,
        LEAD(dwh_load_ts) OVER (PARTITION BY ticker, date_id ORDER BY dwh_load_ts) AS valid_to
    FROM {{ ref('clean__polygon__daily_candles') }}
)

-- Step 2: Final output
SELECT *
FROM candle_history
