{{
    config(
        materialized='view',
        tags=['access','indicators','sma']
    )
}}

-- Model: fact_daily_candles_sma
-- Purpose: Computes simple moving averages (SMA) over close prices per ticker at standard windows.
-- Notes: Values are NULL until at least N observations exist for the given window length.

-- Simple moving averages over closing price per ticker, ordered by trading day (date_id)
-- Values are NULL until at least N observations exist for the given ticker
WITH base AS (
    SELECT ticker, date_id, close
    FROM {{ ref('fact_daily_candles') }}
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
    CASE WHEN rn >= 10  THEN sma_10d_raw  ELSE NULL END AS sma_10d,
    CASE WHEN rn >= 26  THEN sma_26d_raw  ELSE NULL END AS sma_26d,
    CASE WHEN rn >= 50  THEN sma_50d_raw  ELSE NULL END AS sma_50d,
    CASE WHEN rn >= 100 THEN sma_100d_raw ELSE NULL END AS sma_100d,
    CASE WHEN rn >= 150 THEN sma_150d_raw ELSE NULL END AS sma_150d,
    CASE WHEN rn >= 250 THEN sma_250d_raw ELSE NULL END AS sma_250d
FROM calc
ORDER BY ticker, date_id
