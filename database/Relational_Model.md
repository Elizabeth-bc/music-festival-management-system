

# Appollon relational model

This model documents the six-table Supabase PostgreSQL design already reflected in the supplied schema, Flask app, and routines. It adopts these decisions: each festival has one required main venue; a concert may be standalone or belong to one festival; only paid tickets count as sold tickets and revenue; cancelled/refunded ticket rows remain for history and release ticket inventory.

## ER diagram

<img width="1388" height="2790" alt="mermaid-diagram" src="https://github.com/user-attachments/assets/38068454-55fa-40d5-a95a-1f29db1d3662" />

```mermaid
erDiagram
    VENUE ||--o{ FESTIVAL : hosts
    VENUE ||--o{ CONCERT : hosts
    ARTIST ||--o{ CONCERT : performs
    FESTIVAL o|--o{ CONCERT : contains
    USER ||--o{ TICKET : purchases
    CONCERT ||--o{ TICKET : has

    USER {
        bigint user_id PK
        text full_name
        text email UK
        text password_hash
        text role
        timestamptz created_at
    }
    ARTIST {
        bigint artist_id PK
        text name UK
        text genre
        text country
        text contact_email
    }
    VENUE {
        bigint venue_id PK
        text name
        text city
        text address
        integer capacity
    }
    FESTIVAL {
        bigint festival_id PK
        text name UK
        date start_date
        date end_date
        bigint venue_id FK
    }
    CONCERT {
        bigint concert_id PK
        text title
        date concert_date
        time start_time
        numeric ticket_price
        integer available_tickets
        bigint artist_id FK
        bigint venue_id FK
        bigint festival_id FK "nullable"
    }
    TICKET {
        bigint ticket_id PK
        bigint user_id FK
        bigint concert_id FK
        integer quantity
        numeric total_price
        timestamptz purchase_date
        text status
    }
```

`USER ||--o{ TICKET` means one user can have zero or many ticket orders, while each ticket order belongs to exactly one user. The same interpretation applies to concert/ticket, artist/concert, venue/concert, venue/festival, and festival/concert. A concert's nullable `festival_id` allows a standalone concert. The schema's unique venue/date/time rule prevents two concerts from occupying the same venue at the same time.

## Tables, keys, and constraints

### `user`

- **Primary key:** `user_id` (generated identity, `BIGINT`).
- **Attributes:** `full_name TEXT NOT NULL`; `email TEXT NOT NULL`; `password_hash TEXT NOT NULL`; `role TEXT NOT NULL DEFAULT 'customer'`; `created_at TIMESTAMPTZ NOT NULL DEFAULT now()`.
- **Rules:** full name cannot be blank after trimming; role is `admin`, `employee`, or `customer`; email is unique case-insensitively via a unique index on `lower(email)`.
- Passwords are stored as Werkzeug password hashes, never plaintext.

### `artist`

- **Primary key:** `artist_id` (generated identity, `BIGINT`).
- **Attributes:** `name TEXT NOT NULL`; nullable `genre TEXT`, `country TEXT`, `contact_email TEXT`.
- **Rules:** name cannot be blank and is unique.
- An artist can perform at zero or many concerts; each concert references exactly one artist.

### `venue`

- **Primary key:** `venue_id` (generated identity, `BIGINT`).
- **Attributes:** `name TEXT NOT NULL`; `city TEXT NOT NULL`; nullable `address TEXT`; `capacity INTEGER NOT NULL`.
- **Rules:** name and city cannot be blank; capacity must be greater than zero; `(name, city)` is unique.
- A venue may host zero or many festivals and concerts. Each festival and concert has exactly one venue.

### `festival`

- **Primary key:** `festival_id` (generated identity, `BIGINT`).
- **Attributes:** `name TEXT NOT NULL`; `start_date DATE NOT NULL`; `end_date DATE NOT NULL`; `venue_id BIGINT NOT NULL`.
- **Foreign key:** `venue_id` references `venue(venue_id)`, with deletion restricted.
- **Rules:** name cannot be blank and is unique; `end_date >= start_date`.
- A festival has one main venue and may contain zero or many concerts. A concert may reference zero or one festival.

### `concert`

- **Primary key:** `concert_id` (generated identity, `BIGINT`).
- **Attributes:** `title TEXT NOT NULL`; `concert_date DATE NOT NULL`; `start_time TIME NOT NULL`; `ticket_price NUMERIC(10,2) NOT NULL`; `available_tickets INTEGER NOT NULL`; `artist_id BIGINT NOT NULL`; `venue_id BIGINT NOT NULL`; nullable `festival_id BIGINT`.
- **Foreign keys:** `artist_id` references `artist(artist_id)` and `venue_id` references `venue(venue_id)`, both with deletion restricted; `festival_id` references `festival(festival_id)` with deletion setting it to `NULL`.
- **Rules:** title cannot be blank; ticket price and available tickets must be nonnegative; `(venue_id, concert_date, start_time)` is unique; a trigger prevents available tickets exceeding venue capacity.
- An artist and venue are required for each concert. Festival membership is optional.

### `ticket`

- **Primary key:** `ticket_id` (generated identity, `BIGINT`).
- **Attributes:** `user_id BIGINT NOT NULL`; `concert_id BIGINT NOT NULL`; `quantity INTEGER NOT NULL`; `total_price NUMERIC(12,2) NOT NULL DEFAULT 0`; `purchase_date TIMESTAMPTZ NOT NULL DEFAULT now()`; `status TEXT NOT NULL DEFAULT 'paid'`.
- **Foreign keys:** `user_id` references `user(user_id)` and `concert_id` references `concert(concert_id)`, both with deletion restricted.
- **Rules:** quantity must be greater than zero; total price must be nonnegative; status is `paid`, `cancelled`, or `refunded`.
- The ticket trigger calculates the price and updates concert inventory. Cancelled/refunded records remain for history; only `paid` tickets count as sales, revenue, or occupied capacity.

## Relationship summary

| Parent | Child | Cardinality | Implementation |
|---|---|---|---|
| `venue` | `festival` | One venue to zero or many festivals; each festival has one venue | `festival.venue_id NOT NULL` FK |
| `venue` | `concert` | One venue to zero or many concerts; each concert has one venue | `concert.venue_id NOT NULL` FK |
| `artist` | `concert` | One artist to zero or many concerts; each concert has one artist | `concert.artist_id NOT NULL` FK |
| `festival` | `concert` | One festival to zero or many concerts; each concert has zero or one festival | Nullable `concert.festival_id` FK |
| `user` | `ticket` | One user to zero or many ticket orders; each order has one user | `ticket.user_id NOT NULL` FK |
| `concert` | `ticket` | One concert to zero or many ticket orders; each order is for one concert | `ticket.concert_id NOT NULL` FK |

## Differences from the supplied ERD image

The supplied image is a useful draft, but it should be updated before submission so it matches the implemented schema:

- Use singular lowercase table names (`user`, `artist`, `venue`, `festival`, `concert`, `ticket`) to match SQL naming.
- `venue` uses `name`, `city`, and `address`; the schema does not define `venue_name`, `location`, or `contact_number`.
- `festival` has `name`, `start_date`, `end_date`, and `venue_id`; it does not currently define `description`.
- `concert` uses `title`, `concert_date`, and `start_time`; `festival_id` is nullable. The schema has no `concert_name` or `starts_at` field.
- `ticket` has `total_price` and `status`; the schema does not define a separate `unit_price` or `total_amount` field. Unit price is obtained from the related concert.
- Remove the direct venue-to-artist relationship: the schema links artists and venues through concerts.
- A concert belongs to at most one festival in this design. If it must belong to multiple festivals, a linking table would be needed, which is outside the current six-table plan.

## Implementation note

The SQL implementation is PostgreSQL with PL/pgSQL on Supabase. Confirm that the instructor accepts PostgreSQL/PLpgSQL equivalents for an assignment that names Oracle PL/SQL. The DDL file in this deliverable defines the tables and constraints; routines and triggers belong in the separate routines migration.
