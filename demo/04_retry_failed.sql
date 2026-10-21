-- Section 4: a job fails, fix it, rerun only the broken part (result:error+ / result:fail)
USE ROLE DBT_ICEBERG_DEPLOYER_RL;
USE WAREHOUSE VINO_XS;

-- ===== A. Code bug, model errors: result:error+ =====

-- 1. A bad change ships: int_developer_activity references PUSH_SIZE, which stg does not have
ALTER DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  DEPLOY FROM '@VINO_GITHUB_INSIGHTS.GIT.WEBINAR_DBT_GITHUB_INSIGHTS/branches/demo-step4-broken';

-- 2. The hourly job fails: int_developer_activity errors, mart_org_scoreboard is skipped,
--    everything else succeeds. This statement returns an error on purpose.
EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  ARGS = 'build';

-- 3. Fix ships (back to the good code)
ALTER DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  DEPLOY FROM '@VINO_GITHUB_INSIGHTS.GIT.WEBINAR_DBT_GITHUB_INSIGHTS/branches/demo-step2-new-column';

-- 4. Rerun only what failed and what it blocked: 7 of 45 nodes
EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  ARGS = 'build --select result:error+ --state ./imports/state'
  IMPORTS = (SYSTEM$DBT_GET_LAST_FAILED_RUN_TARGET('VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS', 'run,build') AS 'state');

-- ===== B. Bad data, test fails: result:fail =====

-- 5. A corrupt file lands: 50 events with a NULL EVENT_TYPE
INSERT INTO VINO_GITHUB_INSIGHTS.WEBINAR_LANDING.GITHUB_EVENTS
SELECT 'bad-' || EVENT_ID, NULL, ACTOR_ID, ACTOR_LOGIN, REPO_ID, REPO_NAME, ORG_ID, ORG_LOGIN,
       CREATED_AT, SYSDATE(), '2026-04-01-23-corrupt.json.gz'
FROM VINO_GITHUB_INSIGHTS.WEBINAR_LANDING.GITHUB_EVENTS
WHERE CREATED_AT >= '2026-04-01 23:00:00' AND REPO_ID IS NOT NULL
LIMIT 50;

-- 6. Build fails at the source not_null test; 32 nodes downstream are skipped.
--    The repo metadata branch still builds. This statement returns an error on purpose.
EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  ARGS = 'build';

-- 7. Fix the data: quarantine the corrupt file
DELETE FROM VINO_GITHUB_INSIGHTS.WEBINAR_LANDING.GITHUB_EVENTS
WHERE SOURCE_FILE = '2026-04-01-23-corrupt.json.gz';

-- 8. Rerun the failed tests and everything they blocked: 36 of 45 nodes.
--    Tests have no children, so result:fail+ alone selects only the tests.
--    Adding result:skipped+ picks up the models the failure skipped.
EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  ARGS = 'build --select 1+result:fail+ result:skipped+ --state ./imports/state'
  IMPORTS = (SYSTEM$DBT_GET_LAST_FAILED_RUN_TARGET('VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS', 'run,build') AS 'state');
