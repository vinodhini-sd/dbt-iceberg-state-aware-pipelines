# Level Up Your dbt Workflows With Snowflake CoCo — Demo Script

40 minutes. Everything is pre-built. Each beat = play the CoCo recording (or show the PR diff), then show the result live in Snowsight.

**Assets**
- Repo: https://github.com/vinodhini-sd/dbt-iceberg-coco-demo (PRs #1–#5, stacked)
- Workspace: `USER$VINOD.PUBLIC."dbt-iceberg-coco-demo"` (Git-synced)
- Prod: `VINO_GITHUB_INSIGHTS.DBT_ICEBERG_DEMO` · CI: `VINO_GITHUB_INSIGHTS.DBT_ICEBERG_CI`
- dbt project object: `VINO_GITHUB_INSIGHTS.DBT_ICEBERG_DEMO.GITHUB_INSIGHTS_ICEBERG` (dbt 1.12.3)
- Agent: `VINO_GITHUB_INSIGHTS.DBT_ICEBERG_DEMO.GITHUB_INSIGHTS_AGENT`
- Recordings (real CoCo sessions, 3x speed, idle trimmed): `recordings/02-coco-extends-project.mp4`, `recordings/03-iceberg.mp4`, `recordings/05-semantic-view.mp4`
- Data: GH Archive, 3.76M events, one day (2026-04-01 UTC). Keep questions to hours, not weeks.

---

## 1. Setup and the problem (3 min)

**Show**
- `RAW.GITHUB_EVENTS` (3.76M rows) and `RAW.REPO_METADATA` (868 repos)
- The `main` branch: a working dbt project with 5 models

**Say**
- "AI can write dbt code. The question is whether it's code you'd put in production."
- "Today: one real project, from raw events to an AI agent, and CoCo does the work at every step."

---

## 2. Giving CoCo context (5 min)

**Show:** `AGENTS.md`

**Say**
- "This is how you get reproducible AI code. The rules live in the repo, not in someone's prompt."
- Point at: tests required on every model, Iceberg for marts, Iceberg-safe types, read schemas before writing SQL.
- "Every engineer and every agent gets the same conventions."

---

## 3. CoCo improves the project (7 min) — PR #1

**Recording:** `recordings/02-coco-extends-project.mp4` (about 8 min; scrub through the plan and the build)

**CoCo prompts in the recording**
> What's in this dbt project and which raw tables does it read from?
>
> Add RAW.REPO_METADATA as a source, build a dim_repos model and an hourly language trends mart, and add tests to every model. Follow AGENTS.md.
>
> Deploy it and run dbt build. Fix anything that fails.

**Show**
- CoCo running DESCRIBE on the raw tables before writing SQL
- New files: `stg_repo_metadata`, `dim_repos`, `mart_repo_language_trends`, schema.yml tests
- The first `dbt build` **fails**, and that's the point:
  - 32 duplicate raw events (double ingestion)
  - 177 events with a null REPO_ID
  - 988 duplicate repo-hours: repo renames broke the grain
- CoCo fixes each one (dedupe, filter, group by IDs + `MAX_BY` for names). Green build.

**Pause on these moments in the recording**
- Just from reading the SQL, CoCo flags that `mart_org_scoreboard` inflates totals (it joins developer-days to repo-hours before summing), and that trending double-counts contributors across hours.
- Its verification pass finds `PAYLOAD` is NULL on all 3.76M raw rows, so merged-PR and push-size metrics are always 0. It flags this as an ingestion problem and doesn't hide it.
- All of these are fixed in the final project (PR #4).

**Say**
- "The tests CoCo added found real bugs in a pipeline that was already 'working'. That's what high-quality AI code means."

---

## 4. Iceberg — the main beat (10 min) — PR #2

**Recording:** `recordings/03-iceberg.mp4` (about 6 min)

**CoCo prompts in the recording**
> Switch the marts from dynamic tables to Snowflake-managed Iceberg tables using dbt's table and incremental materializations, and make the hourly activity fact incremental. Keep staging and intermediate as views.
>
> Deploy it, run dbt build and fix anything that fails. Then show me the Iceberg tables.

**Show the config**
```yaml
marts:
  +materialized: table
  +table_format: iceberg
  +external_volume: SNOWFLAKE_MANAGED
```
```sql
{{ config(materialized='incremental', table_format='iceberg',
          unique_key=['REPO_ID', 'EVENT_HOUR'], incremental_strategy='merge') }}
```

**Run live**
```sql
SHOW ICEBERG TABLES IN SCHEMA VINO_GITHUB_INSIGHTS.DBT_ICEBERG_DEMO;
```
- 5 tables, `external_volume_name = SNOWFLAKE_MANAGED`, `catalog_name = SNOWFLAKE`, Iceberg format v2

**Incremental proof**
- Full build: 1,859,199 rows. Incremental run: merged 202,017 rows (last 2 hours only).

**Real-world wrinkle (the best moment in the recording)**
- `table_format: iceberg` fails: dbt-snowflake always emits `BASE_LOCATION`, which Snowflake-managed storage rejects (dbt 1.9 and 1.12).
- In the recording, CoCo searches the docs and finds a cleaner fix: set Iceberg as the schema's default table format, so plain dbt `table`/`incremental` models become Iceberg with no adapter config:
```sql
ALTER DATABASE VINO_GITHUB_INSIGHTS SET CATALOG = 'SNOWFLAKE';
ALTER SCHEMA VINO_GITHUB_INSIGHTS.DBT_ICEBERG_DEMO SET DEFAULT_METADATA_WRITE_FORMAT = 'ICEBERG';
```
- The repo shows the other route, an explicit per-model config plus a small macro override (`macros/snowflake_managed_iceberg.sql`). Both produce Snowflake-managed Iceberg.
- Talking point: "Two working patterns, and CoCo found the docs-backed one by itself."

**Say**
- "Your dbt output is open Iceberg. Any engine can read it, Snowflake governs it, and there's no separate lake compute layer to run."
- "This is the pattern we recommend: dbt + Snowflake-managed Iceberg."

---

## 5. Running it in Snowflake (6 min) — PR #3

**Show**
- The dbt project object deploys straight from Git:
```sql
CREATE OR REPLACE DBT PROJECT VINO_GITHUB_INSIGHTS.DBT_ICEBERG_DEMO.GITHUB_INSIGHTS_ICEBERG
  FROM '@VINO_GITHUB_INSIGHTS.GIT.DBT_ICEBERG_COCO_DEMO/branches/main'
  DBT_VERSION = '1.12.3';
```
- Task `REFRESH_GITHUB_INSIGHTS`: hourly `EXECUTE DBT PROJECT ... ARGS = 'build'`

**Slim CI (PR #5, a one-line change that adds STAR_SHARE)**
- Open the green GitHub Actions run on PR #5
```sql
EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.DBT_ICEBERG_CI.GITHUB_INSIGHTS_CI
  ARGS = 'build --target ci --state ./imports/state --defer --select state:modified+'
  IMPORTS = (SYSTEM$DBT_GET_LAST_SUCCESSFUL_RUN_TARGET(
    'VINO_GITHUB_INSIGHTS.DBT_ICEBERG_DEMO.GITHUB_INSIGHTS_ICEBERG') AS 'state');
```
- Result: **3 of 40 nodes** built (1 model + 2 tests). Upstream `ref()` resolved to prod `DBT_ICEBERG_DEMO`.

**Quick mention (1 min): Dynamic Tables**
- Show `VINO_GITHUB_INSIGHTS.DBT_DT_DEMO`: the same project materialized as Dynamic Tables. Also supported; not today's focus.

**Say**
- "Prod artifacts come straight from the project object. No artifact bucket to maintain."
- "CI runs as a key-pair service user with a scoped role, not ACCOUNTADMIN."

---

## 6. Semantic view and agent (7 min) — PR #4

**Recording:** `recordings/05-semantic-view.mp4` (about 2.5 min)

**CoCo prompts in the recording**
> Add a semantic view over the Iceberg activity fact and repo dimension, with metrics, synonyms and verified queries.
>
> Deploy it, run dbt build, then use the semantic view to find the AI repos with the most stars.

**Show**
- `models/semantic/sv_github_activity.sql`: tables, relationship, dimensions, 8 metrics, `AI_SQL_GENERATION`, 3 verified queries
- It's a dbt model (`materialized='semantic_view'`), versioned with the pipeline
- Mention: dbt 1.12 also writes an OSI (Open Semantic Interchange) document artifact for portability

**Live: ask the agent**
1. "Which AI repos gained the most stars this week?"
   - Expected: affaan-m/everything-claude-code (548), Yeachan-Heo/oh-my-claudecode (248), JackChen-me/open-multi-agent (229). It notes the data is one day, not a week.
2. Backup: "What was the busiest hour on GitHub?" → 06:00 UTC, 162,744 events
3. Bonus story: "Which orgs had the most merged PRs?"
   - The agent says merged-PR data isn't available and falls back to total PRs (microsoft 875).
   - Story: on the first try it returned all zeros. That's how we found the raw PAYLOAD was empty, and why those metrics were removed.

**Say**
- "One governed definition, used by dbt, BI and AI agents."
- "The agent was good enough to tell us the data was wrong. That's the semantic layer earning its place."

---

## 7. Wrap (2 min)

- CoCo writes the code → dbt builds Iceberg → Snowflake runs and tests it → the semantic view adds meaning → agents answer
- Three things to remember:
  1. CoCo produces trustworthy code when you give it context (AGENTS.md + tests)
  2. dbt + Snowflake-managed Iceberg is the recommended pattern
  3. Semantic views make the pipeline usable by AI agents

---

## Backup plan

| If this breaks | Do this |
|---|---|
| Recording won't play | Show the PR diff on GitHub |
| Agent is slow or wrong | Run the verified query SQL directly against `SV_GITHUB_ACTIVITY` |
| Snowsight is slow | Play the recording for that beat; raw `.cast` files replay with `asciinema play` |

## Reset before the session

```sql
-- Re-run prod so Slim CI has fresh artifacts (they expire after 7 days)
EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.DBT_ICEBERG_DEMO.GITHUB_INSIGHTS_ICEBERG ARGS = 'build';
```
