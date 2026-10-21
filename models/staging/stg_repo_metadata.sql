{{
  config(
    materialized='dynamic_table',
    target_lag='DOWNSTREAM',
    snowflake_warehouse='VINO_XS'
  )
}}

SELECT
    REPO_ID,
    REPO_NAME,
    DESCRIPTION,
    COALESCE(LANGUAGE, 'Unknown')            AS LANGUAGE,
    ARRAY_TO_STRING(TOPICS, ',')             AS TOPICS,
    ARRAYS_OVERLAP(
        TOPICS,
        ARRAY_CONSTRUCT('ai', 'llm', 'llms', 'machine-learning', 'deep-learning',
                        'artificial-intelligence', 'generative-ai', 'ai-agents', 'agents', 'rag')
    )                                        AS IS_AI_REPO,
    LICENSE,
    OWNER_TYPE,
    IS_FORK,
    STARGAZERS_COUNT,
    FORKS_COUNT,
    OPEN_ISSUES,
    CREATED_AT::TIMESTAMP_NTZ(6)             AS REPO_CREATED_AT,
    ENRICHED_AT::TIMESTAMP_NTZ(6)            AS ENRICHED_AT
FROM {{ source('raw', 'repo_metadata') }}
