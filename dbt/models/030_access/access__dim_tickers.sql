{{
    config(
        materialized='table',
        engine='MergeTree()',
        order_by='(ticker)',
        tags=['access','dimensions','tickers']
    )
}}

-- Model: access__dim_tickers
-- Purpose: Exposes the current attributes of each ticker from the historical stream (valid_to = 0).
-- Notes: Downstream dimension for joining with facts.

WITH tickers_final AS (
    SELECT
        *
    FROM {{ ref('clean__polygon__tickers_hist') }}
    WHERE valid_to = 0 AND ticker IS NOT NULL
)

SELECT
    ticker,
    name,
    type,
    primary_eychange,
    locale,
    cik,
    currency,
    active
FROM tickers_final
