-- Section 3: fresh data just landed, process only what depends on it (source_status:fresher+)
-- Run each statement in order. Step 1 must run before the data lands.
USE ROLE DBT_ICEBERG_DEPLOYER_RL;
USE WAREHOUSE VINO_XS;

-- 1. Freshness snapshot BEFORE the load: landing.github_events is stale (WARN)
EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  ARGS = 'source freshness';
-- Remember that run: it is the "previous" state to compare against
SET prev_freshness_qid = LAST_QUERY_ID();

-- 2. New data lands: hours 22:00 and 23:00 (~308K events). INGESTED_AT is UTC.
INSERT INTO VINO_GITHUB_INSIGHTS.WEBINAR_LANDING.GITHUB_EVENTS
SELECT EVENT_ID, EVENT_TYPE, ACTOR_ID, ACTOR_LOGIN, REPO_ID, REPO_NAME, ORG_ID, ORG_LOGIN,
       CREATED_AT, SYSDATE() AS INGESTED_AT, SOURCE_FILE
FROM VINO_GITHUB_INSIGHTS.RAW.GITHUB_EVENTS
WHERE CREATED_AT >= '2026-04-01 22:00:00';

-- 3. Freshness AFTER the load: now PASS
EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS
  ARGS = 'source freshness';

-- 4. Build only what sits downstream of the fresher source.
--    repo_metadata did not change, so stg_repo_metadata and dim_repos are skipped.
--    IMPORTS needs a literal, so build the statement around the saved query ID.
EXECUTE IMMEDIATE $$
DECLARE
  stmt STRING;
  res RESULTSET;
BEGIN
  stmt := 'EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS ' ||
          'ARGS = ''build --select source_status:fresher+ --state ./imports/state/target'' ' ||
          'IMPORTS = (SYSTEM$LOCATE_DBT_ARTIFACTS(''' || $prev_freshness_qid || ''') AS ''state'')';
  res := (EXECUTE IMMEDIATE :stmt);
  RETURN TABLE(res);
END;
$$;

-- 5. The incremental Iceberg fact merged only the new hours (about 130K rows, not 1.8M)
SELECT EVENT_HOUR, COUNT(*) AS repo_hours, SUM(TOTAL_EVENTS) AS events
FROM VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.FCT_REPO_ACTIVITY_HOURLY
WHERE EVENT_HOUR >= '2026-04-01 20:00:00'
GROUP BY EVENT_HOUR
ORDER BY EVENT_HOUR;
