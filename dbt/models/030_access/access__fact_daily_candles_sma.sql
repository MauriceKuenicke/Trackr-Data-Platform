{{
    config(
        materialized='table',
        engine='MergeTree()',
        order_by='(ticker, date_id)',
        tags=['access','indicators','sma']
    )
}}

-- Model: access__fact_daily_candles_sma
-- Purpose: Computes simple moving averages (SMA) over close prices per ticker at standard windows using ClickHouse window functions.
-- Notes: Values are NULL until at least N observations exist for the given window length.

-- Simple moving averages over closing price per ticker, ordered by trading day (date_id)
-- Values are NULL until at least N observations exist for the given ticker
WITH base AS (
    SELECT ticker, date_id, close
    FROM {{ ref('access__fact_daily_candles') }}
),
calc AS (
    SELECT
        ticker,
        date_id,
        close,
        row_number() OVER (PARTITION BY ticker ORDER BY date_id) AS rn,
        avg(close) OVER (PARTITION BY ticker ORDER BY date_id ROWS BETWEEN 9 PRECEDING  AND CURRENT ROW)  AS sma_10d_raw,
        avg(close) OVER (PARTITION BY ticker ORDER BY date_id ROWS BETWEEN 25 PRECEDING AND CURRENT ROW)  AS sma_26d_raw,
        avg(close) OVER (PARTITION BY ticker ORDER BY date_id ROWS BETWEEN 49 PRECEDING AND CURRENT ROW)  AS sma_50d_raw,
        avg(close) OVER (PARTITION BY ticker ORDER BY date_id ROWS BETWEEN 99 PRECEDING AND CURRENT ROW)  AS sma_100d_raw,
        avg(close) OVER (PARTITION BY ticker ORDER BY date_id ROWS BETWEEN 149 PRECEDING AND CURRENT ROW) AS sma_150d_raw,
        avg(close) OVER (PARTITION BY ticker ORDER BY date_id ROWS BETWEEN 249 PRECEDING AND CURRENT ROW) AS sma_250d_raw
    FROM base
)
SELECT
    ticker,
    date_id,
    close,
    if(rn >= 10, sma_10d_raw, NULL) AS sma_10d,
    if(rn >= 26, sma_26d_raw, NULL) AS sma_26d,
    if(rn >= 50, sma_50d_raw, NULL) AS sma_50d,
    if(rn >= 100, sma_100d_raw, NULL) AS sma_100d,
    if(rn >= 150, sma_150d_raw, NULL) AS sma_150d,
    if(rn >= 250, sma_250d_raw, NULL) AS sma_250d
FROM calc
ORDER BY ticker, date_id
