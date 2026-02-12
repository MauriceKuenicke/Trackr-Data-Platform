{{
    config(
        materialized='incremental',
        incremental_strategy='delete+insert',
        on_schema_change='fail',
        engine='ReplacingMergeTree()',
        order_by='(ticker, date_id, dwh_record_hash)',
        tags=['clean','polygon','tickers']
    )
}}

-- Model: clean__polygon__tickers
-- Purpose: Clean incremental staging of Polygon ticker reference data with typed columns and deduplication via dwh_record_hash.
-- Notes: Does not transform business meaning; preserves source semantics and known field names.

-- Step 1: Load source data
WITH src AS (
    SELECT
        UPPER("TICKER")::TEXT                          AS ticker,
        "NAME"::TEXT                             AS name,
        "DATE_ID"::INTEGER                       AS date_id,
        "TYPE"::TEXT                      AS type,
        "PRIMARY_EXCHANGE"::TEXT                       AS primary_eychange,
        "LOCALE"::TEXT                        AS locale,
        "CIK"::TEXT                      AS cik,
        "CURRENCY"::TEXT                               AS currency,
        "ACTIVE"::BOOLEAN  AS active,
        "DWH_RECORD_HASH"::TEXT                        AS dwh_record_hash,
        "DWH_LOAD_TS"::TIMESTAMP                       AS dwh_load_ts
    FROM {{ source('trackr', 'src__polygon__tickers') }}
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
    name,
    date_id,
    type,
    primary_eychange,
    locale,
    cik,
    currency,
    active,
    dwh_record_hash,
    dwh_load_ts
FROM rows_to_upsert