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
- Warehouse: `VINO_XS`. Don't hardcode databases in models — use `source()` and `ref()`.
