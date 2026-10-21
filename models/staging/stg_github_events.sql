{{
  config(
    materialized='dynamic_table',
    target_lag='DOWNSTREAM',
    snowflake_warehouse='VINO_XS'
  )
}}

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
    CREATED_AT,
    DATE_TRUNC('hour', CREATED_AT)            AS EVENT_HOUR,
    TO_DATE(CREATED_AT)                        AS EVENT_DATE,
    PAYLOAD,
    PAYLOAD:action::STRING                     AS PAYLOAD_ACTION,
    PAYLOAD:ref_type::STRING                   AS REF_TYPE,
    PAYLOAD:size::NUMBER                       AS PUSH_SIZE,
    PAYLOAD:pull_request:merged::BOOLEAN       AS PR_MERGED
FROM {{ source('raw', 'github_events') }}
WHERE REPO_ID IS NOT NULL
-- Raw has exact duplicate events from double ingestion; keep one per EVENT_ID
QUALIFY ROW_NUMBER() OVER (PARTITION BY EVENT_ID ORDER BY CREATED_AT) = 1
