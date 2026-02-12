{{
    config(
        materialized='table',
        engine='MergeTree()',
        order_by='(date_id)',
        tags=['access','dimensions','date']
    )
}}

-- Model: access__dim_date
-- Purpose: Calendar date dimension with common attributes for filtering and joining across facts.
-- Notes: Static range 2000-01-01 to 2099-12-31 to cover historical and future dates.

WITH base AS (
    SELECT
        toDate('2000-01-01') + toIntervalDay(number) AS calendar_date
    FROM numbers(dateDiff('day', toDate('2000-01-01'), toDate('2099-12-31')) + 1)
),

attrs AS (
    SELECT
        calendar_date                                                       AS date,
        toInt32(toYYYYMMDD(calendar_date))                                  AS date_id,
        toDayOfWeek(calendar_date)                                          AS weekday,           -- 1=Monday .. 7=Sunday (ISO)
        toDayOfWeek(calendar_date) IN (6, 7)                                AS is_weekend,
        toDayOfMonth(calendar_date)                                         AS day,
        toMonth(calendar_date)                                              AS month,
        toYear(calendar_date)                                               AS year,
        toQuarter(calendar_date)                                            AS quarter,
        dateName('weekday', calendar_date)                                  AS weekday_name,
        dateName('month', calendar_date)                                    AS month_name,
        toDayOfYear(calendar_date)                                          AS day_of_year,
        toISOWeek(calendar_date)                                            AS iso_week_of_year,
        toISOYear(calendar_date)                                            AS iso_year,

        -- Week boundaries (Monday–Sunday)
        toMonday(calendar_date)                                             AS week_start_date,
        toMonday(calendar_date) + toIntervalDay(6)                          AS week_end_date,

        -- Month boundaries
        toStartOfMonth(calendar_date)                                       AS month_start_date,
        subtractDays(addMonths(toStartOfMonth(calendar_date), 1), 1)        AS month_end_date,

        -- Quarter boundaries
        toStartOfQuarter(calendar_date)                                     AS quarter_start_date,
        subtractDays(addMonths(toStartOfQuarter(calendar_date), 3), 1)      AS quarter_end_date,

        -- Year boundaries
        toStartOfYear(calendar_date)                                        AS year_start_date,
        subtractDays(addYears(toStartOfYear(calendar_date), 1), 1)          AS year_end_date,

        -- Boundary flags
        calendar_date = toStartOfMonth(calendar_date)                                    AS is_month_start,
        calendar_date = subtractDays(addMonths(toStartOfMonth(calendar_date), 1), 1)     AS is_month_end,
        calendar_date = toStartOfQuarter(calendar_date)                                  AS is_quarter_start,
        calendar_date = subtractDays(addMonths(toStartOfQuarter(calendar_date), 3), 1)   AS is_quarter_end,
        calendar_date = toStartOfYear(calendar_date)                                     AS is_year_start,
        calendar_date = subtractDays(addYears(toStartOfYear(calendar_date), 1), 1)       AS is_year_end

    FROM base
)

SELECT *
FROM attrs
ORDER BY date