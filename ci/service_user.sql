-- Service user for the GitHub Actions workflows (slim-ci.yml, deploy-prod.yml).
-- Key-pair auth only: a SERVICE user cannot log in with a password.
--
-- Generate the key pair locally first (never commit rsa_key.p8):
--   openssl genrsa 2048 | openssl pkcs8 -topk8 -inform PEM -out rsa_key.p8 -nocrypt
--   openssl rsa -in rsa_key.p8 -pubout -out rsa_key.pub
-- Paste the body of rsa_key.pub (without the BEGIN/END lines) below.
-- Store the full contents of rsa_key.p8 as the SNOWFLAKE_PRIVATE_KEY_RAW repo secret.

USE ROLE ACCOUNTADMIN;

CREATE USER IF NOT EXISTS SVC_DBT_ICEBERG_CI
  TYPE = SERVICE
  DEFAULT_ROLE = DBT_ICEBERG_DEPLOYER_RL
  DEFAULT_WAREHOUSE = GITHUB_INSIGHTS_WH
  COMMENT = 'GitHub Actions: Slim CI and prod deploys for the GitHub insights dbt project';

ALTER USER SVC_DBT_ICEBERG_CI SET RSA_PUBLIC_KEY = '<paste rsa_key.pub body here>';

-- The deployer role already owns GITHUB_INSIGHTS and has the warehouse, Git and
-- package-download integrations, and EXECUTE TASK. The CI user only needs that role.
GRANT ROLE DBT_ICEBERG_DEPLOYER_RL TO USER SVC_DBT_ICEBERG_CI;

-- Check: the key fingerprint should be set
DESC USER SVC_DBT_ICEBERG_CI;
