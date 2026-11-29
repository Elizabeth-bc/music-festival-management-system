# Appollon project handoff

Updated: 26 November 2026

## Completed today

- Built the Appollon Flask application and responsive HTML/CSS screens.
- Added Appollon branding and a locally stored concert-crowd background image.
- Added customer registration and login with Werkzeug password hashing.
- Added role-based admin, employee, and customer access.
- Added CRUD interfaces for users, artists, venues, festivals, concerts, and staff-managed tickets.
- Connected ticket purchases and staff ticket edits to PostgreSQL routines/triggers.
- Added the admin/employee reports page and the seven required SQL report queries.
- Added Supabase migrations for the six-table schema and PL/pgSQL functions/triggers.
- Added optional demo data, a rollback-only database verification script, Render configuration, and setup instructions.

## Validation completed

- `python -m unittest discover -s tests -v`: 12 tests passed.
- Python syntax checks passed for the Flask app and tests.
- All Supabase SQL scripts parsed; PL/pgSQL routine and verification blocks parsed.
- Local pages and the concert image responded successfully at `http://127.0.0.1:5050`.

These are local/static checks only. The live Supabase project has not yet been connected or tested.

## Database setup status

- Supabase project exists according to the project owner.
- No `.env` file or `DATABASE_URL` is configured in this workspace.
- No migrations have been applied to Supabase.
- Do not paste credentials into chat or commit them. Configure them locally in `.env`.
- The migrations target a new/empty schema; inspect the Supabase project before applying them.

## Next session: connect and verify Supabase

1. Confirm the Supabase database is empty or inspect existing tables and agree how to handle any existing schema/data.
2. In Supabase SQL Editor, apply in order:
   - `supabase/migrations/202611260001_schema.sql`
   - `supabase/migrations/202611260002_routines_and_triggers.sql`
3. Run `supabase/verify.sql` and confirm all database checks pass.
4. Optionally load `supabase/seed.sql` for local/demo data only. It creates demo accounts that all use `AppollonDemo2026!`; remove or replace these before public deployment.
5. Create a dedicated PostgreSQL login for the Flask server and grant it `appollon_runtime`. Do not use the Supabase `service_role` key.
6. Configure `.env` using `.env.example`, with `FLASK_SECRET_KEY`, the dedicated-login `DATABASE_URL`, and `FLASK_DEBUG=1` for local HTTP.
7. Test `/health`, login/registration, CRUD, ticket inventory behavior, and `/reports` against the real database.
8. Resolve any differences between this proposed schema and the team's final DDL; confirm PostgreSQL/PL/pgSQL is accepted by the instructor.

## Key files

- `app.py`: Flask routes, validation, authorization, PostgreSQL integration.
- `supabase/migrations/`: database schema, functions, and triggers.
- `supabase/seed.sql`: optional non-production sample data.
- `supabase/queries.sql`: seven assignment queries used by `/reports`.
- `supabase/verify.sql`: rollback-only test of routines and ticket triggers.
- `README.md`: installation, Supabase setup, and deployment instructions.
