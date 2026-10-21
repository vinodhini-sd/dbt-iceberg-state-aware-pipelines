-- One row per enriched repo: the descriptive dimension for activity facts
SELECT
    REPO_ID,
    REPO_NAME,
    SPLIT_PART(REPO_NAME, '/', 1)            AS OWNER_NAME,
    DESCRIPTION,
    LANGUAGE,
    TOPICS,
    COALESCE(IS_AI_REPO, FALSE)              AS IS_AI_REPO,
    LICENSE,
    OWNER_TYPE,
    IS_FORK,
    STARGAZERS_COUNT,
    FORKS_COUNT,
    REPO_CREATED_AT,
    -- New: how old the repo was on the day of activity (2026-04-01)
    DATEDIFF('day', REPO_CREATED_AT, '2026-04-01'::DATE) AS REPO_AGE_DAYS
FROM {{ ref('stg_repo_metadata') }}
