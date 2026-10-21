-- Slim CI for a pull request, all in Snowflake.
-- Builds only models changed vs. prod (+ downstream) into WEBINAR_DBT_GITHUB_INSIGHTS_CI.
-- Unchanged upstream refs defer to the prod relations in WEBINAR_DBT_GITHUB_INSIGHTS.

-- 1. Pull the latest branches from GitHub
ALTER GIT REPOSITORY VINO_GITHUB_INSIGHTS.GIT.WEBINAR_DBT_GITHUB_INSIGHTS FETCH;

-- 2. Deploy the PR branch as a separate CI project object
--    (replace <branch> with the PR branch name)
CREATE OR REPLACE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS_CI.WEBINAR_DBT_GITHUB_INSIGHTS_CI
  FROM '@VINO_GITHUB_INSIGHTS.GIT.WEBINAR_DBT_GITHUB_INSIGHTS/branches/<branch>'
  DBT_VERSION = '1.12.3'
  EXTERNAL_ACCESS_INTEGRATIONS = (DBT_ICEBERG_DEMO_DEPS_EAI);

-- 3. Build only what changed, deferring everything else to prod
EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS_CI.WEBINAR_DBT_GITHUB_INSIGHTS_CI
  ARGS = 'build --target ci --state ./imports/state --defer --select state:modified+'
  IMPORTS = (
    SYSTEM$DBT_GET_LAST_SUCCESSFUL_RUN_TARGET(
      'VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS'
    ) AS 'state'
  );
