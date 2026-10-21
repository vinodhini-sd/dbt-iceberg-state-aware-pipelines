# Level Up Your dbt Workflows With Snowflake CoCo — Demo Script

25 minutes, 4 sections, all from the Snowsight Workspace. Everything is pre-built; show the code, run the queries live.

**Setup before you start**
- Workspace: `USER$VINOD.PUBLIC.WEBINAR_DBT_GITHUB_INSIGHTS` on `main` (Changes → Pull)
- Morning of the demo, run once: `EXECUTE DBT PROJECT VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS ARGS = 'build';`
- Tabs open: GitHub PR #5 (Slim CI run), the Agents UI on `WEBINAR_DBT_GITHUB_INSIGHTS_AGENT`
- Data: GH Archive, 3.76M events, one day (2026-04-01 UTC). Keep questions to hours, not weeks.

---

## 1. dbt models that materialize as Iceberg tables (6 min)

*Slides: dbt and Iceberg · Snowflake Managed Iceberg Tables*

**Show in the Workspace**
- `dbt_project.yml`, the marts block:
  ```yaml
  marts:
    +materialized: table
    +table_format: iceberg
    +external_volume: SNOWFLAKE_MANAGED
  ```
- `models/marts/fct_repo_activity_hourly.sql`: `incremental` + `merge` + `unique_key`

**Run**
```sql
SHOW ICEBERG TABLES IN SCHEMA VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS;
```
- 6 tables, `external_volume_name = SNOWFLAKE_MANAGED`, `catalog_name = SNOWFLAKE`
- Incremental runs merge ~202K rows (last 2 hours), not the full 1.86M

**Say**
- "Same openness — any Iceberg REST engine can read it. None of the ops tax: no compaction, snapshot expiry or orphan cleanup jobs."
- Real-world note: on managed storage, dbt-snowflake emits `BASE_LOCATION`, which is rejected. Fix is a small macro (`macros/snowflake_managed_iceberg.sql`), or one schema setting: `DEFAULT_METADATA_WRITE_FORMAT = 'ICEBERG'`.

---

## 2. dbt and state-aware orchestration (6 min)

*Slides: DBT PROJECT Object · Results Stage · Putting it all together*

**Run**
```sql
-- The project object deploys straight from Git and records the commit
SHOW DBT PROJECTS IN SCHEMA VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS;

-- Artifacts from the last good prod run, from the results stage
SELECT SYSTEM$DBT_GET_LAST_SUCCESSFUL_RUN_TARGET(
  'VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS');
```

**Live in the Workspace**
1. Make a one-line change, e.g. in `models/marts/mart_trending_repos.sql` add `COUNT(*) AS ACTIVE_HOURS,` below `SHORT_REPO_NAME` (without a change, `state:modified+` selects nothing).
2. Run dbt → Advanced options → **Defer to Production** → pick `VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS`.
3. Args: `build --target ci --select state:modified+`. **Always `--target ci`** — the default `dev` target writes to the prod schema.
4. Result: only `mart_trending_repos` + its tests build, into `WEBINAR_DBT_GITHUB_INSIGHTS_CI`; upstream refs resolve to prod. The Workspace generates the "State-Aware + Deferral" SQL from the slide.
5. Discard the change afterwards (Changes → Revert).

**Show GitHub PR #5** (one-line change): the Slim CI run built **1 model + 2 tests**, upstream refs resolved to prod. Runs as a key-pair service user with a scoped role.

**Mention:** hourly task `REFRESH_GITHUB_INSIGHTS` runs `EXECUTE DBT PROJECT`. Dynamic Tables are also supported (`DBT_DT_DEMO` is the same project as DTs).

---

## 3. dbt and semantic views (6 min)

*Slides: Semantic Views · dbt_semantic_view · Apache Ossie*

**Show**
- `models/semantic/sv_github_activity.sql` (Model 1 — create SV): `materialized='semantic_view'`, tables + relationship, dimensions with synonyms, 8 metrics, `AI_SQL_GENERATION`, 3 verified queries
- `models/marts/mart_ai_repo_leaderboard.sql` (Model 2 — consume SV): a dbt model that selects `FROM SEMANTIC_VIEW({{ ref('sv_github_activity') }} ...)`, so it reuses the governed metric definitions

**Run**
```sql
SELECT * FROM VINO_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.MART_AI_REPO_LEADERBOARD
ORDER BY TOTAL_STARS DESC LIMIT 5;
```

**Ask the agent** (`WEBINAR_DBT_GITHUB_INSIGHTS_AGENT`): "Which AI repos gained the most stars this week?"
- Expected: affaan-m/everything-claude-code (548), Yeachan-Heo/oh-my-claudecode (248), JackChen-me/open-multi-agent (229). It notes the data is one day.

**Say**
- "Semantic layer inside the platform: governed, RBAC, DR, same answer from any surface."
- dbt 1.12 also writes an Ossie document artifact (`osi_document.json`) for portability.

---

## 4. Reproducible data products with CoCo (6 min)

*Slides: Best Practices · Reproducibility · Plugins · Skills Deep Dive · Catalog*

**Show the three layers from the slide**
- **AGENTS.md** — "what we always do": tests on every model, Iceberg for marts, read schemas first
- **Skill** — `.cortex/skills/dbt-iceberg-model/SKILL.md`: frontmatter + steps + gotchas. This project's repeatable workflow for adding a mart, checked into the repo so every engineer and agent gets it.
- **Catalog** — `cortex skill find dbt` / `cortex plugin find dbt`

**Live (optional, low risk):** in CoCo, ask: *"$dbt-iceberg-model — what would you need to add a mart for top orgs by stars?"* It answers from the skill without changing anything.

**Story**
- CoCo's tests caught real bugs in a "working" pipeline: duplicate raw events, repo renames breaking grain, a scoreboard join that inflated totals, and an empty raw `PAYLOAD`. "Anyone can get an agent to produce a result. Professionals ensure the right result, every time."
- "Agents should not make changes directly in production" — CoCo works in branches and PRs; CI deploys.

---

## Wrap (1 min)

Iceberg storage → state-aware runs → governed semantic layer → reproducible with CoCo. Point to the Data Engineering with CoCo guide on the last slide.

## Backup plan

| If this breaks | Do this |
|---|---|
| Workspace defer run is slow | Show the green Slim CI run on PR #5 instead |
| Agent is slow or wrong | Run `MART_AI_REPO_LEADERBOARD` or the verified query SQL directly |
| Snowsight is slow | Show the PR diffs on GitHub |
