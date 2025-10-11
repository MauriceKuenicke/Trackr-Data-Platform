{{
    config(
        materialized='table',
        tags=['access','dimensions','date']
    )
}}

-- Model: dim_date
-- Purpose: Calendar date dimension with common attributes for filtering and joining across facts.
-- Notes: Static range 2000-01-01 to 3000-12-31 to cover historical and future dates for testing.

-- Date dimension spanning 2000-01-01 through 3000-12-31
-- Includes common calendar attributes for joins and filtering
WITH base AS (
    SELECT gs::date AS calendar_date
    FROM generate_series(date '2000-01-01', date '3000-12-31', interval '1 day') AS gs
),
attrs AS (
    SELECT
        calendar_date                                    AS date,
        CAST(to_char(calendar_date, 'YYYYMMDD') AS int)  AS date_id,
        EXTRACT(isodow FROM calendar_date)::int          AS weekday,
        CASE WHEN EXTRACT(isodow FROM calendar_date) IN (6, 7)
             THEN true ELSE false END                    AS is_weekend,
        EXTRACT(day FROM calendar_date)::int             AS day,
        EXTRACT(month FROM calendar_date)::int           AS month,
        EXTRACT(year FROM calendar_date)::int            AS year,
        EXTRACT(quarter FROM calendar_date)::int         AS quarter,
        to_char(calendar_date, 'FMDay')                  AS weekday_name,
        to_char(calendar_date, 'FMMonth')                AS month_name,
        EXTRACT(doy FROM calendar_date)::int             AS day_of_year,
        CAST(to_char(calendar_date, 'IW') AS int)        AS iso_week_of_year,
        CAST(to_char(calendar_date, 'IYYY') AS int)      AS iso_year,
        (date_trunc('week', calendar_date))::date        AS week_start_date,  -- Monday
        ((date_trunc('week', calendar_date))::date + interval '6 days')::date AS week_end_date,    -- Sunday
        (date_trunc('month', calendar_date))::date       AS month_start_date,
        ((date_trunc('month', calendar_date) + interval '1 month - 1 day')::date) AS month_end_date,
        (date_trunc('quarter', calendar_date))::date     AS quarter_start_date,
        ((date_trunc('quarter', calendar_date) + interval '3 month - 1 day')::date) AS quarter_end_date,
        (date_trunc('year', calendar_date))::date        AS year_start_date,
        ((date_trunc('year', calendar_date) + interval '1 year - 1 day')::date) AS year_end_date,
        (calendar_date = (date_trunc('month', calendar_date))::date)   AS is_month_start,
        (calendar_date = ((date_trunc('month', calendar_date) + interval '1 month - 1 day')::date))   AS is_month_end,
        (calendar_date = (date_trunc('quarter', calendar_date))::date) AS is_quarter_start,
        (calendar_date = ((date_trunc('quarter', calendar_date) + interval '3 month - 1 day')::date)) AS is_quarter_end,
        (calendar_date = (date_trunc('year', calendar_date))::date)    AS is_year_start,
        (calendar_date = ((date_trunc('year', calendar_date) + interval '1 year - 1 day')::date))    AS is_year_end
    FROM base
)
SELECT *
FROM attrs
ORDER BY date