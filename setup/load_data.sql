-- Load the source data for the project. Run once, after the Git repository object exists.
-- RAW.GITHUB_EVENTS:  GH Archive public events for 2026-04-01 UTC (24 hourly files, ~3.76M events)
-- RAW.REPO_METADATA:  GitHub REST API enrichment for 868 repos, shipped as setup/repo_metadata.csv
-- WEBINAR_LANDING.GITHUB_EVENTS: hours 00-21 only. Hours 22-23 land during the fresh-data step.

-- 1. Allow the load procedure to download from GH Archive (ACCOUNTADMIN only)
USE ROLE ACCOUNTADMIN;
CREATE OR REPLACE NETWORK RULE GITHUB_INSIGHTS.RAW.GHARCHIVE_NETWORK_RULE
  MODE = EGRESS
  TYPE = HOST_PORT
  VALUE_LIST = ('data.gharchive.org');

CREATE OR REPLACE EXTERNAL ACCESS INTEGRATION GHARCHIVE_EAI
  ALLOWED_NETWORK_RULES = (GITHUB_INSIGHTS.RAW.GHARCHIVE_NETWORK_RULE)
  ENABLED = TRUE;
GRANT USAGE ON INTEGRATION GHARCHIVE_EAI TO ROLE DBT_ICEBERG_DEPLOYER_RL;

USE ROLE DBT_ICEBERG_DEPLOYER_RL;
USE WAREHOUSE GITHUB_INSIGHTS_WH;

-- 2. Raw tables
CREATE OR REPLACE TABLE GITHUB_INSIGHTS.RAW.GITHUB_EVENTS (
  EVENT_ID STRING, EVENT_TYPE STRING, ACTOR_ID NUMBER, ACTOR_LOGIN STRING,
  REPO_ID NUMBER, REPO_NAME STRING, ORG_ID NUMBER, ORG_LOGIN STRING,
  CREATED_AT TIMESTAMP_NTZ, INGESTED_AT TIMESTAMP_NTZ, SOURCE_FILE STRING
) COMMENT = 'GitHub public events from GH Archive';

CREATE OR REPLACE TABLE GITHUB_INSIGHTS.RAW.REPO_METADATA (
  REPO_ID NUMBER NOT NULL, REPO_NAME STRING, DESCRIPTION STRING, LANGUAGE STRING,
  TOPICS ARRAY, LICENSE STRING, STARGAZERS_COUNT NUMBER, FORKS_COUNT NUMBER,
  OPEN_ISSUES NUMBER, CREATED_AT TIMESTAMP_NTZ, UPDATED_AT TIMESTAMP_NTZ,
  OWNER_TYPE STRING, IS_FORK BOOLEAN, ENRICHED_AT TIMESTAMP_NTZ
) COMMENT = 'Repo metadata from the GitHub REST API, snapshot taken 2026-04-02';

CREATE OR REPLACE STAGE GITHUB_INSIGHTS.RAW.GHARCHIVE_STAGE
  COMMENT = 'GH Archive hourly .json.gz files';

-- 3. Procedure: download each hourly file, stage it, then COPY all files in one pass
CREATE OR REPLACE PROCEDURE GITHUB_INSIGHTS.RAW.LOAD_GHARCHIVE_DAY(DAY STRING)
  RETURNS STRING
  LANGUAGE PYTHON
  RUNTIME_VERSION = '3.11'
  PACKAGES = ('snowflake-snowpark-python', 'requests')
  HANDLER = 'run'
  EXTERNAL_ACCESS_INTEGRATIONS = (GHARCHIVE_EAI)
AS
$$
import os
import requests

def run(session, day):
    for hour in range(24):
        name = f"{day}-{hour}.json.gz"
        path = f"/tmp/{name}"
        with requests.get(f"https://data.gharchive.org/{name}", stream=True, timeout=300) as r:
            r.raise_for_status()
            with open(path, "wb") as f:
                for chunk in r.iter_content(chunk_size=8 * 1024 * 1024):
                    f.write(chunk)
        session.file.put(path, "@GITHUB_INSIGHTS.RAW.GHARCHIVE_STAGE",
                         auto_compress=False, overwrite=True)
        os.remove(path)

    session.sql("""
        COPY INTO GITHUB_INSIGHTS.RAW.GITHUB_EVENTS
        FROM (
          SELECT $1:id::STRING, $1:type::STRING, $1:actor.id::NUMBER, $1:actor.login::STRING,
                 $1:repo.id::NUMBER, $1:repo.name::STRING, $1:org.id::NUMBER, $1:org.login::STRING,
                 $1:created_at::TIMESTAMP_NTZ, CURRENT_TIMESTAMP()::TIMESTAMP_NTZ, METADATA$FILENAME
          FROM @GITHUB_INSIGHTS.RAW.GHARCHIVE_STAGE
        )
        FILE_FORMAT = (TYPE = JSON COMPRESSION = GZIP)
    """).collect()
    n = session.table("GITHUB_INSIGHTS.RAW.GITHUB_EVENTS").count()
    return f"Loaded {n} events for {day}"
$$;

-- 4. Load the events (downloads ~1.3 GB from GH Archive)
CALL GITHUB_INSIGHTS.RAW.LOAD_GHARCHIVE_DAY('2026-04-01');

-- 5. Load the repo metadata snapshot from the Git repository object
CREATE OR REPLACE FILE FORMAT GITHUB_INSIGHTS.RAW.CSV_HEADER
  TYPE = CSV
  PARSE_HEADER = FALSE
  SKIP_HEADER = 1
  FIELD_OPTIONALLY_ENCLOSED_BY = '"'
  EMPTY_FIELD_AS_NULL = FALSE;

INSERT INTO GITHUB_INSIGHTS.RAW.REPO_METADATA
SELECT $1::NUMBER, $2, $3, $4, PARSE_JSON($5)::ARRAY, $6, $7::NUMBER, $8::NUMBER, $9::NUMBER,
       $10::TIMESTAMP_NTZ, $11::TIMESTAMP_NTZ, $12, $13::BOOLEAN, $14::TIMESTAMP_NTZ
FROM @GITHUB_INSIGHTS.GIT.WEBINAR_DBT_GITHUB_INSIGHTS/branches/main/setup/repo_metadata.csv
  (FILE_FORMAT => 'GITHUB_INSIGHTS.RAW.CSV_HEADER');

-- 6. Land hours 00-21. INGESTED_AT keeps the event time, so the source starts out stale
--    and the fresh-data step can show freshness going from WARN to PASS.
INSERT INTO GITHUB_INSIGHTS.WEBINAR_LANDING.GITHUB_EVENTS
SELECT EVENT_ID, EVENT_TYPE, ACTOR_ID, ACTOR_LOGIN, REPO_ID, REPO_NAME, ORG_ID, ORG_LOGIN,
       CREATED_AT, CREATED_AT AS INGESTED_AT, SOURCE_FILE
FROM GITHUB_INSIGHTS.RAW.GITHUB_EVENTS
WHERE CREATED_AT < '2026-04-01 22:00:00';

-- 7. Check: expect ~3.76M raw events, 868 repos, ~3.45M landed events
SELECT
  (SELECT COUNT(*) FROM GITHUB_INSIGHTS.RAW.GITHUB_EVENTS)            AS raw_events,
  (SELECT COUNT(*) FROM GITHUB_INSIGHTS.RAW.REPO_METADATA)            AS repos,
  (SELECT COUNT(*) FROM GITHUB_INSIGHTS.WEBINAR_LANDING.GITHUB_EVENTS) AS landed_events;
