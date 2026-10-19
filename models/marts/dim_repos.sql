{{
  config(
    materialized='dynamic_table',
    target_lag='5 minutes',
    snowflake_warehouse='VINO_XS'
  )
}}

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
    REPO_CREATED_AT
FROM {{ ref('stg_repo_metadata') }}
