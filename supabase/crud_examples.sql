-- Appollon: example INSERT, UPDATE, DELETE statements for each table.
-- Run after the schema and routines/triggers migrations have been installed.
-- The transaction is rolled back at the end so examples do not persist.
-- Update/delete examples target only rows created in this transaction.

BEGIN;

-- 1. user
INSERT INTO "user" (full_name, email, password_hash, role)
VALUES ('CRUD Example Customer', 'crud-example@example.test', 'test-only-hash', 'customer');
UPDATE "user" SET full_name = 'CRUD Example Customer Updated'
WHERE email = 'crud-example@example.test';
DELETE FROM "user" WHERE email = 'crud-example@example.test';

-- 2. artist
INSERT INTO artist (name, genre, country, contact_email)
VALUES ('CRUD Example Artist', 'Jazz', 'Example', 'artist@example.test');
UPDATE artist SET genre = 'Jazz Fusion'
WHERE name = 'CRUD Example Artist';
DELETE FROM artist WHERE name = 'CRUD Example Artist';

-- 3. venue
INSERT INTO venue (name, city, address, capacity)
VALUES ('CRUD Example Venue', 'Example City', '1 Sample Road', 100);
UPDATE venue SET capacity = 120
WHERE name = 'CRUD Example Venue' AND city = 'Example City';
DELETE FROM venue
WHERE name = 'CRUD Example Venue' AND city = 'Example City';

-- 4. festival
-- Uses an existing venue; the seed data contains The Observatory in Nicosia.
INSERT INTO festival (name, start_date, end_date, venue_id)
SELECT 'CRUD Example Festival', DATE '2027-11-01', DATE '2027-11-02', venue_id
FROM venue WHERE name = 'The Observatory' AND city = 'Nicosia';
UPDATE festival SET end_date = DATE '2027-11-03'
WHERE name = 'CRUD Example Festival';
DELETE FROM festival WHERE name = 'CRUD Example Festival';

-- 5. concert
-- Uses an existing artist and venue from the supplied seed data.
INSERT INTO concert (
    title, concert_date, start_time, ticket_price, available_tickets,
    artist_id, venue_id, festival_id
)
SELECT 'CRUD Example Concert', DATE '2027-11-01', TIME '18:00', 20.00,
       venue.capacity, artist.artist_id, venue.venue_id, NULL
FROM artist
CROSS JOIN venue
WHERE artist.name = 'The Northern Lights'
  AND venue.name = 'The Observatory'
  AND venue.city = 'Nicosia';
UPDATE concert SET ticket_price = 22.00
WHERE title = 'CRUD Example Concert';
DELETE FROM concert WHERE title = 'CRUD Example Concert';

-- 6. ticket
-- Uses an existing customer and concert from the supplied seed data.
-- The trigger calculates total_price and updates concert inventory.
INSERT INTO ticket (user_id, concert_id, quantity, status)
SELECT u.user_id, c.concert_id, 1, 'paid'
FROM "user" AS u
CROSS JOIN concert AS c
WHERE u.email = 'avery@example.demo'
  AND c.title = 'Northern Lights: Winter Set';
UPDATE ticket SET status = 'refunded'
WHERE user_id = (SELECT user_id FROM "user" WHERE email = 'avery@example.demo')
  AND concert_id = (SELECT concert_id FROM concert WHERE title = 'Northern Lights: Winter Set')
  AND status = 'paid'
  AND purchase_date >= transaction_timestamp();
DELETE FROM ticket
WHERE user_id = (SELECT user_id FROM "user" WHERE email = 'avery@example.demo')
  AND concert_id = (SELECT concert_id FROM concert WHERE title = 'Northern Lights: Winter Set')
  AND purchase_date >= transaction_timestamp();

ROLLBACK;

