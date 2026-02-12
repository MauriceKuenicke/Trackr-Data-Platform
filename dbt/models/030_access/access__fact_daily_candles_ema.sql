{{
    config(
        materialized='table',
        engine='MergeTree()',
        order_by='(ticker, date_id)',
        tags=['access','indicators','ema']
    )
}}

-- Model: access__fact_daily_candles_ema
-- Purpose: Computes exponential moving averages (EMA) over close prices per ticker at standard windows using ClickHouse window functions.
-- Notes: Values are NULL until at least N observations exist for the given window length.

-- Exponential moving averages over closing price per ticker, ordered by trading day (date_id)
-- Uses exponentialTimeDecayedAvg for proper EMA calculation in ClickHouse
WITH base AS (
    SELECT
        ticker,
        date_id,
        close,
        row_number() OVER (PARTITION BY ticker ORDER BY date_id) AS rn
    FROM {{ ref('access__fact_daily_candles') }}
),
ema_calc AS (
    SELECT
        ticker,
        date_id,
        close,
        rn,
        exponentialMovingAverage(10)(close, toFloat64(rn)) OVER (PARTITION BY ticker ORDER BY date_id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS ema_10d_raw,
        exponentialMovingAverage(26)(close, toFloat64(rn)) OVER (PARTITION BY ticker ORDER BY date_id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS ema_26d_raw,
        exponentialMovingAverage(50)(close, toFloat64(rn)) OVER (PARTITION BY ticker ORDER BY date_id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS ema_50d_raw,
        exponentialMovingAverage(100)(close, toFloat64(rn)) OVER (PARTITION BY ticker ORDER BY date_id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS ema_100d_raw,
        exponentialMovingAverage(150)(close, toFloat64(rn)) OVER (PARTITION BY ticker ORDER BY date_id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS ema_150d_raw,
        exponentialMovingAverage(250)(close, toFloat64(rn)) OVER (PARTITION BY ticker ORDER BY date_id ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) AS ema_250d_raw
    FROM base
)

SELECT
    ticker,
    date_id,
    close,
    if(rn >= 10, ema_10d_raw, NULL) AS ema_10d,
    if(rn >= 26, ema_26d_raw, NULL) AS ema_26d,
    if(rn >= 50, ema_50d_raw, NULL) AS ema_50d,
    if(rn >= 100, ema_100d_raw, NULL) AS ema_100d,
    if(rn >= 150, ema_150d_raw, NULL) AS ema_150d,
    if(rn >= 250, ema_250d_raw, NULL) AS ema_250d
FROM ema_calc
ORDER BY ticker, date_id
