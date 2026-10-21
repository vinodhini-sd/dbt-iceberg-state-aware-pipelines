# Level Up Your dbt Workflows With Snowflake CoCo — Demo Script

GitHub insights project: find the most popular open repos from GH Archive events. One dbt project, run entirely inside Snowflake. Every step below was dry-run end to end; the numbers are real.

**Flow:** build Iceberg marts → change code, rebuild only what changed → fresh data lands, process only what's new → a job fails, rerun only what broke → semantic view built by dbt → make it reproducible with AGENTS.md and skills.

All SQL lives in `demo/`. Open each file in a Snowsight worksheet (or the Workspace) and run statements top to bottom.

---

## Before you go live

1. Run `demo/00_reset.sql` (about 1 minute). Check the last query: `max_hour = 2026-04-01 21:00`, `hours = 22`.
2. Workspace `USER$VINOD.PUBLIC.WEBINAR_DBT_GITHUB_INSIGHTS`: Changes → Pull, on `main`.
3. Role `DBT_ICEBERG_DEPLOYER_RL`, warehouse `VINO_XS`.
4. Tabs open: Workspace (code), worksheet with `demo/*.sql`, **Monitoring → dbt Projects** (run history), the agent in Snowflake Intelligence, **AI & ML → Skills and plugins**.
5. Re-run `00_reset.sql` after every rehearsal. Each step depends on the run history the previous step created, so always run the sections in order.

**Data:** 3.76M public GitHub events from one day (2026-04-01 UTC). The landing table starts with hours 00–21; hours 22–23 "land" live in section 3.

---

## Objects to highlight

| Object | What it is | Where |
|---|---|---|
| `VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS` | dbt project object (deployed from Git, keeps run history) | Catalog / Monitoring → dbt Projects |
| `VINO_GITHUB_INSIGHTS.GIT.WEBINAR_DBT_GITHUB_INSIGHTS` | Git repository object (`vinodhini-sd/WEBINAR_DBT_GITHUB_INSIGHTS`) | Catalog → GIT schema |
| `WEBINAR_LANDING.GITHUB_EVENTS` | Landing table, freshness tracked on `INGESTED_AT` | `models/sources.yml` |
| `DIM_REPOS`, `FCT_REPO_ACTIVITY_HOURLY`, `MART_TRENDING_REPOS`, `MART_ORG_SCOREBOARD`, `MART_REPO_LANGUAGE_TRENDS`, `MART_AI_REPO_LEADERBOARD` | 6 Snowflake-managed Iceberg marts | `models/marts/` |
| `SV_GITHUB_ACTIVITY` | Semantic view built by dbt | `models/semantic/sv_github_activity.sql` |
| `WEBINAR_DBT_GITHUB_INSIGHTS_AGENT` | Cortex Agent on the semantic view | `ci/agent.sql` |
| `AGENTS.md` + `dbt-iceberg-model` skill | Project rules + repeatable workflow | repo root, `.snowflake/cortex/skills/` |
| Branches `demo-step2-new-column`, `demo-step4-broken` | The code changes each step ships | GitHub |

DAG: `landing.github_events → stg_github_events → int_* → fct / mart_trending / mart_org_scoreboard / mart_language_trends`, and `raw.repo_metadata → stg_repo_metadata → dim_repos → sv_github_activity → mart_ai_repo_leaderboard`. The two branches matter: each selector picks a different part of this graph.

---

## 1. Build the project: dbt models as Iceberg marts

**Show in the Workspace**
- `dbt_project.yml`, the marts block:
  ```yaml
  marts:
    +materialized: table
    +table_format: iceberg
    +external_volume: SNOWFLAKE_MANAGED
  ```
- `models/marts/fct_repo_activity_hourly.sql`: `incremental` + `merge` + `unique_key`, 2-hour lookback.

**Run** `demo/01_iceberg_marts.sql`
- `SHOW ICEBERG TABLES`: 6 tables, `external_volume_name = SNOWFLAKE_MANAGED`, `catalog_name = SNOWFLAKE`.
- Top trending repo: `instructkr/claw-code` (7,905 stars, 12,629 contributors), then `sanbuphy/learn-coding-agent`, `anthropics/claude-code`.

**Say**
- "One line of config and every mart is an open Iceberg table. Snowflake manages the storage, so no external volume, no bucket, no compaction or snapshot cleanup jobs."
- "The project runs inside Snowflake as an object: `EXECUTE DBT PROJECT`. No dbt server, no Airflow box. Every run's artifacts are kept for us, which is what makes the next three sections work."
- Gotcha worth sharing: on managed storage, dbt-snowflake emits `BASE_LOCATION`, which Snowflake rejects. The fix is a small macro, `macros/snowflake_managed_iceberg.sql`.

---

## 2. Change code, rebuild only what changed — `state:modified+`

**Story:** "Product wants repo age next to every repo. One new column in `dim_repos`."

**Show** the diff on GitHub: branch `demo-step2-new-column` adds one line to `models/marts/dim_repos.sql`:
```sql
DATEDIFF('day', REPO_CREATED_AT, '2026-04-01'::DATE) AS REPO_AGE_DAYS
```

**Run** `demo/02_state_modified.sql`
1. `ALTER DBT PROJECT ... DEPLOY FROM '.../branches/demo-step2-new-column'` ships the change.
2. `ls --select state:modified+` previews 4 models: `dim_repos`, `mart_repo_language_trends`, `sv_github_activity`, `mart_ai_repo_leaderboard`.
3. `build --select state:modified+` builds **10 of 45 nodes** in about 12s (full build: 45 nodes, about 25s).
4. `REPO_AGE_DAYS` is live: `openclaw/openclaw` 128 days, `tensorflow/tensorflow` 3,798.

**Say**
- "`state:modified+` compares this code with the manifest from the last good run. `+` adds everything downstream, including the semantic view and the mart built on it. The events branch of the DAG doesn't move."
- "Where does that manifest come from? `SYSTEM$DBT_GET_LAST_SUCCESSFUL_RUN_TARGET`. Snowflake keeps every run's artifacts on the project object, so there's no S3 bucket of manifests to manage."
- "`ALTER DBT PROJECT ... DEPLOY` keeps that history. `CREATE OR REPLACE` would wipe it."
- Variant to mention: `+state:modified+` also rebuilds upstream.
- In the Workspace, the same thing is one click: Run → Advanced options → **Defer to Production**, args `build --target ci --select state:modified+`. Use `--target ci`, because `dev` points at the prod schema.

---

## 3. Fresh data lands, process only what's new — `source_status:fresher+`

**Story:** "The ingestion job just dropped two more hours of GitHub events. Don't rebuild the world; rebuild what reads that source."

**Show** `models/sources.yml`: the `landing` source with `loaded_at_field: INGESTED_AT` and `warn_after: 1 hour`.

**Run** `demo/03_fresh_data.sql`, one statement at a time:
1. `source freshness` reports **WARN** (last load was months ago). `SET prev_freshness_qid = LAST_QUERY_ID()` saves that run.
2. `INSERT` lands hours 22:00–23:00: **308,272 events**.
3. `source freshness` again reports **PASS**.
4. `build --select source_status:fresher+` builds **36 of 45 nodes**. `stg_repo_metadata` and `dim_repos` are skipped: their source didn't change.
5. The incremental Iceberg fact merged **130,427 rows**, only the new hours, instead of rebuilding 1.86M. The check query shows hours 22 and 23 now present.

**Say**
- "dbt compares two freshness snapshots: the one from before the load and the one from now. Only sources with newer data, plus everything downstream, get selected."
- "Two layers of savings: the selector skips the branches that didn't change, and the incremental model only merges new rows in the branch that did."
- Real world: put steps 3 and 4 in a task that runs after your loader. Steps 1–3 here just make the before/after visible.

---

## 4. A job fails, rerun only what broke — `result:error+` / `result:fail`

### A. Bad code (model errors)

**Story:** "Someone adds `SUM(PUSH_SIZE)` to `int_developer_activity`. That column doesn't exist in staging."

**Run** `demo/04_retry_failed.sql`, part A:
1. Deploy `demo-step4-broken`.
2. `build` **fails** (this is expected, it returns an error): `int_developer_activity: invalid identifier 'PUSH_SIZE'`. Its child `mart_org_scoreboard` is skipped; everything else succeeds.
3. Deploy the fix (back to `demo-step2-new-column`).
4. `build --select result:error+` reruns **7 of 45 nodes**: the broken model, its tests, and the skipped mart.

### B. Bad data (test fails)

**Story:** "A corrupt file lands with 50 events missing `EVENT_TYPE`."

**Run** part B:
5. `INSERT` the corrupt file.
6. `build` **fails** (expected): source `not_null` test on `EVENT_TYPE` fails, **32 nodes skipped**. The repo metadata branch still builds.
7. Quarantine: `DELETE` the corrupt file's rows.
8. `build --select 1+result:fail+ result:skipped+` reruns **36 of 45 nodes**.

**Say**
- "`SYSTEM$DBT_GET_LAST_FAILED_RUN_TARGET` hands dbt the failed run's `run_results.json`. `result:error+` means 'what errored, plus what it blocked'."
- "Same idea for tests. Tests have no children, so add `result:skipped+` to pick up the models the failure blocked."
- "Compare with `dbt retry`: retry replays the last command as-is. Selectors let you decide what reruns, after a fix."
- Gotcha learned while building this: if the fix changes the test itself (say, its accepted values), dbt sees it as a new test and `result:fail` finds nothing. Use this pattern when the fix is to the data, or to an upstream model.

---

## 5. Semantic views inside the dbt project

**Show**
- `models/semantic/sv_github_activity.sql` starts with `{{ config(materialized='semantic_view') }}`. Below that: tables with `{{ ref() }}`, relationship, dimensions with synonyms, 8 metrics, `AI_SQL_GENERATION` instructions, 3 verified queries. It comes from the `Snowflake-Labs/dbt_semantic_view` package (`packages.yml`).
- Point out: it was rebuilt by `state:modified+` in section 2 and `source_status:fresher+` in section 3. It's a regular node in the DAG, with lineage and tests around it.
- `models/marts/mart_ai_repo_leaderboard.sql` selects `FROM SEMANTIC_VIEW({{ ref('sv_github_activity') }} ...)`, so a downstream model reuses the governed metric definitions.

**Run** `demo/05_semantic_view.sql`
- Stars by language, queried by metric name: Rust 9,103, TypeScript 6,105, Shell 1,551.
- Ask the agent (Snowflake Intelligence, `WEBINAR_DBT_GITHUB_INSIGHTS_AGENT`): *"Which AI repos gained the most stars?"* It uses the verified query: `affaan-m/everything-claude-code` 548, `Yeachan-Heo/oh-my-claudecode` 248, `JackChen-me/open-multi-agent` 229.

**Say**
- "The metric definitions live in the same repo, same PR, same CI as the models. Change a model and the semantic view rebuilds with it."
- "Same answer from SQL, from a dbt model, or from an agent."

---

## 6. Make it reproducible: AGENTS.md, skills, catalog

### AGENTS.md — "what we always do"
- Open `AGENTS.md` at the workspace root. CoCo in Snowsight reads it automatically for every conversation in this workspace (CoCo CLI reads it from the repo too).
- Highlight: read schemas before writing SQL, tests on every model, Iceberg marts, and the **Running in Snowflake** section: `DEPLOY FROM` not `CREATE OR REPLACE`, and which selector to use for code, data, and failures. Everything we just demoed, written down once.

### Skill — "how we do this one task"
- `.snowflake/cortex/skills/dbt-iceberg-model/SKILL.md`: frontmatter (`name`, `description`), steps, gotchas. This is where CoCo in Snowsight loads personal skills from in a workspace. The same file is in `.cortex/skills/` for CoCo CLI.
- Show how to create one in Snowsight: in the workspace file browser use **+ Create Skill** (or Upload Skill File / Upload Skill Folder).
- **Live, low risk:** in CoCo, type `/` and pick `dbt-iceberg-model`, then ask: *"What would you need to add a mart for top orgs by stars?"* It answers from the skill without changing anything.

### Catalog — share it with the team
- In CoCo in Snowsight, type: `Share skill dbt-iceberg-model`. Pick the role (default `PUBLIC`) and whether it's discoverable. You get a link like `snow://skill_catalog/USER$VINOD.SKILL_SHARING.DBT_ICEBERG_MODEL`.
- Teammates paste that link into CoCo to install it, or find it with `/find-skill`.
- Open **AI & ML → Skills and plugins**: the skill shows up as a Cortex Extension. As ACCOUNTADMIN you can certify it, change access, see install and usage counts.
- Plugins bundle several skills into one installable unit and follow the same sharing model, but they're shared from CoCo CLI or Desktop (`/share-skill-and-plugin`). Snowsight can share skills, not plugins.

**Say**
- "AGENTS.md is the house rules. A skill is a recipe. The catalog is how the recipe reaches everyone, versioned and governed like any other Snowflake object."
- "Anyone can get an agent to produce a result. The point is getting the right result every time: rules plus recipes, reviewed in PRs, never straight to prod."

---

## Wrap

Iceberg marts → rebuild only what changed (code: `state:modified+`, data: `source_status:fresher+`, failures: `result:error+`) → semantic layer in the same DAG → reproducible with AGENTS.md, skills and the catalog.

## After the demo

Run `demo/00_reset.sql`. It removes the landed hours, redeploys `main`, and rebuilds.

## Backup plan

| If this breaks | Do this |
|---|---|
| A build is slow | Talk through the `ls` preview output; it shows the same selection |
| `source_status:fresher+` selects nothing | Step 1 freshness ran after the insert. Re-run `00_reset.sql`, then section 3 from step 1 |
| `result:error+` selects nothing | The failed build wasn't the last failed run. Re-run part A from step 2 |
| `SET ... LAST_QUERY_ID()` lost (new worksheet session) | Copy the query ID of the step 1 freshness run from Query History and paste it in step 4 |
| Agent is slow | Run `MART_AI_REPO_LEADERBOARD` or the verified query SQL directly |
| Skill sharing not visible | Show the link flow only; the catalog page needs ACCOUNTADMIN |
