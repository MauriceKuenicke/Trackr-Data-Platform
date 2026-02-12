{{
    config(
        materialized='table',
        engine='MergeTree()',
        order_by='(ticker, date_id)',
        tags=['access','facts','candles']
    )
}}

-- Model: access__fact_daily_candles
-- Purpose: Latest daily OHLCV per ticker-date from historical stream (valid_to = 0).
-- Notes: Filters out NULL tickers and ensures a single current record per date.

WITH candles_final AS (
    SELECT
        *
    FROM {{ ref('clean__polygon__daily_candles_hist') }}
    WHERE valid_to = 0 AND ticker IS NOT NULL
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
