-- Grain: one row per ACTOR_ID per day. Logins can change mid-day, so take the latest.
SELECT
    ACTOR_ID,
    MAX_BY(ACTOR_LOGIN, CREATED_AT)                               AS ACTOR_LOGIN,
    EVENT_DATE,
    COUNT_IF(EVENT_TYPE = 'PushEvent')                            AS COMMITS,
    COUNT_IF(EVENT_TYPE = 'PullRequestEvent')                     AS PULL_REQUESTS,
    COUNT_IF(EVENT_TYPE = 'IssuesEvent')                          AS ISSUE_EVENTS,
    SUM(PUSH_SIZE)                                                AS COMMITS_PUSHED,
    COUNT_IF(EVENT_TYPE = 'IssueCommentEvent')                    AS COMMENTS_MADE,
    COUNT_IF(EVENT_TYPE = 'PullRequestReviewEvent')               AS PR_REVIEWS,
    COUNT(DISTINCT REPO_ID)                                       AS REPOS_TOUCHED,
    COUNT(*)                                                      AS TOTAL_EVENTS
FROM {{ ref('stg_github_events') }}
GROUP BY ACTOR_ID, EVENT_DATE
