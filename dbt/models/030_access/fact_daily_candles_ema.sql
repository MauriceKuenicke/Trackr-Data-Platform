{{
    config(
        materialized='view',
        tags=['access','indicators','ema']
    )
}}

-- Model: fact_daily_candles_ema
-- Purpose: Computes exponential moving averages (EMA) over close prices per ticker at standard windows using a recursive CTE in Postgres.
-- Notes: Values are NULL until at least N observations exist for the given window length.

-- Exponential moving averages over closing price per ticker, ordered by trading day (date_id)
-- Values are NULL until at least N observations exist for the given ticker
WITH RECURSIVE
base AS (
    SELECT
        ticker,
        date_id,
        close::numeric AS close,
        row_number() OVER (PARTITION BY ticker ORDER BY date_id) AS rn
    FROM {{ ref('fact_daily_candles') }}
),
ema_calc AS (
    -- Seed EMA with the first available close per ticker
    SELECT
        b.ticker,
        b.date_id,
        b.rn,
        b.close,
        b.close AS ema_10d_raw,
        b.close AS ema_26d_raw,
        b.close AS ema_50d_raw,
        b.close AS ema_100d_raw,
        b.close AS ema_150d_raw,
        b.close AS ema_250d_raw
    FROM base b
    WHERE b.rn = 1

    UNION ALL

    -- Recursive step: EMA_t = alpha * Price_t + (1 - alpha) * EMA_{t-1}
    SELECT
        b.ticker,
        b.date_id,
        b.rn,
        b.close,
        (2.0/11.0)  * b.close + (1.0 - 2.0/11.0)  * e.ema_10d_raw  AS ema_10d_raw,
        (2.0/27.0)  * b.close + (1.0 - 2.0/27.0)  * e.ema_26d_raw  AS ema_26d_raw,
        (2.0/51.0)  * b.close + (1.0 - 2.0/51.0)  * e.ema_50d_raw  AS ema_50d_raw,
        (2.0/101.0) * b.close + (1.0 - 2.0/101.0) * e.ema_100d_raw AS ema_100d_raw,
        (2.0/151.0) * b.close + (1.0 - 2.0/151.0) * e.ema_150d_raw AS ema_150d_raw,
        (2.0/251.0) * b.close + (1.0 - 2.0/251.0) * e.ema_250d_raw AS ema_250d_raw
    FROM base b
    JOIN ema_calc e
      ON b.ticker = e.ticker AND b.rn = e.rn + 1
)

SELECT
    ticker,
    date_id,
    close,
    CASE WHEN rn >= 10  THEN ema_10d_raw  ELSE NULL END AS ema_10d,
    CASE WHEN rn >= 26  THEN ema_26d_raw  ELSE NULL END AS ema_26d,
    CASE WHEN rn >= 50  THEN ema_50d_raw  ELSE NULL END AS ema_50d,
    CASE WHEN rn >= 100 THEN ema_100d_raw ELSE NULL END AS ema_100d,
    CASE WHEN rn >= 150 THEN ema_150d_raw ELSE NULL END AS ema_150d,
    CASE WHEN rn >= 250 THEN ema_250d_raw ELSE NULL END AS ema_250d
FROM ema_calc
ORDER BY ticker, date_id
