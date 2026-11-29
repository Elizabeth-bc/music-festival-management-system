import os
import unittest
from datetime import date, time
from pathlib import Path
from unittest.mock import patch

os.environ.setdefault("FLASK_SECRET_KEY", "test-only-secret")
os.environ.setdefault(
    "DATABASE_URL",
    "postgresql://unused:unused@localhost:5432/unused",
)
os.environ.setdefault("FLASK_DEBUG", "1")

from app import (
    REPORT_QUERIES,
    RESOURCES,
    User,
    app,
    login_manager,
    parse_resource_form,
    resource_for,
)
from flask_login import login_user
from werkzeug.exceptions import Forbidden
from werkzeug.security import check_password_hash


class FlaskAppTests(unittest.TestCase):
    def setUp(self):
        self.original_user_loader = login_manager._user_callback
        login_manager._user_callback = lambda user_id: User(
            user_id,
            "Test Customer",
            "customer@example.com",
            "customer",
        )
        self.original_csrf_setting = app.config["WTF_CSRF_ENABLED"]
        app.config["WTF_CSRF_ENABLED"] = False
        app.testing = True
        self.client = app.test_client()

    def tearDown(self):
        login_manager._user_callback = self.original_user_loader
        app.config["WTF_CSRF_ENABLED"] = self.original_csrf_setting
        app.testing = False

    def sign_in_customer(self):
        with self.client.session_transaction() as session:
            session["_user_id"] = "7"
            session["_fresh"] = True

    def test_login_page_renders(self):
        response = self.client.get("/login")
        self.assertEqual(response.status_code, 200)
        self.assertIn(b"Sign in to Appollon", response.data)

    def test_registration_page_renders_and_validates_without_database(self):
        response = self.client.get("/register")
        self.assertEqual(response.status_code, 200)
        self.assertIn(b"Create your account", response.data)
        response = self.client.post(
            "/register",
            data={
                "full_name": "",
                "email": "not-an-email",
                "password": "short",
                "password_confirmation": "different",
            },
        )
        self.assertEqual(response.status_code, 400)
        self.assertIn(b"Enter a valid email address.", response.data)

    def test_registration_calls_database_routine_with_a_password_hash(self):
        class FakeCursor:
            def __init__(self):
                self.statement = None
                self.parameters = None

            def __enter__(self):
                return self

            def __exit__(self, _type, _value, _traceback):
                return False

            def execute(self, statement, parameters):
                self.statement = statement
                self.parameters = parameters

            def fetchone(self):
                return {"register_user": 42}

        class FakeDatabase:
            def __init__(self):
                self.last_cursor = FakeCursor()

            def transaction(self):
                from contextlib import nullcontext

                return nullcontext()

            def cursor(self):
                return self.last_cursor

        database = FakeDatabase()
        with patch("app.get_db", return_value=database):
            response = self.client.post(
                "/register",
                data={
                    "full_name": "New Customer",
                    "email": "  PERSON@example.com ",
                    "password": "long-enough-demo-pass",
                    "password_confirmation": "long-enough-demo-pass",
                },
            )
        self.assertEqual(response.status_code, 302)
        self.assertEqual(response.headers["Location"], "/dashboard")
        self.assertIn("register_user", database.last_cursor.statement)
        self.assertEqual(database.last_cursor.parameters[:2], ("New Customer", "person@example.com"))
        stored_hash = database.last_cursor.parameters[2]
        self.assertNotEqual(stored_hash, "long-enough-demo-pass")
        self.assertTrue(check_password_hash(stored_hash, "long-enough-demo-pass"))

    def test_customer_cannot_write_or_delete_records(self):
        self.sign_in_customer()
        for method, path in (
            ("get", "/manage/users/new"),
            ("get", "/manage/concerts/new"),
            ("get", "/manage/festivals/new"),
            ("post", "/manage/tickets/12/delete"),
            ("get", "/reports"),
        ):
            with self.subTest(path=path):
                response = getattr(self.client, method)(path)
                self.assertEqual(response.status_code, 403)

    def test_customer_can_view_events_but_not_users(self):
        with app.test_request_context():
            login_user(User(7, "Test Customer", "customer@example.com", "customer"))
            self.assertEqual(resource_for("concerts")["slug"], "concerts")
            with self.assertRaises(Forbidden):
                resource_for("users")

    def test_concert_form_parses_date_time_and_integer_fields(self):
        with app.test_request_context(
            method="POST",
            data={
                "title": "Opening Night",
                "concert_date": "2026-12-20",
                "start_time": "19:30",
                "ticket_price": "25.50",
                "available_tickets": "120",
                "artist_id": "1",
                "venue_id": "1",
                "festival_id": "",
            },
        ):
            values, errors = parse_resource_form(RESOURCES["concerts"], False)
        self.assertEqual(errors, [])
        self.assertEqual(values["concert_date"], date(2026, 12, 20))
        self.assertEqual(values["start_time"], time(19, 30))
        self.assertEqual(values["available_tickets"], 120)
        self.assertIsNone(values["festival_id"])

    def test_ticket_quantity_must_be_a_whole_number(self):
        with app.test_request_context(
            method="POST",
            data={"user_id": "7", "concert_id": "3", "quantity": "1.5"},
        ):
            _values, errors = parse_resource_form(RESOURCES["tickets"], False)
        self.assertIn("Quantity must be a whole number.", errors)

    def test_ticket_foreign_keys_must_be_integer_ids(self):
        with app.test_request_context(
            method="POST",
            data={"user_id": "customer", "concert_id": "upcoming", "quantity": "1"},
        ):
            _values, errors = parse_resource_form(RESOURCES["tickets"], False)
        self.assertEqual(len(errors), 2)

    def test_all_templates_compile(self):
        for template in (
            "base.html",
            "login.html",
            "register.html",
            "dashboard.html",
            "resource_list.html",
            "resource_form.html",
            "buy_ticket.html",
            "reports.html",
            "error.html",
        ):
            with self.subTest(template=template):
                app.jinja_env.get_template(template)

    def test_seven_report_queries_are_loaded_from_sql_file(self):
        self.assertEqual(len(REPORT_QUERIES), 7)
        self.assertEqual([report["number"] for report in REPORT_QUERIES], list("1234567"))
        self.assertIn("AVG(capacity)", REPORT_QUERIES[2]["query"])
        self.assertIn("CURRENT_DATE + 30", REPORT_QUERIES[4]["query"])

    def test_supabase_migrations_cover_schema_routines_and_ticket_triggers(self):
        migrations = Path(__file__).parents[1] / "supabase" / "migrations"
        schema = (migrations / "202611260001_schema.sql").read_text(encoding="utf-8")
        routines = (
            migrations / "202611260002_routines_and_triggers.sql"
        ).read_text(encoding="utf-8")
        for table in ('"user"', "artist", "venue", "festival", "concert", "ticket"):
            with self.subTest(table=table):
                self.assertIn(f"CREATE TABLE {table}", schema)
        for routine in (
            "register_user",
            "purchase_ticket",
            "calculate_festival_revenue",
            "get_artist_concert_count",
            "maintain_ticket_inventory",
        ):
            with self.subTest(routine=routine):
                self.assertIn(f"FUNCTION {routine}", routines)
        self.assertIn("CREATE TRIGGER ticket_inventory_guard", routines)
        self.assertIn("CREATE TRIGGER concert_schedule_guard", routines)

    def test_optional_seed_demo_password_hash_matches_app_hashing(self):
        seed_sql = (
            Path(__file__).parents[1] / "supabase" / "seed.sql"
        ).read_text(encoding="utf-8")
        stored_hash = seed_sql.split("'scrypt:", 1)[1].split("'", 1)[0]
        self.assertTrue(check_password_hash(f"scrypt:{stored_hash}", "AppollonDemo2026!"))


if __name__ == "__main__":
    unittest.main()
