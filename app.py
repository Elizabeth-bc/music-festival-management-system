import os
import re
from datetime import date
from datetime import time as time_value
from decimal import Decimal, InvalidOperation
from functools import wraps
from getpass import getpass
from pathlib import Path

import psycopg
from dotenv import load_dotenv
from flask import (
    Flask,
    abort,
    flash,
    g,
    redirect,
    render_template,
    request,
    url_for,
)
from flask_login import (
    LoginManager,
    UserMixin,
    current_user,
    login_required,
    login_user,
    logout_user,
)
from flask_wtf.csrf import CSRFProtect, generate_csrf
from psycopg import sql
from psycopg.rows import dict_row
from werkzeug.security import check_password_hash, generate_password_hash

load_dotenv()

app = Flask(__name__)
app.config.update(
    SECRET_KEY=os.environ.get("FLASK_SECRET_KEY"),
    DATABASE_URL=os.environ.get("DATABASE_URL"),
    SESSION_COOKIE_HTTPONLY=True,
    SESSION_COOKIE_SAMESITE="Lax",
    SESSION_COOKIE_SECURE=os.environ.get("FLASK_DEBUG") != "1",
)

if not app.config["SECRET_KEY"]:
    raise RuntimeError("Set FLASK_SECRET_KEY in the environment before starting the app.")
if not app.config["DATABASE_URL"]:
    raise RuntimeError("Set DATABASE_URL in the environment before starting the app.")

csrf = CSRFProtect(app)
login_manager = LoginManager(app)
login_manager.login_view = "login"
login_manager.login_message = "Please sign in to continue."
login_manager.login_message_category = "info"

ROLES = ("admin", "employee", "customer")

RESOURCES = {
    "users": {
        "title": "Users",
        "singular": "user",
        "table": "user",
        "roles": ("admin",),
        "manage_roles": ("admin",),
        "columns": ("full_name", "email", "role", "created_at"),
        "fields": (
            {"name": "full_name", "label": "Full name", "type": "text", "required": True},
            {"name": "email", "label": "Email", "type": "email", "required": True},
            {"name": "password", "label": "Password", "type": "password", "required": True},
            {
                "name": "role",
                "label": "Role",
                "type": "select",
                "required": True,
                "options": tuple((role, role.title()) for role in ROLES),
            },
        ),
    },
    "artists": {
        "title": "Artists",
        "singular": "artist",
        "table": "artist",
        "roles": ("admin", "employee"),
        "manage_roles": ("admin", "employee"),
        "columns": ("name", "genre", "country", "contact_email"),
        "fields": (
            {"name": "name", "label": "Artist name", "type": "text", "required": True},
            {"name": "genre", "label": "Genre", "type": "text"},
            {"name": "country", "label": "Country", "type": "text"},
            {"name": "contact_email", "label": "Contact email", "type": "email"},
        ),
    },
    "venues": {
        "title": "Venues",
        "singular": "venue",
        "table": "venue",
        "roles": ("admin", "employee"),
        "manage_roles": ("admin", "employee"),
        "columns": ("name", "city", "address", "capacity"),
        "fields": (
            {"name": "name", "label": "Venue name", "type": "text", "required": True},
            {"name": "city", "label": "City", "type": "text"},
            {"name": "address", "label": "Address", "type": "text"},
            {
                "name": "capacity",
                "label": "Capacity",
                "type": "number",
                "required": True,
                "min": "1",
                "integer": True,
            },
        ),
    },
    "festivals": {
        "title": "Festivals",
        "singular": "festival",
        "table": "festival",
        "roles": ("admin", "employee", "customer"),
        "manage_roles": ("admin", "employee"),
        "columns": ("name", "start_date", "end_date", "venue_name"),
        "fields": (
            {"name": "name", "label": "Festival name", "type": "text", "required": True},
            {"name": "start_date", "label": "Start date", "type": "date", "required": True},
            {"name": "end_date", "label": "End date", "type": "date", "required": True},
            {
                "name": "venue_id",
                "label": "Venue",
                "type": "select",
                "required": True,
                "value_type": "integer",
                "choice_query": "SELECT venue_id AS value, name AS label FROM venue ORDER BY name",
            },
        ),
    },
    "concerts": {
        "title": "Concerts",
        "singular": "concert",
        "table": "concert",
        "roles": ("admin", "employee", "customer"),
        "manage_roles": ("admin", "employee"),
        "columns": (
            "title",
            "concert_date",
            "start_time",
            "artist_name",
            "venue_name",
            "festival_name",
            "ticket_price",
            "available_tickets",
        ),
        "fields": (
            {"name": "title", "label": "Concert title", "type": "text", "required": True},
            {
                "name": "concert_date",
                "label": "Date",
                "type": "date",
                "required": True,
            },
            {
                "name": "start_time",
                "label": "Start time",
                "type": "time",
                "required": True,
            },
            {
                "name": "ticket_price",
                "label": "Ticket price",
                "type": "number",
                "required": True,
                "min": "0",
                "step": "0.01",
            },
            {
                "name": "available_tickets",
                "label": "Available tickets",
                "type": "number",
                "required": True,
                "min": "0",
                "integer": True,
            },
            {
                "name": "artist_id",
                "label": "Artist",
                "type": "select",
                "required": True,
                "value_type": "integer",
                "choice_query": "SELECT artist_id AS value, name AS label FROM artist ORDER BY name",
            },
            {
                "name": "venue_id",
                "label": "Venue",
                "type": "select",
                "required": True,
                "value_type": "integer",
                "choice_query": "SELECT venue_id AS value, name AS label FROM venue ORDER BY name",
            },
            {
                "name": "festival_id",
                "label": "Festival",
                "type": "select",
                "required": False,
                "nullable": True,
                "value_type": "integer",
                "choice_query": (
                    "SELECT festival_id AS value, name AS label FROM festival ORDER BY name"
                ),
            },
        ),
    },
    "tickets": {
        "title": "Tickets",
        "singular": "ticket",
        "table": "ticket",
        "roles": ("admin", "employee", "customer"),
        "manage_roles": ("admin", "employee"),
        "columns": (
            "ticket_id",
            "customer_name",
            "concert_title",
            "quantity",
            "total_price",
            "purchase_date",
            "status",
        ),
        "fields": (
            {
                "name": "user_id",
                "label": "Customer",
                "type": "select",
                "required": True,
                "value_type": "integer",
                "choice_query": (
                    'SELECT user_id AS value, full_name AS label FROM "user" '
                    "WHERE role = 'customer' ORDER BY full_name"
                ),
            },
            {
                "name": "concert_id",
                "label": "Concert",
                "type": "select",
                "required": True,
                "value_type": "integer",
                "choice_query": (
                    "SELECT concert_id AS value, title || ' — ' || "
                    "to_char(concert_date, 'Mon DD') AS label FROM concert "
                    "WHERE concert_date >= CURRENT_DATE ORDER BY concert_date, start_time"
                ),
            },
            {
                "name": "quantity",
                "label": "Quantity",
                "type": "number",
                "required": True,
                "min": "1",
                "integer": True,
            },
        ),
    },
}

LIST_QUERIES = {
    "users": """
        SELECT user_id, full_name, email, role, created_at
        FROM "user"
        ORDER BY full_name
    """,
    "artists": """
        SELECT artist_id, name, genre, country, contact_email
        FROM artist ORDER BY name
    """,
    "venues": """
        SELECT venue_id, name, city, address, capacity
        FROM venue ORDER BY name
    """,
    "festivals": """
        SELECT f.festival_id, f.name, f.start_date, f.end_date, v.name AS venue_name
        FROM festival f JOIN venue v ON v.venue_id = f.venue_id
        ORDER BY f.start_date
    """,
    "concerts": """
        SELECT c.concert_id, c.title, c.concert_date, c.start_time,
               a.name AS artist_name, v.name AS venue_name, f.name AS festival_name,
               c.ticket_price, c.available_tickets
        FROM concert c
        JOIN artist a ON a.artist_id = c.artist_id
        JOIN venue v ON v.venue_id = c.venue_id
        LEFT JOIN festival f ON f.festival_id = c.festival_id
        ORDER BY c.concert_date, c.start_time
    """,
    "tickets": """
        SELECT t.ticket_id, u.full_name AS customer_name, c.title AS concert_title,
               t.quantity, t.total_price, t.purchase_date, t.status
        FROM ticket t
        JOIN "user" u ON u.user_id = t.user_id
        JOIN concert c ON c.concert_id = t.concert_id
        ORDER BY t.purchase_date DESC
    """,
}

REPORT_QUERY_PATH = Path(__file__).parent / "supabase" / "queries.sql"


def load_report_queries():
    source = REPORT_QUERY_PATH.read_text(encoding="utf-8")
    matches = re.findall(
        r"^-- Q(\d+): ([^\r\n]+)\r?\n(.*?);",
        source,
        re.MULTILINE | re.DOTALL,
    )
    if len(matches) != 7:
        raise RuntimeError("supabase/queries.sql must define exactly seven numbered queries.")
    return tuple(
        {"number": number, "title": title, "query": query.strip()}
        for number, title, query in matches
    )


REPORT_QUERIES = load_report_queries()


class User(UserMixin):
    def __init__(self, user_id, full_name, email, role):
        self.id = str(user_id)
        self.full_name = full_name
        self.email = email
        self.role = role


def get_db():
    if "db" not in g:
        g.db = psycopg.connect(
            app.config["DATABASE_URL"],
            autocommit=True,
            connect_timeout=5,
            row_factory=dict_row,
        )
    return g.db


@app.teardown_appcontext
def close_db(_error=None):
    db = g.pop("db", None)
    if db is not None:
        db.close()


@login_manager.user_loader
def load_user(user_id):
    with get_db().cursor() as cursor:
        cursor.execute(
            'SELECT user_id, full_name, email, role FROM "user" WHERE user_id = %s',
            (user_id,),
        )
        row = cursor.fetchone()
    if row is None:
        return None
    return User(row["user_id"], row["full_name"], row["email"], row["role"])


@app.context_processor
def inject_template_helpers():
    return {
        "csrf_token": generate_csrf,
        "today_label": date.today().strftime("%A, %B %d"),
    }


@app.template_filter("datefmt")
def format_date(value):
    if value is None:
        return "—"
    if hasattr(value, "strftime"):
        return value.strftime("%b %d, %Y")
    return str(value)


@app.template_filter("timefmt")
def format_time(value):
    if value is None:
        return "—"
    if hasattr(value, "strftime"):
        return value.strftime("%I:%M %p").lstrip("0")
    return str(value)


def roles_required(*roles):
    def decorator(view):
        @wraps(view)
        @login_required
        def wrapped(*args, **kwargs):
            if current_user.role not in roles:
                abort(403)
            return view(*args, **kwargs)

        return wrapped

    return decorator


def resource_for(name):
    resource = RESOURCES.get(name)
    if resource is None:
        abort(404)
    if current_user.role not in resource["roles"]:
        abort(403)
    return {**resource, "slug": name}


def get_resource_id(resource, record_id):
    id_column = f'{resource["table"]}_id'
    table = sql.Identifier(resource["table"])
    column = sql.Identifier(id_column)
    with get_db().cursor() as cursor:
        cursor.execute(
            sql.SQL("SELECT * FROM {} WHERE {} = %s").format(table, column),
            (record_id,),
        )
        row = cursor.fetchone()
    if row is None:
        abort(404)
    return row


def resource_choices(resource):
    choices = {}
    with get_db().cursor() as cursor:
        for field in resource["fields"]:
            if "options" in field:
                choices[field["name"]] = field["options"]
            elif "choice_query" in field:
                cursor.execute(field["choice_query"])
                choices[field["name"]] = [
                    (str(row["value"]), row["label"]) for row in cursor.fetchall()
                ]
    return choices


def parse_resource_form(resource, is_edit):
    values = {}
    errors = []
    for field in resource["fields"]:
        name = field["name"]
        raw_value = request.form.get(name, "").strip()
        if name == "password":
            if not raw_value and is_edit:
                continue
            if not raw_value:
                errors.append("Password is required.")
                continue
            if len(raw_value) < 12:
                errors.append("Password must be at least 12 characters.")
                continue
            values["password_hash"] = generate_password_hash(raw_value)
            continue
        if not raw_value:
            if field.get("required"):
                errors.append(f'{field["label"]} is required.')
            elif field.get("nullable"):
                values[name] = None
            continue
        if "options" in field and raw_value not in {
            option[0] for option in field["options"]
        }:
            errors.append(f'Choose a valid {field["label"].lower()}.')
            continue
        if field.get("value_type") == "integer":
            try:
                values[name] = int(raw_value)
                if values[name] < 1:
                    errors.append(f'Choose a valid {field["label"].lower()}.')
            except ValueError:
                errors.append(f'Choose a valid {field["label"].lower()}.')
            continue
        if field["type"] == "number":
            try:
                number = Decimal(raw_value)
                if not number.is_finite():
                    raise InvalidOperation
                if field.get("min") is not None and number < Decimal(field["min"]):
                    errors.append(f'{field["label"]} must be at least {field["min"]}.')
                    continue
                if field.get("integer") and number != number.to_integral_value():
                    errors.append(f'{field["label"]} must be a whole number.')
                    continue
                values[name] = int(number) if number == number.to_integral_value() else number
            except InvalidOperation:
                errors.append(f'Enter a valid number for {field["label"].lower()}.')
                continue
        elif field["type"] == "date":
            try:
                values[name] = date.fromisoformat(raw_value)
            except ValueError:
                errors.append(f'Enter a valid date for {field["label"].lower()}.')
        elif field["type"] == "time":
            try:
                values[name] = time_value.fromisoformat(raw_value)
            except ValueError:
                errors.append(f'Enter a valid time for {field["label"].lower()}.')
        else:
            values[name] = raw_value
    if "start_date" in values and "end_date" in values:
        if values["end_date"] < values["start_date"]:
            errors.append("End date must be on or after the start date.")
    return values, errors


def fetch_resource_rows(name):
    query = LIST_QUERIES[name]
    params = ()
    if name == "tickets" and current_user.role == "customer":
        query = query.replace(
            "ORDER BY t.purchase_date DESC",
            "WHERE t.user_id = %s ORDER BY t.purchase_date DESC",
        )
        params = (current_user.id,)
    with get_db().cursor() as cursor:
        cursor.execute(query, params)
        return cursor.fetchall()


def render_ticket_form(resource, record_id, values, is_edit, status=200):
    return render_template(
        "resource_form.html",
        resource=resource,
        record_id=record_id,
        values=values,
        choices=resource_choices(resource),
        is_edit=is_edit,
    ), status


def write_ticket_resource(resource, record_id=None):
    is_edit = record_id is not None
    values, errors = parse_resource_form(resource, is_edit)
    if errors:
        for error in errors:
            flash(error, "error")
        return render_ticket_form(resource, record_id, request.form, is_edit, 400)

    try:
        with get_db().transaction():
            with get_db().cursor() as cursor:
                if is_edit:
                    cursor.execute(
                        "SELECT ticket_id FROM ticket WHERE ticket_id = %s",
                        (record_id,),
                    )
                    if cursor.fetchone() is None:
                        abort(404)

                cursor.execute(
                    'SELECT user_id FROM "user" WHERE user_id = %s AND role = %s',
                    (values["user_id"], "customer"),
                )
                if cursor.fetchone() is None:
                    flash("Choose a valid customer account.", "error")
                    return render_ticket_form(
                        resource, record_id, request.form, is_edit, 400
                    )

                cursor.execute(
                    "SELECT concert_date FROM concert WHERE concert_id = %s",
                    (values["concert_id"],),
                )
                concert = cursor.fetchone()
                if concert is None or concert["concert_date"] < date.today():
                    flash("Choose an upcoming concert.", "error")
                    return render_ticket_form(
                        resource, record_id, request.form, is_edit, 400
                    )

                if not is_edit:
                    cursor.execute(
                        "SELECT purchase_ticket(%s, %s, %s)",
                        (
                            values["user_id"],
                            values["concert_id"],
                            values["quantity"],
                        ),
                    )
                else:
                    cursor.execute(
                        "UPDATE ticket SET user_id = %s, concert_id = %s, quantity = %s "
                        "WHERE ticket_id = %s",
                        (
                            values["user_id"],
                            values["concert_id"],
                            values["quantity"],
                            record_id,
                        ),
                    )
    except psycopg.IntegrityError:
        app.logger.exception("Could not save ticket record")
        flash("Could not save this ticket. Check the customer and concert.", "error")
        return render_ticket_form(resource, record_id, request.form, is_edit, 409)

    flash(f"Ticket {'updated' if is_edit else 'created'}.", "success")
    return redirect(url_for("resource_list", name=resource["slug"]))


def write_resource(resource, record_id=None):
    if resource["table"] == "ticket":
        return write_ticket_resource(resource, record_id)
    is_edit = record_id is not None
    values, errors = parse_resource_form(resource, is_edit)
    if errors:
        for error in errors:
            flash(error, "error")
        return render_template(
            "resource_form.html",
            resource=resource,
            record_id=record_id,
            values=request.form,
            choices=resource_choices(resource),
            is_edit=is_edit,
        ), 400
    if not values:
        flash("No changes were provided.", "error")
        return redirect(
            url_for("edit_resource", name=resource["slug"], record_id=record_id)
            if is_edit
            else url_for("new_resource", name=resource["slug"])
        )
    names = list(values)
    table = sql.Identifier(resource["table"])
    try:
        with get_db().transaction():
            with get_db().cursor() as cursor:
                if is_edit:
                    assignments = sql.SQL(", ").join(
                        sql.SQL("{} = %s").format(sql.Identifier(name)) for name in names
                    )
                    cursor.execute(
                        sql.SQL("UPDATE {} SET {} WHERE {} = %s").format(
                            table,
                            assignments,
                            sql.Identifier(f'{resource["table"]}_id'),
                        ),
                        (*[values[name] for name in names], record_id),
                    )
                else:
                    columns = sql.SQL(", ").join(sql.Identifier(name) for name in names)
                    placeholders = sql.SQL(", ").join(sql.Placeholder() for _ in names)
                    cursor.execute(
                        sql.SQL("INSERT INTO {} ({}) VALUES ({})").format(
                            table, columns, placeholders
                        ),
                        tuple(values[name] for name in names),
                    )
    except psycopg.IntegrityError:
        app.logger.exception("Could not save %s record", resource["singular"])
        flash(
            "Could not save this record. Check for duplicate values and valid related records.",
            "error",
        )
        return render_template(
            "resource_form.html",
            resource=resource,
            record_id=record_id,
            values=request.form,
            choices=resource_choices(resource),
            is_edit=is_edit,
        ), 409
    flash(f'{resource["singular"].title()} {"updated" if is_edit else "created"}.', "success")
    return redirect(url_for("resource_list", name=resource["slug"]))


@app.route("/")
def index():
    if current_user.is_authenticated:
        return redirect(url_for("dashboard"))
    return redirect(url_for("login"))


@app.get("/health")
def health():
    with get_db().cursor() as cursor:
        cursor.execute("SELECT 1")
        cursor.fetchone()
    return {"status": "ok"}


@app.route("/login", methods=("GET", "POST"))
def login():
    if current_user.is_authenticated:
        return redirect(url_for("dashboard"))
    if request.method == "POST":
        email = request.form.get("email", "").strip().lower()
        password = request.form.get("password", "")
        with get_db().cursor() as cursor:
            cursor.execute(
                'SELECT user_id, full_name, email, password_hash, role FROM "user" '
                "WHERE lower(email) = %s",
                (email,),
            )
            row = cursor.fetchone()
        if row and check_password_hash(row["password_hash"], password):
            login_user(User(row["user_id"], row["full_name"], row["email"], row["role"]))
            flash(f"Welcome back, {row['full_name'].split()[0]}.", "success")
            return redirect(url_for("dashboard"))
        flash("Email or password is incorrect.", "error")
    return render_template("login.html")


@app.route("/register", methods=("GET", "POST"))
def register():
    if current_user.is_authenticated:
        return redirect(url_for("dashboard"))
    if request.method == "POST":
        full_name = request.form.get("full_name", "").strip()
        email = request.form.get("email", "").strip().lower()
        password = request.form.get("password", "")
        password_confirmation = request.form.get("password_confirmation", "")
        errors = []
        if not full_name:
            errors.append("Full name is required.")
        if not re.fullmatch(r"[^@\s]+@[^@\s]+\.[^@\s]+", email):
            errors.append("Enter a valid email address.")
        if len(password) < 12:
            errors.append("Password must be at least 12 characters.")
        if password != password_confirmation:
            errors.append("Passwords do not match.")
        for error in errors:
            flash(error, "error")
        if errors:
            return render_template("register.html"), 400
        try:
            with get_db().transaction():
                with get_db().cursor() as cursor:
                    cursor.execute(
                        "SELECT register_user(%s, %s, %s)",
                        (full_name, email, generate_password_hash(password)),
                    )
                    user_id = cursor.fetchone()["register_user"]
        except psycopg.errors.UniqueViolation:
            flash("An account with that email already exists.", "error")
            return render_template("register.html"), 409
        except psycopg.Error:
            app.logger.exception("Customer registration failed for %s", email)
            flash("Your account could not be created. Please try again.", "error")
            return render_template("register.html"), 503
        login_user(User(user_id, full_name, email, "customer"))
        flash("Your Appollon account is ready.", "success")
        return redirect(url_for("dashboard"))
    return render_template("register.html")


@app.post("/logout")
@login_required
def logout():
    logout_user()
    flash("You have been signed out.", "info")
    return redirect(url_for("login"))


@app.route("/dashboard")
@login_required
def dashboard():
    if current_user.role == "customer":
        with get_db().cursor() as cursor:
            cursor.execute(
                """
                SELECT COUNT(*) AS ticket_count,
                       COALESCE(SUM(total_price), 0) AS revenue
                FROM ticket WHERE user_id = %s
                """,
                (current_user.id,),
            )
            stats = cursor.fetchone()
            cursor.execute(
                """
                SELECT c.title, c.concert_date, c.start_time, a.name AS artist_name,
                       v.name AS venue_name, c.ticket_price, c.available_tickets
                FROM concert c
                JOIN artist a ON a.artist_id = c.artist_id
                JOIN venue v ON v.venue_id = c.venue_id
                WHERE c.concert_date >= CURRENT_DATE
                ORDER BY c.concert_date, c.start_time LIMIT 8
                """
            )
            upcoming = cursor.fetchall()
        cards = (
            {"label": "My tickets", "value": stats["ticket_count"], "icon": "ticket"},
            {"label": "My spend", "value": f"${stats['revenue']:,.2f}", "icon": "money"},
            {"label": "Upcoming shows", "value": len(upcoming), "icon": "calendar"},
        )
    else:
        with get_db().cursor() as cursor:
            cursor.execute(
                """
                SELECT (SELECT COUNT(*) FROM concert WHERE concert_date >= CURRENT_DATE)
                           AS upcoming_concerts,
                       (SELECT COUNT(*) FROM ticket) AS tickets_sold,
                       (SELECT COALESCE(SUM(total_price), 0) FROM ticket) AS revenue,
                       (SELECT COUNT(*) FROM festival) AS festivals
                """
            )
            stats = cursor.fetchone()
            cursor.execute(
                """
                SELECT c.title, c.concert_date, c.start_time, a.name AS artist_name,
                       v.name AS venue_name, c.ticket_price, c.available_tickets
                FROM concert c
                JOIN artist a ON a.artist_id = c.artist_id
                JOIN venue v ON v.venue_id = c.venue_id
                WHERE c.concert_date >= CURRENT_DATE
                ORDER BY c.concert_date, c.start_time LIMIT 8
                """
            )
            upcoming = cursor.fetchall()
        cards = (
            {
                "label": "Upcoming concerts",
                "value": stats["upcoming_concerts"],
                "icon": "calendar",
            },
            {"label": "Tickets sold", "value": stats["tickets_sold"], "icon": "ticket"},
            {"label": "Ticket revenue", "value": f"${stats['revenue']:,.2f}", "icon": "money"},
            {"label": "Festivals", "value": stats["festivals"], "icon": "sparkle"},
        )
    return render_template("dashboard.html", cards=cards, upcoming=upcoming)


@app.route("/manage/<name>")
@login_required
def resource_list(name):
    resource = resource_for(name)
    rows = fetch_resource_rows(name)
    can_manage = current_user.role in ("admin", "employee")
    can_manage_users = current_user.role == "admin" and name == "users"
    can_delete = current_user.role in ("admin", "employee") and name == "tickets"
    return render_template(
        "resource_list.html",
        resource=resource,
        rows=rows,
        can_manage=can_manage,
        can_manage_users=can_manage_users,
        can_delete=can_delete,
        resources=RESOURCES,
    )


@app.route("/manage/<name>/new", methods=("GET", "POST"))
@login_required
def new_resource(name):
    resource = resource_for(name)
    if current_user.role not in resource["manage_roles"]:
        abort(403)
    if request.method == "POST":
        return write_resource(resource)
    return render_template(
        "resource_form.html",
        resource=resource,
        record_id=None,
        values={},
        choices=resource_choices(resource),
        is_edit=False,
    )


@app.route("/manage/<name>/<int:record_id>/edit", methods=("GET", "POST"))
@login_required
def edit_resource(name, record_id):
    resource = resource_for(name)
    if current_user.role not in resource["manage_roles"]:
        abort(403)
    row = get_resource_id(resource, record_id)
    if request.method == "POST":
        return write_resource(resource, record_id)
    return render_template(
        "resource_form.html",
        resource=resource,
        record_id=record_id,
        values=row,
        choices=resource_choices(resource),
        is_edit=True,
    )


@app.post("/manage/<name>/<int:record_id>/delete")
@login_required
def delete_resource(name, record_id):
    resource = resource_for(name)
    allowed = current_user.role in resource["manage_roles"]
    if not allowed:
        abort(403)
    table = sql.Identifier(resource["table"])
    id_column = sql.Identifier(f'{resource["table"]}_id')
    try:
        with get_db().transaction():
            with get_db().cursor() as cursor:
                if name == "tickets":
                    cursor.execute(
                        "DELETE FROM ticket WHERE ticket_id = %s "
                        "RETURNING ticket_id",
                        (record_id,),
                    )
                    deleted = cursor.fetchone()
                    if deleted is None:
                        abort(404)
                else:
                    if name == "users" and str(record_id) == current_user.id:
                        flash("You cannot delete the account you are currently using.", "error")
                        return redirect(url_for("resource_list", name=name))
                    cursor.execute(
                        sql.SQL("DELETE FROM {} WHERE {} = %s").format(table, id_column),
                        (record_id,),
                    )
                    if cursor.rowcount == 0:
                        abort(404)
    except psycopg.IntegrityError:
        app.logger.exception("Could not delete %s record %s", name, record_id)
        flash("This record is still linked to other records and cannot be deleted.", "error")
        return redirect(url_for("resource_list", name=name))
    flash(f'{resource["singular"].title()} deleted.', "success")
    return redirect(url_for("resource_list", name=name))


@app.route("/tickets/buy", methods=("GET", "POST"))
@roles_required("customer")
def buy_ticket():
    if request.method == "POST":
        concert_id = request.form.get("concert_id", type=int)
        quantity = request.form.get("quantity", type=int)
        if not concert_id or not quantity or quantity < 1:
            flash("Choose a concert and enter a quantity of at least one.", "error")
            return redirect(url_for("buy_ticket"))
        try:
            with get_db().transaction():
                with get_db().cursor() as cursor:
                    cursor.execute(
                        "SELECT purchase_ticket(%s, %s, %s)",
                        (current_user.id, concert_id, quantity),
                    )
        except psycopg.Error:
            app.logger.exception("Ticket purchase failed for user %s", current_user.id)
            flash(
                "The purchase could not be completed. The concert may be sold out or unavailable.",
                "error",
            )
            return redirect(url_for("buy_ticket"))
        flash("Your tickets have been purchased.", "success")
        return redirect(url_for("resource_list", name="tickets"))
    with get_db().cursor() as cursor:
        cursor.execute(
            """
            SELECT c.concert_id, c.title, c.concert_date, c.start_time, c.ticket_price,
                   c.available_tickets, a.name AS artist_name, v.name AS venue_name
            FROM concert c
            JOIN artist a ON a.artist_id = c.artist_id
            JOIN venue v ON v.venue_id = c.venue_id
            WHERE c.concert_date >= CURRENT_DATE AND c.available_tickets > 0
            ORDER BY c.concert_date, c.start_time
            """
        )
        concerts = cursor.fetchall()
    return render_template("buy_ticket.html", concerts=concerts)


@app.route("/reports")
@roles_required("admin", "employee")
def reports():
    results = []
    with get_db().cursor() as cursor:
        for report in REPORT_QUERIES:
            cursor.execute(report["query"])
            rows = cursor.fetchall()
            results.append(
                {
                    **report,
                    "columns": list(rows[0].keys()) if rows else [],
                    "rows": rows,
                }
            )
    return render_template("reports.html", reports=results)


@app.cli.command("create-admin")
def create_admin():
    """Create the initial admin account after the database schema is loaded."""
    full_name = input("Full name: ").strip()
    email = input("Email: ").strip().lower()
    password = getpass("Password: ")
    if not full_name or not email or len(password) < 12:
        raise SystemExit("Name and email are required; password must be at least 12 characters.")
    with get_db().transaction():
        with get_db().cursor() as cursor:
            cursor.execute(
                """
                INSERT INTO "user" (full_name, email, password_hash, role)
                VALUES (%s, %s, %s, 'admin')
                """,
                (full_name, email, generate_password_hash(password)),
            )
    print(f"Admin account created for {email}.")


@app.errorhandler(psycopg.OperationalError)
def handle_database_connection_error(error):
    app.logger.error(
        "Database connection failed",
        exc_info=(type(error), error, error.__traceback__),
    )
    return render_template("error.html", code=503, message="The database is temporarily unavailable."), 503


@app.errorhandler(403)
def forbidden(_error):
    return render_template("error.html", code=403, message="You do not have permission to view this page."), 403


@app.errorhandler(404)
def not_found(_error):
    return render_template("error.html", code=404, message="We could not find that page."), 404


if __name__ == "__main__":
    app.run(debug=os.environ.get("FLASK_DEBUG") == "1")
