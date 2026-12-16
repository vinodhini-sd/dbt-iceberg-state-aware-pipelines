-- Cortex Agent over the dbt-built semantic view. Recreate after the semantic view changes.
CREATE OR REPLACE AGENT GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS_AGENT
  COMMENT = 'Answers questions about GitHub activity from the dbt + Iceberg semantic view'
  PROFILE = '{"display_name": "GitHub Insights"}'
  FROM SPECIFICATION
  $$
  models:
    orchestration: auto

  instructions:
    response: "Be concise. Lead with the answer, then a short table. The data covers a single day (2026-04-01 UTC); say so when the question implies a longer time range. Language, topics and AI flag only exist for enriched repos; mention that when you filter on them."
    orchestration: "Use the GitHubActivity tool for every question about repos, stars, forks, PRs, pushes, languages, orgs or activity over time."
    sample_questions:
      - question: "Which AI repos gained the most stars?"
      - question: "Which programming languages got the most stars?"
      - question: "What was the busiest hour on GitHub?"

  tools:
    - tool_spec:
        type: "cortex_analyst_text_to_sql"
        name: "GitHubActivity"
        description: "Hourly GitHub activity per repo (stars, forks, PRs, pushes, events) joined to repo metadata (language, topics, license, AI flag). Built by dbt on Snowflake-managed Iceberg tables."
    - tool_spec:
        type: "data_to_chart"
        name: "data_to_chart"
        description: "Generates charts from query results"

  tool_resources:
    GitHubActivity:
      semantic_view: "GITHUB_INSIGHTS.WEBINAR_DBT_GITHUB_INSIGHTS.SV_GITHUB_ACTIVITY"
      execution_environment:
        type: "warehouse"
        warehouse: "GITHUB_INSIGHTS_WH"
  $$;
