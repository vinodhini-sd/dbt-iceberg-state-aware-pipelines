{{
  config(
    materialized='dynamic_table',
    target_lag='5 minutes',
    snowflake_warehouse='VINO_XS',
    refresh_mode='INCREMENTAL'
  )
}}

-- Trending repos ranked by composite score
-- The QUALIFY + RANK pattern here is intentional — it triggers DT insights
-- about non-top-level QUALIFY/RANK patterns
SELECT
    r.REPO_ID,
    r.REPO_NAME,
    r.OWNER_NAME,
    r.SHORT_REPO_NAME,
    SUM(r.STARS)                AS TOTAL_STARS,
    SUM(r.FORKS)                AS TOTAL_FORKS,
    SUM(r.PULL_REQUESTS)        AS TOTAL_PRS,
    SUM(r.ISSUES_OPENED)        AS TOTAL_ISSUES,
    SUM(r.PUSHES)               AS TOTAL_PUSHES,
    SUM(r.UNIQUE_CONTRIBUTORS)  AS TOTAL_CONTRIBUTORS,
    SUM(r.TOTAL_EVENTS)         AS TOTAL_EVENTS,
    -- Composite trending score
    SUM(r.STARS) * 3 + SUM(r.FORKS) * 2 + SUM(r.PULL_REQUESTS) + SUM(r.ISSUES_OPENED) AS TRENDING_SCORE,
    RANK() OVER (ORDER BY SUM(r.STARS) * 3 + SUM(r.FORKS) * 2 + SUM(r.PULL_REQUESTS) + SUM(r.ISSUES_OPENED) DESC) AS TRENDING_RANK
FROM {{ ref('int_repo_activity_hourly') }} r
GROUP BY 1, 2, 3, 4
QUALIFY RANK() OVER (ORDER BY SUM(r.STARS) * 3 + SUM(r.FORKS) * 2 + SUM(r.PULL_REQUESTS) + SUM(r.ISSUES_OPENED) DESC) <= 500
