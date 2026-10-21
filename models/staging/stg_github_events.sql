SELECT
    EVENT_ID,
    EVENT_TYPE,
    ACTOR_ID,
    ACTOR_LOGIN,
    REPO_ID,
    REPO_NAME,
    SPLIT_PART(REPO_NAME, '/', 1)             AS OWNER_NAME,
    SPLIT_PART(REPO_NAME, '/', 2)             AS SHORT_REPO_NAME,
    ORG_ID,
    ORG_LOGIN,
    CREATED_AT::TIMESTAMP_NTZ(6)               AS CREATED_AT,
    DATE_TRUNC('hour', CREATED_AT)::TIMESTAMP_NTZ(6) AS EVENT_HOUR,
    TO_DATE(CREATED_AT)                        AS EVENT_DATE
    -- PAYLOAD is empty for every event in this extract, so payload-derived
    -- fields (PR merged, action, push size) are not modeled. Count by EVENT_TYPE instead.
FROM {{ source('landing', 'github_events') }}
WHERE REPO_ID IS NOT NULL
-- Raw has exact duplicate events from double ingestion; keep one per EVENT_ID
QUALIFY ROW_NUMBER() OVER (PARTITION BY EVENT_ID ORDER BY CREATED_AT) = 1
