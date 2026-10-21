{{
  config(
    materialized='dynamic_table',
    target_lag='DOWNSTREAM',
    snowflake_warehouse='VINO_XS'
  )
}}

-- Hourly repo activity rollup
-- This JOIN + aggregate pattern is a good candidate for adaptive refresh
-- Grain: one row per REPO_ID per hour. Repos can be renamed, so take the latest name.
SELECT
    s.REPO_ID,
    MAX_BY(s.REPO_NAME, s.CREATED_AT)                               AS REPO_NAME,
    MAX_BY(s.OWNER_NAME, s.CREATED_AT)                              AS OWNER_NAME,
    MAX_BY(s.SHORT_REPO_NAME, s.CREATED_AT)                         AS SHORT_REPO_NAME,
    s.EVENT_HOUR,
    COUNT(*)                                                        AS TOTAL_EVENTS,
    COUNT_IF(s.EVENT_TYPE = 'WatchEvent')                           AS STARS,
    COUNT_IF(s.EVENT_TYPE = 'ForkEvent')                            AS FORKS,
    COUNT_IF(s.EVENT_TYPE = 'PullRequestEvent')                     AS PULL_REQUESTS,
    COUNT_IF(s.EVENT_TYPE = 'IssuesEvent')                          AS ISSUES_OPENED,
    COUNT_IF(s.EVENT_TYPE = 'PushEvent')                            AS PUSHES,
    COUNT_IF(s.EVENT_TYPE = 'IssueCommentEvent')                    AS COMMENTS,
    COUNT_IF(s.EVENT_TYPE = 'PullRequestEvent' AND s.PR_MERGED)     AS PRS_MERGED,
    COUNT(DISTINCT s.ACTOR_ID)                                      AS UNIQUE_CONTRIBUTORS
FROM {{ ref('stg_github_events') }} s
GROUP BY s.REPO_ID, s.EVENT_HOUR
