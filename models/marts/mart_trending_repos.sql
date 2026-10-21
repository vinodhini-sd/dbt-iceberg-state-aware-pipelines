-- Trending repos ranked by composite score
WITH contributors AS (
    -- Distinct actors per repo across the whole window (hourly counts can't be summed)
    SELECT REPO_ID, COUNT(DISTINCT ACTOR_ID) AS TOTAL_CONTRIBUTORS
    FROM {{ ref('stg_github_events') }}
    GROUP BY REPO_ID
)
SELECT
    r.REPO_ID,
    MAX_BY(r.REPO_NAME, r.EVENT_HOUR)       AS REPO_NAME,
    MAX_BY(r.OWNER_NAME, r.EVENT_HOUR)      AS OWNER_NAME,
    MAX_BY(r.SHORT_REPO_NAME, r.EVENT_HOUR) AS SHORT_REPO_NAME,
    SUM(r.STARS)                AS TOTAL_STARS,
    SUM(r.FORKS)                AS TOTAL_FORKS,
    SUM(r.PULL_REQUESTS)        AS TOTAL_PRS,
    SUM(r.ISSUE_EVENTS)         AS TOTAL_ISSUE_EVENTS,
    SUM(r.PUSHES)               AS TOTAL_PUSHES,
    ANY_VALUE(c.TOTAL_CONTRIBUTORS) AS TOTAL_CONTRIBUTORS,
    SUM(r.TOTAL_EVENTS)         AS TOTAL_EVENTS,
    -- Composite trending score
    SUM(r.STARS) * 3 + SUM(r.FORKS) * 2 + SUM(r.PULL_REQUESTS) + SUM(r.ISSUE_EVENTS) AS TRENDING_SCORE,
    -- New: share of activity that is stars, to separate hype from real development
    DIV0(SUM(r.STARS), SUM(r.TOTAL_EVENTS))  AS STAR_SHARE,
    RANK() OVER (ORDER BY SUM(r.STARS) * 3 + SUM(r.FORKS) * 2 + SUM(r.PULL_REQUESTS) + SUM(r.ISSUE_EVENTS) DESC) AS TRENDING_RANK
FROM {{ ref('int_repo_activity_hourly') }} r
JOIN contributors c ON r.REPO_ID = c.REPO_ID
GROUP BY r.REPO_ID
QUALIFY RANK() OVER (ORDER BY SUM(r.STARS) * 3 + SUM(r.FORKS) * 2 + SUM(r.PULL_REQUESTS) + SUM(r.ISSUE_EVENTS) DESC) <= 500
