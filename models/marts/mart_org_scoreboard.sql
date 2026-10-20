-- Developer scoreboard: top 1000 by weighted activity
SELECT
    d.ACTOR_LOGIN                                          AS DEVELOPER,
    COUNT(DISTINCT r.REPO_NAME)                            AS REPOS_CONTRIBUTED_TO,
    SUM(d.COMMITS)                                         AS TOTAL_COMMITS,
    SUM(d.PULL_REQUESTS)                                   AS TOTAL_PULL_REQUESTS,
    SUM(d.ISSUE_EVENTS)                                    AS TOTAL_ISSUE_EVENTS,
    SUM(d.COMMENTS_MADE)                                   AS TOTAL_COMMENTS,
    SUM(d.PR_REVIEWS)                                      AS TOTAL_REVIEWS,
    SUM(d.TOTAL_EVENTS)                                    AS TOTAL_EVENTS,
    -- Developer score: weighted activity
    SUM(d.PULL_REQUESTS) * 3
      + SUM(d.PR_REVIEWS) * 2
      + SUM(d.COMMITS)
      + SUM(d.ISSUE_EVENTS)                               AS DEVELOPER_SCORE,
    RANK() OVER (
        ORDER BY SUM(d.PULL_REQUESTS) * 3
      + SUM(d.PR_REVIEWS) * 2
      + SUM(d.COMMITS)
      + SUM(d.ISSUE_EVENTS) DESC
    ) AS DEVELOPER_RANK
FROM {{ ref('int_developer_activity') }} d
LEFT JOIN {{ ref('int_repo_activity_hourly') }} r
    ON d.ACTOR_LOGIN = r.OWNER_NAME
GROUP BY 1
QUALIFY RANK() OVER (
    ORDER BY SUM(d.PULL_REQUESTS) * 3
      + SUM(d.PR_REVIEWS) * 2
      + SUM(d.COMMITS)
      + SUM(d.ISSUE_EVENTS) DESC
) <= 1000
