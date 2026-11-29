# music-festival-management-system

A database-driven Music Festival and Concert Management System designed to manage users, events, artists, venues, tickets, bookings, and other festival-related operations.

## Appollon — Music Festival & Concert Management

Appollon is the CMPE344 music festival project: a Flask/HTML application backed by Supabase PostgreSQL. This implementation follows the six-table proposal in the project brief and keeps the assignment-compatible custom `"user"` table with Werkzeug password hashes.

## What is included

- Login and customer registration, with server-side password hashing.
- Admin, employee, and customer roles; role checks are enforced on Flask routes.
- CRUD pages for users, artists, venues, festivals, concerts, and staff-managed tickets.
- Customer-only ticket buying and own-ticket history.
- PostgreSQL transactions and triggers for ticket price and inventory consistency.
- Admin/employee dashboard and all seven required report queries.
- Supabase schema, functions, procedures, triggers, and optional demo data under `supabase/`.

## Supabase setup

These migration files are for a **new/empty project schema**. Check the Supabase SQL Editor for existing tables before applying them; do not apply the schema migration over tables containing data.

1. In the Supabase dashboard, open **SQL Editor**.
2. Run `supabase/migrations/202611260001_schema.sql`.
3. Run `supabase/migrations/202611260002_routines_and_triggers.sql`.
4. Optionally run `supabase/seed.sql` for demo data. Every demo account uses `AppollonDemo2026!`; these accounts are for local testing only and must not be used in a deployed project.
5. Run `supabase/verify.sql`. It creates temporary data and rolls it all back after checking the procedures, functions, schedule guard, ticket sale, and inventory trigger.
6. Create a dedicated login role for the Flask server. In SQL Editor, replace the password with a strong unique secret before running:

   ```sql
   CREATE ROLE appollon_login LOGIN PASSWORD 'replace-with-a-strong-unique-password';
   GRANT appollon_runtime TO appollon_login;
   ```

   The migration grants `appollon_runtime` the table and routine privileges the Flask server needs and revokes direct table/function access from the Supabase `anon` and `authenticated` API roles. Never use the Supabase `service_role` key in this Flask app.

6. Copy `.env.example` to `.env`. Set `DATABASE_URL` to the connection string for `appollon_login` and set `FLASK_SECRET_KEY` to a separate random secret. Use SSL (`sslmode=require`). A Supabase session pooler or direct connection can be used if supported by your network.

The database contains:

- `"user"`: `user_id`, `full_name`, `email`, `password_hash`, `role`, `created_at`
- `artist`: `artist_id`, `name`, `genre`, `country`, `contact_email`
- `venue`: `venue_id`, `name`, `city`, `address`, `capacity`
- `festival`: `festival_id`, `name`, `start_date`, `end_date`, `venue_id`
- `concert`: `concert_id`, `title`, `concert_date`, `start_time`, `ticket_price`, `available_tickets`, `artist_id`, `venue_id`, `festival_id`
- `ticket`: `ticket_id`, `user_id`, `concert_id`, `quantity`, `total_price`, `purchase_date`, `status`

The SQL routines are `register_user`, `purchase_ticket`, `calculate_festival_revenue`, and `get_artist_concert_count`. Triggers prevent duplicate venue/date/time concert schedules, keep ticket counts within venue capacity, block overselling, calculate order totals, and adjust inventory when paid tickets are inserted, updated, cancelled, refunded, or deleted.

## Run locally

Use Python 3.11 or newer:

```bash
python -m venv .venv
source .venv/bin/activate
pip install -r requirements.txt
cp .env.example .env
```

Fill in `.env`, then run:

```bash
flask --app app run --debug
```

You can also start the web interface directly with `python gui.py`.

For local HTTP only, set `FLASK_DEBUG=1` in `.env` so the session cookie works on localhost. Keep it at `0` in production.

Create the initial admin using a password of at least 12 characters:

```bash
flask --app app create-admin
```

Optional demo data can be loaded **instead of** creating an admin manually. The seed includes a demo admin at `admin@appollon.demo`, with the password `AppollonDemo2026!`. Remove these sample accounts before exposing the app publicly.

Run unit checks:

```bash
python -m unittest discover -s tests -v
```

## Reports

The seven SQL statements required for the project are in `supabase/queries.sql`. Staff can view their live results in the app at `/reports`.

## Online deployment

Deploy this folder as a Python web service (for example, on Render or Railway) with:

- Build command: `pip install -r requirements.txt`
- Start command: `gunicorn app:app`
- Private environment variables: `FLASK_SECRET_KEY`, `DATABASE_URL`, and `FLASK_DEBUG=0`

`DATABASE_URL` and `FLASK_SECRET_KEY` belong in the host’s secret/environment settings, never in source control. The repository includes a `Procfile` for platforms that use it.

## Assignment note

Supabase uses PostgreSQL/PL/pgSQL, whereas the project brief discusses Oracle PL/SQL. Confirm with the instructor that PostgreSQL equivalents are accepted before submitting the database objects.
