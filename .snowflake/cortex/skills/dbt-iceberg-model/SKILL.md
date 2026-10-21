---
name: dbt-iceberg-model
description: Add or change a mart in the webinar_dbt_github_insights dbt project as a Snowflake-managed Iceberg table, with tests, deployed and built in Snowflake. Use when asked to add a mart, fact, or dimension, or to convert a model to Iceberg, in this repo.
---

# dbt Iceberg Model

Repeatable workflow for marts in this project. Follow AGENTS.md for conventions.

## Steps

1. **Read before writing.** `DESCRIBE TABLE` every source or upstream relation you select from. Never guess column names.
2. **Write the model in `models/marts/`.**
   - Marts inherit `table_format: iceberg` and `external_volume: SNOWFLAKE_MANAGED` from `dbt_project.yml`. Don't repeat them per model.
   - Large facts: `materialized='incremental'`, `incremental_strategy='merge'`, explicit `unique_key`, and an `is_incremental()` lookback filter.
   - Iceberg-safe types only: `TIMESTAMP_NTZ(6)`, no `VARIANT`/`ARRAY` columns.
   - Aggregate each input to the target grain before joining. No fan-out joins.
3. **Add tests in `models/marts/schema.yml`.** `not_null` + `unique` on the grain (use a concatenated expression for composite keys), plus a model description.
4. **Deploy and build in Snowflake, never locally:**
   ```sql
   ALTER GIT REPOSITORY VINO_GITHUB_INSIGHTS.GIT.WEBINAR_DBT_GITHUB_INSIGHTS FETCH;
   EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS_CI.WEBINAR_DBT_GITHUB_INSIGHTS_CI
     ARGS = 'build --target ci --state ./imports/state --defer --select state:modified+'
     IMPORTS = (SYSTEM$DBT_GET_LAST_SUCCESSFUL_RUN_TARGET(
       'VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS') AS 'state');
   ```
   Work on a feature branch; CI builds into `WEBINAR_DBT_GITHUB_INSIGHTS_CI`. Never write to prod (`WEBINAR_DBT_GITHUB_INSIGHTS`) directly.
5. **Verify** with `SHOW ICEBERG TABLES IN SCHEMA VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS_CI` and a row-count spot check against the upstream model.

## Gotchas
- `table_format: iceberg` on Snowflake-managed storage needs `macros/snowflake_managed_iceberg.sql`: dbt-snowflake always emits `BASE_LOCATION`, which managed storage rejects.
- After changing an incremental model's logic or columns, run with `--full-refresh`.
- Events come from `source('landing', 'github_events')` (`WEBINAR_LANDING.GITHUB_EVENTS`). It has no payload column; count by `EVENT_TYPE` instead.
- Redeploy with `ALTER DBT PROJECT ... DEPLOY FROM`, not `CREATE OR REPLACE`: replacing the object deletes the run history that `state:`, `result:` and `source_status:` selectors need.
