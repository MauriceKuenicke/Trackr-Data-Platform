{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        on_schema_change='fail',
        engine='ReplacingMergeTree()',
        order_by='(ticker, date_id, dwh_record_hash)',
        tags=['clean','polygon','candles']
    )
}}

-- Model: clean__polygon__daily_candles
-- Purpose: Clean incremental staging of raw daily OHLCV candles with typed columns and deduplication via dwh_record_hash.
-- Notes: No business logic beyond type casting and deduplication based on dwh_record_hash.

-- Step 1: Load source data
WITH src AS (
    SELECT
        UPPER("TICKER")::TEXT                          AS ticker,
        "DATE_ID"::INTEGER                             AS date_id,
        "OPEN"::DOUBLE PRECISION                       AS open,
        "HIGH"::DOUBLE PRECISION                       AS high,
        "LOW"::DOUBLE PRECISION                        AS low,
        "CLOSE"::DOUBLE PRECISION                      AS close,
        "VOLUME"::BIGINT                               AS volume,
        "VOLUME-WEIGHTED AVG PRICE"::DOUBLE PRECISION  AS vwap,
        "TRANSACTIONS"::BIGINT                         AS transactions,
        "DWH_RECORD_HASH"::TEXT                        AS dwh_record_hash,
        "DWH_LOAD_TS"::TIMESTAMP                       AS dwh_load_ts
    FROM {{ source('trackr', 'src__polygon__daily_candles') }}
),

-- Step 2: Identify rows to be upserted
rows_to_upsert AS (
    SELECT *
    FROM src s
    {% if is_incremental() %}
    WHERE dwh_record_hash NOT IN (
        SELECT dwh_record_hash
        FROM {{ this }} t
    )
    {% endif %}
)

-- Step 3: Final output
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
    dwh_load_ts
FROM rows_to_upsert