{{
  config(
    materialized='dynamic_table',
    target_lag='DOWNSTREAM',
    snowflake_warehouse='VINO_XS'
  )
}}

-- Grain: one row per ACTOR_ID per day. Logins can change mid-day, so take the latest.
SELECT
    ACTOR_ID,
    MAX_BY(ACTOR_LOGIN, CREATED_AT)                               AS ACTOR_LOGIN,
    EVENT_DATE,
    COUNT_IF(EVENT_TYPE = 'PushEvent')                            AS COMMITS,
    SUM(CASE WHEN EVENT_TYPE = 'PushEvent' THEN COALESCE(PUSH_SIZE, 0) ELSE 0 END) AS TOTAL_PUSH_SIZE,
    COUNT_IF(EVENT_TYPE = 'PullRequestEvent' AND PAYLOAD_ACTION = 'opened')   AS PRS_OPENED,
    COUNT_IF(EVENT_TYPE = 'PullRequestEvent' AND PR_MERGED)       AS PRS_MERGED,
    COUNT_IF(EVENT_TYPE = 'IssuesEvent' AND PAYLOAD_ACTION = 'opened')        AS ISSUES_OPENED,
    COUNT_IF(EVENT_TYPE = 'IssueCommentEvent')                    AS COMMENTS_MADE,
    COUNT_IF(EVENT_TYPE = 'PullRequestReviewEvent')               AS PR_REVIEWS,
    COUNT(DISTINCT REPO_ID)                                       AS REPOS_TOUCHED,
    COUNT(*)                                                      AS TOTAL_EVENTS
FROM {{ ref('stg_github_events') }}
GROUP BY ACTOR_ID, EVENT_DATE
