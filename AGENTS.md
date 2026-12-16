# AGENTS.md — webinar_dbt_github_insights dbt project

Conventions for anyone (human or AI) changing this project.

## Layers
- `staging/` — one model per source table, light cleanup only. Prefix `stg_`.
- `intermediate/` — joins and rollups. Prefix `int_`.
- `marts/` — business-facing tables. Prefix `mart_`, `fct_`, or `dim_`.

## Rules
- Read the source table schema (DESCRIBE) before writing SQL. Never guess column names.
- Every model gets a description in `schema.yml`.
- Every model gets tests: `not_null` + `unique` on its grain, `relationships` on foreign keys.
- Marts are Snowflake-managed Iceberg tables (`table_format='iceberg'`).
- Iceberg-safe types in marts: timestamps as `TIMESTAMP_NTZ(6)`, no `VARIANT`/`ARRAY` columns.
- Large facts are incremental with an explicit `unique_key`.
- Column names are UPPER_SNAKE_CASE. No hyphens in object names.
- Warehouse: `GITHUB_INSIGHTS_WH`. Don't hardcode databases in models — use `source()` and `ref()`.
- Sources: events from `landing.github_events` (freshness on `INGESTED_AT`), repo metadata from `raw.repo_metadata`.

## Running in Snowflake
- Project object: `GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS`, role `DBT_ICEBERG_DEPLOYER_RL`.
- Ship code with `ALTER DBT PROJECT ... DEPLOY FROM '@...GIT.WEBINAR_DBT_GITHUB_INSIGHTS/branches/<branch>'`. It keeps run history; `CREATE OR REPLACE` wipes it.
- Build only what's needed. Import the earlier run's artifacts with `IMPORTS` and point `--state` at them:
  - changed code: `--select state:modified+` with `SYSTEM$DBT_GET_LAST_SUCCESSFUL_RUN_TARGET`
  - new data: `--select source_status:fresher+` with the previous `source freshness` run's artifacts (`SYSTEM$LOCATE_DBT_ARTIFACTS`)
  - failed run: `--select result:error+` (model errors) or `1+result:fail+ result:skipped+` (test failures) with `SYSTEM$DBT_GET_LAST_FAILED_RUN_TARGET`
- Preview a selection first with `ls --select ... --resource-type model` and `WRITEBACK = FALSE`.
