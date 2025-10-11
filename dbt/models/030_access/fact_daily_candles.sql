{{
    config(
        materialized='view',
        tags=['access','facts','candles']
    )
}}

-- Model: fact_daily_candles
-- Purpose: Latest daily OHLCV per ticker-date from historical stream (valid_to IS NULL).
-- Notes: Filters out NULL tickers and ensures a single current record per date.

WITH candles_final AS (
    SELECT
        *
    FROM {{ ref('polygon__daily_candles_hist') }}
    WHERE valid_to IS NULL AND ticker IS NOT NULL
)

SELECT
    ticker,
    date_id,
    open,
    high,
    low,
    close,
    volume,
    vwap,
    transactions
FROM candles_final
