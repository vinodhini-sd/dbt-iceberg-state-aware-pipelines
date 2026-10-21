-- Section 1: dbt models materialized as Snowflake-managed Iceberg tables
USE ROLE DBT_ICEBERG_DEPLOYER_RL;
USE WAREHOUSE VINO_XS;

-- The marts were built by 00_reset.sql. Show what dbt created:
-- 6 Iceberg tables, no external volume or storage bucket to manage.
SHOW ICEBERG TABLES IN SCHEMA VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS;

SELECT "name", "external_volume_name", "catalog_name", "base_location"
FROM TABLE(RESULT_SCAN(LAST_QUERY_ID()));

-- Popular open repos, straight from an Iceberg mart
SELECT TRENDING_RANK, REPO_NAME, TOTAL_STARS, TOTAL_FORKS, TOTAL_CONTRIBUTORS, ROUND(STAR_SHARE, 2) AS STAR_SHARE
FROM VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.MART_TRENDING_REPOS
ORDER BY TRENDING_RANK
LIMIT 10;

-- Optional: run the full build live (about 30s)
-- EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS ARGS = 'build';
