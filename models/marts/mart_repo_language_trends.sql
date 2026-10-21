{{
  config(
    materialized='dynamic_table',
    target_lag='5 minutes',
    snowflake_warehouse='VINO_XS'
  )
}}

-- Hourly activity by primary language, for enriched repos only
SELECT
    d.LANGUAGE,
    a.EVENT_HOUR,
    COUNT(DISTINCT a.REPO_ID)       AS ACTIVE_REPOS,
    SUM(a.STARS)                    AS STARS,
    SUM(a.FORKS)                    AS FORKS,
    SUM(a.PULL_REQUESTS)            AS PULL_REQUESTS,
    SUM(a.PUSHES)                   AS PUSHES,
    SUM(a.TOTAL_EVENTS)             AS TOTAL_EVENTS
FROM {{ ref('int_repo_activity_hourly') }} a
JOIN {{ ref('dim_repos') }} d
    ON a.REPO_ID = d.REPO_ID
GROUP BY 1, 2
