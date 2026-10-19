{{
  config(
    materialized='dynamic_table',
    target_lag='5 minutes',
    snowflake_warehouse='VINO_XS'
  )
}}

-- Org-level scoreboard with top-level aggregates over a join
-- The top-level aggregation pattern triggers DT insights about
-- non-top-level aggregates that can be decomposed for better incrementality
SELECT
    d.ACTOR_LOGIN                                          AS DEVELOPER,
    COUNT(DISTINCT r.REPO_NAME)                            AS REPOS_CONTRIBUTED_TO,
    SUM(d.COMMITS)                                         AS TOTAL_COMMITS,
    SUM(d.PRS_OPENED)                                      AS TOTAL_PRS_OPENED,
    SUM(d.PRS_MERGED)                                      AS TOTAL_PRS_MERGED,
    SUM(d.ISSUES_OPENED)                                   AS TOTAL_ISSUES,
    SUM(d.COMMENTS_MADE)                                   AS TOTAL_COMMENTS,
    SUM(d.PR_REVIEWS)                                      AS TOTAL_REVIEWS,
    SUM(d.TOTAL_EVENTS)                                    AS TOTAL_EVENTS,
    -- Developer score: weighted activity
    SUM(d.PRS_MERGED) * 5
      + SUM(d.PRS_OPENED) * 3
      + SUM(d.PR_REVIEWS) * 2
      + SUM(d.COMMITS)
      + SUM(d.ISSUES_OPENED)                               AS DEVELOPER_SCORE,
    RANK() OVER (
        ORDER BY SUM(d.PRS_MERGED) * 5
               + SUM(d.PRS_OPENED) * 3
               + SUM(d.PR_REVIEWS) * 2
               + SUM(d.COMMITS)
               + SUM(d.ISSUES_OPENED) DESC
    ) AS DEVELOPER_RANK
FROM {{ ref('int_developer_activity') }} d
LEFT JOIN {{ ref('int_repo_activity_hourly') }} r
    ON d.ACTOR_LOGIN = r.OWNER_NAME
GROUP BY 1
QUALIFY RANK() OVER (
    ORDER BY SUM(d.PRS_MERGED) * 5
           + SUM(d.PRS_OPENED) * 3
           + SUM(d.PR_REVIEWS) * 2
           + SUM(d.COMMITS)
           + SUM(d.ISSUES_OPENED) DESC
) <= 1000
