-- Consumes the semantic view: metric definitions live in sv_github_activity, not here.
SELECT *
FROM SEMANTIC_VIEW(
    {{ ref('sv_github_activity') }}
    DIMENSIONS activity.repo_name, repos.language
    METRICS activity.total_stars, activity.total_forks, activity.total_pull_requests, activity.trending_score
    WHERE repos.is_ai_repo = TRUE
)
