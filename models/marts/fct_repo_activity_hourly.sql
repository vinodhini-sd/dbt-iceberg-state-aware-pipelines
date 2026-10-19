{{
  config(
    materialized='incremental',
    table_format='iceberg',
    unique_key=['REPO_ID', 'EVENT_HOUR'],
    incremental_strategy='merge'
  )
}}

-- Incremental Iceberg fact. Each run reprocesses the last 2 hours to catch late events.
SELECT
    REPO_ID,
    REPO_NAME,
    OWNER_NAME,
    SHORT_REPO_NAME,
    EVENT_HOUR,
    TOTAL_EVENTS,
    STARS,
    FORKS,
    PULL_REQUESTS,
    ISSUES_OPENED,
    PUSHES,
    COMMENTS,
    PRS_MERGED,
    UNIQUE_CONTRIBUTORS
FROM {{ ref('int_repo_activity_hourly') }}
{% if is_incremental() %}
WHERE EVENT_HOUR >= (SELECT DATEADD('hour', -2, MAX(EVENT_HOUR)) FROM {{ this }})
{% endif %}
