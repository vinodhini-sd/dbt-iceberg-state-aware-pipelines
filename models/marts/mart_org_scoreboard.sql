-- Developer scoreboard: top 1000 by weighted activity.
-- Aggregate each source to one row per ACTOR_ID before joining, so nothing fans out.
WITH dev AS (
    SELECT
        ACTOR_ID,
        MAX_BY(ACTOR_LOGIN, EVENT_DATE)  AS DEVELOPER,
        SUM(COMMITS)                     AS TOTAL_COMMITS,
        SUM(PULL_REQUESTS)               AS TOTAL_PULL_REQUESTS,
        SUM(ISSUE_EVENTS)                AS TOTAL_ISSUE_EVENTS,
        SUM(COMMENTS_MADE)               AS TOTAL_COMMENTS,
        SUM(PR_REVIEWS)                  AS TOTAL_REVIEWS,
        SUM(TOTAL_EVENTS)                AS TOTAL_EVENTS
    FROM {{ ref('int_developer_activity') }}
    GROUP BY ACTOR_ID
),
repos AS (
    SELECT ACTOR_ID, COUNT(DISTINCT REPO_ID) AS REPOS_CONTRIBUTED_TO
    FROM {{ ref('stg_github_events') }}
    GROUP BY ACTOR_ID
)
SELECT
    dev.ACTOR_ID,
    dev.DEVELOPER,
    repos.REPOS_CONTRIBUTED_TO,
    dev.TOTAL_COMMITS,
    dev.TOTAL_PULL_REQUESTS,
    dev.TOTAL_ISSUE_EVENTS,
    dev.TOTAL_COMMENTS,
    dev.TOTAL_REVIEWS,
    dev.TOTAL_EVENTS,
    dev.TOTAL_PULL_REQUESTS * 3 + dev.TOTAL_REVIEWS * 2
      + dev.TOTAL_COMMITS + dev.TOTAL_ISSUE_EVENTS        AS DEVELOPER_SCORE,
    RANK() OVER (ORDER BY DEVELOPER_SCORE DESC)            AS DEVELOPER_RANK
FROM dev
JOIN repos ON dev.ACTOR_ID = repos.ACTOR_ID
QUALIFY DEVELOPER_RANK <= 1000
