{{ config(materialized='semantic_view') }}

TABLES (
    activity AS {{ ref('fct_repo_activity_hourly') }}
        PRIMARY KEY (REPO_ID, EVENT_HOUR)
        WITH SYNONYMS = ('repo activity', 'github events')
        COMMENT = 'Hourly GitHub activity per repo (Iceberg fact)',
    repos AS {{ ref('dim_repos') }}
        PRIMARY KEY (REPO_ID)
        WITH SYNONYMS = ('repositories', 'projects')
        COMMENT = 'Repo metadata: language, topics, license. Only enriched repos are present.'
)

RELATIONSHIPS (
    activity_to_repos AS activity(REPO_ID) REFERENCES repos(REPO_ID)
)

DIMENSIONS (
    activity.event_hour AS activity.EVENT_HOUR
        WITH SYNONYMS = ('hour', 'time')
        COMMENT = 'Hour of activity (UTC). Data covers a single day.',
    activity.repo_name AS activity.REPO_NAME
        WITH SYNONYMS = ('repository', 'repo')
        COMMENT = 'owner/repo',
    activity.owner_name AS activity.OWNER_NAME
        WITH SYNONYMS = ('org', 'organization', 'owner'),
    repos.language AS repos.LANGUAGE
        WITH SYNONYMS = ('programming language'),
    repos.is_ai_repo AS repos.IS_AI_REPO
        WITH SYNONYMS = ('ai repo', 'ai project', 'llm repo')
        COMMENT = 'TRUE when topics include ai, llm, machine-learning, agents, rag, etc.',
    repos.topics AS repos.TOPICS
        COMMENT = 'Comma-separated GitHub topic tags',
    repos.license AS repos.LICENSE,
    repos.owner_type AS repos.OWNER_TYPE
        COMMENT = 'User or Organization'
)

METRICS (
    activity.total_stars AS SUM(activity.STARS)
        WITH SYNONYMS = ('stars', 'stars gained', 'new stars'),
    activity.total_forks AS SUM(activity.FORKS)
        WITH SYNONYMS = ('forks'),
    activity.total_pull_requests AS SUM(activity.PULL_REQUESTS)
        WITH SYNONYMS = ('prs', 'pull requests'),
    activity.total_pushes AS SUM(activity.PUSHES)
        WITH SYNONYMS = ('pushes', 'commits pushed'),
    activity.total_issue_events AS SUM(activity.ISSUE_EVENTS)
        WITH SYNONYMS = ('issues', 'issue activity')
        COMMENT = 'All IssuesEvent activity (opened, closed, edited). Opened vs closed is not available.',
    activity.total_events AS SUM(activity.TOTAL_EVENTS)
        WITH SYNONYMS = ('activity', 'events'),
    activity.active_repos AS COUNT(DISTINCT activity.REPO_ID)
        WITH SYNONYMS = ('number of repos', 'repo count'),
    activity.trending_score AS SUM(activity.STARS) * 3 + SUM(activity.FORKS) * 2
                               + SUM(activity.PULL_REQUESTS) + SUM(activity.ISSUE_EVENTS)
        WITH SYNONYMS = ('trending', 'momentum')
        COMMENT = 'stars*3 + forks*2 + PRs + issue events'
)

COMMENT = 'GitHub activity on Snowflake-managed Iceberg marts, built with dbt'

AI_SQL_GENERATION 'The data covers a single day (2026-04-01 UTC). For "this week" or "recently", use all available data. Language, topics and AI flag exist only for enriched repos; when filtering on them, say results cover enriched repos only. Merged-PR and opened-vs-closed detail is not available in this data; say so if asked.'

AI_VERIFIED_QUERIES (
    ai_repos_most_stars AS (
        QUESTION 'Which AI repos gained the most stars?'
        ONBOARDING_QUESTION TRUE
        SQL 'SELECT * FROM SEMANTIC_VIEW(
            {{ this }}
            DIMENSIONS activity.repo_name
            METRICS activity.total_stars
            WHERE repos.is_ai_repo = TRUE
        ) ORDER BY total_stars DESC LIMIT 10'
    ),
    stars_by_language AS (
        QUESTION 'Which programming languages got the most stars?'
        ONBOARDING_QUESTION TRUE
        SQL 'SELECT * FROM SEMANTIC_VIEW(
            {{ this }}
            DIMENSIONS repos.language
            METRICS activity.total_stars, activity.active_repos
            WHERE repos.language IS NOT NULL AND repos.language <> ''Unknown''
        ) ORDER BY total_stars DESC LIMIT 10'
    ),
    activity_by_hour AS (
        QUESTION 'What was the busiest hour on GitHub?'
        ONBOARDING_QUESTION TRUE
        SQL 'SELECT * FROM SEMANTIC_VIEW(
            {{ this }}
            DIMENSIONS activity.event_hour
            METRICS activity.total_events, activity.total_pushes
        ) ORDER BY total_events DESC LIMIT 5'
    )
)
