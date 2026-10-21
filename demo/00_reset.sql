-- Reset the demo to its starting point. Run this before every rehearsal and on demo morning.
-- Leaves: landing data up to 21:59 (2 hours held back), main deployed, marts fully rebuilt.
USE ROLE DBT_ICEBERG_DEPLOYER_RL;
USE WAREHOUSE VINO_XS;

-- 1. Remove the "fresh" hours that step 3 lands
DELETE FROM VINO_GITHUB_INSIGHTS.WEBINAR_LANDING.GITHUB_EVENTS
WHERE CREATED_AT >= '2026-04-01 22:00:00';

-- 2. Deploy main to the prod project (keeps run history, unlike CREATE OR REPLACE)
ALTER GIT REPOSITORY VINO_GITHUB_INSIGHTS.GIT.WEBINAR_DBT_GITHUB_INSIGHTS FETCH;
ALTER DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  DEPLOY FROM '@VINO_GITHUB_INSIGHTS.GIT.WEBINAR_DBT_GITHUB_INSIGHTS/branches/main';

-- 3. Rebuild everything from scratch so the incremental fact only holds hours 00-21
EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  ARGS = 'build --full-refresh';

-- 4. Check: expect max hour 21:00 and 22 hours
SELECT MAX(EVENT_HOUR) AS max_hour, COUNT(DISTINCT EVENT_HOUR) AS hours, COUNT(*) AS rows_
FROM VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.FCT_REPO_ACTIVITY_HOURLY;
