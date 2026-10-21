-- Section 5: semantic view built by dbt ({{ config(materialized='semantic_view') }})
-- Source: models/semantic/sv_github_activity.sql. It was rebuilt in steps 2 and 3.
USE ROLE DBT_ICEBERG_DEPLOYER_RL;
USE WAREHOUSE VINO_XS;

-- 1. It is a real Snowflake semantic view, owned by the dbt project
SHOW SEMANTIC VIEWS IN SCHEMA VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS;
DESCRIBE SEMANTIC VIEW VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.SV_GITHUB_ACTIVITY;

-- 2. Query metrics by name: no joins, no GROUP BY, same definition everywhere
SELECT * FROM SEMANTIC_VIEW(
    VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.SV_GITHUB_ACTIVITY
    DIMENSIONS repos.language
    METRICS activity.total_stars, activity.trending_score, activity.active_repos
    WHERE repos.language <> 'Unknown'
) ORDER BY total_stars DESC LIMIT 10;

-- 3. A dbt model built on top of the semantic view (models/marts/mart_ai_repo_leaderboard.sql)
SELECT * FROM VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.MART_AI_REPO_LEADERBOARD
ORDER BY TOTAL_STARS DESC LIMIT 10;

-- 4. Natural language on top: Cortex Agent over the semantic view (defined in ci/agent.sql)
SELECT TRY_PARSE_JSON(SNOWFLAKE.CORTEX.DATA_AGENT_RUN(
  'VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS_AGENT',
  '{"messages":[{"role":"user","content":[{"type":"text","text":"Which AI repos gained the most stars?"}]}],"stream":false}'
)):content AS agent_answer;
-- Better on screen: open the agent in Snowflake Intelligence / AI & ML > Agents and ask there.
