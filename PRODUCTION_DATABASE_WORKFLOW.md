# Production database workflow

This repository has two Supabase references:

- `supabase/config.toml` currently identifies the Lovable Cloud project.
- Production Vercel traffic must use project `kckxfhhehcxfcrsxaofb`.

The production workflow always passes the production project ref explicitly and refuses to run against any other ref.

## One-time production baseline

After confirming a current backup exists, run the **Baseline production Supabase database** GitHub Actions workflow from the `codex/production-db-workflow` branch. It uses a GitHub-hosted Ubuntu runner, so local Docker Desktop is not required. The workflow records the current production state in `supabase/migrations/` and commits the generated baseline to the review branch.

Review the generated file in `supabase/migrations/` before merging. Confirm it contains the current production schema, including:

- `outlets.loan_rate_7d_pct`
- `outlets.loan_rate_14d_pct`
- `outlets.loan_rate_30d_pct`
- `public.place_order_with_rate_quote(...)`

Do not merge or enable the production migration workflow before reviewing the baseline. Open a pull request from the review branch after inspection.

## GitHub environment configuration

Create a GitHub environment named `production` and add:

- Variable: `SUPABASE_PROJECT_REF` = `kckxfhhehcxfcrsxaofb`
- Variable: `PRODUCTION_DB_MIGRATIONS_ENABLED` = `false` until the baseline is merged and verified; then set it to `true`
- Secret: `SUPABASE_ACCESS_TOKEN`
- Secret: `SUPABASE_DB_PASSWORD`
- Secret: `PRODUCTION_DATABASE_URL`

Keep the database URL and access token server-side. Never place them in `VITE_*` variables.

Before running the baseline workflow, run **Validate production Supabase credentials** from GitHub Actions. It performs a harmless read-only query against the exact production project and does not print either secret.

The workflow applies `supabase/migrations` and then verifies the production outlet-rate columns and rate-quote checkout function. The PostgREST reload belongs in the migration SQL that requires it, such as migration `0058`.
