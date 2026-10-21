-- Section 4: a job fails, fix it, rerun only the broken part (result:error+ / 1+result:fail+)
USE ROLE DBT_ICEBERG_DEPLOYER_RL;
USE WAREHOUSE VINO_XS;

-- ===== A. Model error: result:error+ =====

-- 1. A bad change ships: int_developer_activity references PUSH_SIZE, which stg does not have
ALTER DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  DEPLOY FROM '@VINO_GITHUB_INSIGHTS.GIT.WEBINAR_DBT_GITHUB_INSIGHTS/branches/demo-step4-broken';

-- 2. The hourly job fails: 1 model errors, mart_org_scoreboard is skipped, everything else succeeds
EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  ARGS = 'build';

-- 3. Fix ships (back to the good code)
ALTER DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  DEPLOY FROM '@VINO_GITHUB_INSIGHTS.GIT.WEBINAR_DBT_GITHUB_INSIGHTS/branches/demo-step2-new-column';

-- 4. Rerun only what failed and what it blocked: 7 nodes
EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  ARGS = 'build --select result:error+ --state ./imports/state'
  IMPORTS = (SYSTEM$DBT_GET_LAST_FAILED_RUN_TARGET('VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS', 'run,build') AS 'state');

-- ===== B. Test failure: 1+result:fail+ (optional, if time allows) =====

-- 5. A too-strict accepted_values test ships
ALTER DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  DEPLOY FROM '@VINO_GITHUB_INSIGHTS.GIT.WEBINAR_DBT_GITHUB_INSIGHTS/branches/demo-step4-test-fail';

-- 6. Build fails at the test on stg_github_events; everything downstream is skipped
EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  ARGS = 'build';

-- 7. Fix the test (full list of event types)
ALTER DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  DEPLOY FROM '@VINO_GITHUB_INSIGHTS.GIT.WEBINAR_DBT_GITHUB_INSIGHTS/branches/demo-step2-new-column';

-- 8. Rerun the failed test, its parent model, and everything that was skipped
EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  ARGS = 'build --select 1+result:fail+ --state ./imports/state'
  IMPORTS = (SYSTEM$DBT_GET_LAST_FAILED_RUN_TARGET('VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS', 'run,build') AS 'state');
