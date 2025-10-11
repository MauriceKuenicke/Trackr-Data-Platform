{{
    config(
        materialized='view',
        tags=['access','dimensions','tickers']
    )
}}

-- Model: dim_tickers
-- Purpose: Exposes the current attributes of each ticker from the historical stream (valid_to IS NULL).
-- Notes: Downstream dimension for joining with facts.

WITH tickers_final AS (
    SELECT
        *
    FROM {{ ref('polygon__tickers_hist') }}
    WHERE valid_to IS NULL AND ticker IS NOT NULL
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
