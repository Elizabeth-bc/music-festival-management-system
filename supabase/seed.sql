-- OPTIONAL DEMO DATA. All demo accounts use the password AppollonDemo2026!.
-- Do not load these accounts into a production database.
BEGIN;

INSERT INTO "user" (full_name, email, password_hash, role)
VALUES
    ('Alex Admin', 'admin@appollon.demo', 'scrypt:32768:8:1$cMzYhgXDjFI3WjPw$26173f9c764de4ee1035f2298f91b015ccc258ae2cf0fa70712314451270b5b548cdd4fd53cbb88ba32e719706d7c5b51231cafcc4c0b02e1a989754113e22d3', 'admin'),
    ('Erin Events', 'employee@appollon.demo', 'scrypt:32768:8:1$cMzYhgXDjFI3WjPw$26173f9c764de4ee1035f2298f91b015ccc258ae2cf0fa70712314451270b5b548cdd4fd53cbb88ba32e719706d7c5b51231cafcc4c0b02e1a989754113e22d3', 'employee'),
    ('Avery Stone', 'avery@example.demo', 'scrypt:32768:8:1$cMzYhgXDjFI3WjPw$26173f9c764de4ee1035f2298f91b015ccc258ae2cf0fa70712314451270b5b548cdd4fd53cbb88ba32e719706d7c5b51231cafcc4c0b02e1a989754113e22d3', 'customer'),
    ('Jordan Lee', 'jordan@example.demo', 'scrypt:32768:8:1$cMzYhgXDjFI3WjPw$26173f9c764de4ee1035f2298f91b015ccc258ae2cf0fa70712314451270b5b548cdd4fd53cbb88ba32e719706d7c5b51231cafcc4c0b02e1a989754113e22d3', 'customer'),
    ('Morgan Cruz', 'morgan@example.demo', 'scrypt:32768:8:1$cMzYhgXDjFI3WjPw$26173f9c764de4ee1035f2298f91b015ccc258ae2cf0fa70712314451270b5b548cdd4fd53cbb88ba32e719706d7c5b51231cafcc4c0b02e1a989754113e22d3', 'customer'),
    ('Taylor Kim', 'taylor@example.demo', 'scrypt:32768:8:1$cMzYhgXDjFI3WjPw$26173f9c764de4ee1035f2298f91b015ccc258ae2cf0fa70712314451270b5b548cdd4fd53cbb88ba32e719706d7c5b51231cafcc4c0b02e1a989754113e22d3', 'customer'),
    ('Riley Patel', 'riley@example.demo', 'scrypt:32768:8:1$cMzYhgXDjFI3WjPw$26173f9c764de4ee1035f2298f91b015ccc258ae2cf0fa70712314451270b5b548cdd4fd53cbb88ba32e719706d7c5b51231cafcc4c0b02e1a989754113e22d3', 'customer'),
    ('Casey Brooks', 'casey@example.demo', 'scrypt:32768:8:1$cMzYhgXDjFI3WjPw$26173f9c764de4ee1035f2298f91b015ccc258ae2cf0fa70712314451270b5b548cdd4fd53cbb88ba32e719706d7c5b51231cafcc4c0b02e1a989754113e22d3', 'customer'),
    ('Sam Rivera', 'sam@example.demo', 'scrypt:32768:8:1$cMzYhgXDjFI3WjPw$26173f9c764de4ee1035f2298f91b015ccc258ae2cf0fa70712314451270b5b548cdd4fd53cbb88ba32e719706d7c5b51231cafcc4c0b02e1a989754113e22d3', 'customer'),
    ('Jamie Park', 'jamie@example.demo', 'scrypt:32768:8:1$cMzYhgXDjFI3WjPw$26173f9c764de4ee1035f2298f91b015ccc258ae2cf0fa70712314451270b5b548cdd4fd53cbb88ba32e719706d7c5b51231cafcc4c0b02e1a989754113e22d3', 'customer')
ON CONFLICT DO NOTHING;

INSERT INTO artist (name, genre, country, contact_email)
VALUES
    ('The Northern Lights', 'Indie Rock', 'United Kingdom', 'booking@northernlights.demo'),
    ('Velvet Echo', 'Alternative', 'United States', 'booking@velvetecho.demo'),
    ('Mira Sol', 'Pop', 'Spain', 'booking@mirasol.demo'),
    ('Neon Harbour', 'Electronic', 'Canada', 'booking@neonharbour.demo'),
    ('Atlas Bloom', 'Indie Folk', 'Ireland', 'booking@atlasbloom.demo'),
    ('Static Hearts', 'Punk Rock', 'Australia', 'booking@statichearts.demo'),
    ('Luna Avenue', 'R&B', 'France', 'booking@lunaavenue.demo'),
    ('Golden Hour Club', 'Disco', 'Italy', 'booking@goldenhour.demo'),
    ('Paper Satellites', 'Alternative Pop', 'Japan', 'booking@papersatellites.demo'),
    ('Midnight Garden', 'Jazz Fusion', 'Netherlands', 'booking@midnightgarden.demo')
ON CONFLICT (name) DO NOTHING;

INSERT INTO venue (name, city, address, capacity)
VALUES
    ('The Observatory', 'Nicosia', '12 Star Street', 1800),
    ('Harbour Hall', 'Limassol', '8 Marina Road', 2400),
    ('Garden Stage', 'Larnaca', '41 Palm Avenue', 1200),
    ('The Foundry', 'Nicosia', '5 Industrial Lane', 950),
    ('Sunset Amphitheatre', 'Paphos', '1 Coastline Drive', 4200),
    ('Warehouse 22', 'Limassol', '22 Port Road', 1500),
    ('Old Town Square', 'Nicosia', 'Old Town Centre', 3200),
    ('Seaview Pavilion', 'Larnaca', '76 Beach Road', 2100),
    ('The Lantern Room', 'Paphos', '9 Cedar Walk', 700),
    ('Moonrise Arena', 'Limassol', '3 Horizon Way', 6000)
ON CONFLICT (name, city) DO NOTHING;

INSERT INTO festival (name, start_date, end_date, venue_id)
SELECT v.name, v.start_date, v.end_date, venue.venue_id
FROM (VALUES
    ('Winter Sound', DATE '2027-01-15', DATE '2027-01-17', 'The Observatory', 'Nicosia'),
    ('Coastline Sessions', DATE '2027-02-05', DATE '2027-02-07', 'Harbour Hall', 'Limassol'),
    ('Garden Frequencies', DATE '2027-03-12', DATE '2027-03-14', 'Garden Stage', 'Larnaca'),
    ('Foundry Nights', DATE '2027-04-09', DATE '2027-04-11', 'The Foundry', 'Nicosia'),
    ('Paphos Open Air', DATE '2027-05-21', DATE '2027-05-23', 'Sunset Amphitheatre', 'Paphos'),
    ('Portside Pulse', DATE '2027-06-11', DATE '2027-06-13', 'Warehouse 22', 'Limassol'),
    ('Old Town Live', DATE '2027-07-02', DATE '2027-07-04', 'Old Town Square', 'Nicosia'),
    ('Blue Horizon', DATE '2027-08-13', DATE '2027-08-15', 'Seaview Pavilion', 'Larnaca'),
    ('Lantern Sessions', DATE '2027-09-10', DATE '2027-09-12', 'The Lantern Room', 'Paphos'),
    ('Moonrise Festival', DATE '2027-10-01', DATE '2027-10-03', 'Moonrise Arena', 'Limassol')
) AS v(name, start_date, end_date, venue_name, city)
JOIN venue ON venue.name = v.venue_name AND venue.city = v.city
ON CONFLICT (name) DO NOTHING;

INSERT INTO concert (
    title, concert_date, start_time, ticket_price, available_tickets,
    artist_id, venue_id, festival_id
)
SELECT sample.title, sample.concert_date, sample.start_time, sample.ticket_price,
       venue.capacity, artist.artist_id, venue.venue_id, festival.festival_id
FROM (VALUES
    ('Northern Lights: Winter Set', DATE '2027-01-16', TIME '19:30', 34.00::NUMERIC, 'The Observatory', 'Nicosia', 'The Northern Lights', 'Winter Sound'),
    ('Velvet Echo: Afterglow', DATE '2027-02-06', TIME '20:00', 42.00::NUMERIC, 'Harbour Hall', 'Limassol', 'Velvet Echo', 'Coastline Sessions'),
    ('Mira Sol: Bloom Tour', DATE '2027-03-13', TIME '19:00', 38.50::NUMERIC, 'Garden Stage', 'Larnaca', 'Mira Sol', 'Garden Frequencies'),
    ('Neon Harbour: Live Circuit', DATE '2027-04-10', TIME '21:00', 29.00::NUMERIC, 'The Foundry', 'Nicosia', 'Neon Harbour', 'Foundry Nights'),
    ('Atlas Bloom: Open Air', DATE '2027-05-22', TIME '18:30', 46.00::NUMERIC, 'Sunset Amphitheatre', 'Paphos', 'Atlas Bloom', 'Paphos Open Air'),
    ('Static Hearts: All In', DATE '2027-06-12', TIME '20:30', 32.00::NUMERIC, 'Warehouse 22', 'Limassol', 'Static Hearts', 'Portside Pulse'),
    ('Luna Avenue: Summer Lights', DATE '2027-07-03', TIME '19:30', 40.00::NUMERIC, 'Old Town Square', 'Nicosia', 'Luna Avenue', 'Old Town Live'),
    ('Golden Hour Club: Sunset Disco', DATE '2027-08-14', TIME '20:00', 35.00::NUMERIC, 'Seaview Pavilion', 'Larnaca', 'Golden Hour Club', 'Blue Horizon'),
    ('Paper Satellites: Lanterns', DATE '2027-09-11', TIME '19:00', 31.50::NUMERIC, 'The Lantern Room', 'Paphos', 'Paper Satellites', 'Lantern Sessions'),
    ('Midnight Garden: Moonrise', DATE '2027-10-02', TIME '21:00', 49.00::NUMERIC, 'Moonrise Arena', 'Limassol', 'Midnight Garden', 'Moonrise Festival')
) AS sample(title, concert_date, start_time, ticket_price, venue_name, city, artist_name, festival_name)
JOIN artist ON artist.name = sample.artist_name
JOIN venue ON venue.name = sample.venue_name AND venue.city = sample.city
JOIN festival ON festival.name = sample.festival_name
ON CONFLICT (venue_id, concert_date, start_time) DO NOTHING;

INSERT INTO ticket (user_id, concert_id, quantity)
SELECT customer.user_id, concert.concert_id, sample.quantity
FROM (VALUES
    ('avery@example.demo', 'Northern Lights: Winter Set', 2),
    ('jordan@example.demo', 'Northern Lights: Winter Set', 1),
    ('morgan@example.demo', 'Velvet Echo: Afterglow', 2),
    ('taylor@example.demo', 'Mira Sol: Bloom Tour', 1),
    ('riley@example.demo', 'Neon Harbour: Live Circuit', 3),
    ('casey@example.demo', 'Atlas Bloom: Open Air', 2),
    ('sam@example.demo', 'Static Hearts: All In', 1),
    ('jamie@example.demo', 'Luna Avenue: Summer Lights', 2),
    ('avery@example.demo', 'Golden Hour Club: Sunset Disco', 1),
    ('jordan@example.demo', 'Paper Satellites: Lanterns', 2)
) AS sample(email, title, quantity)
JOIN "user" AS customer ON customer.email = sample.email
JOIN concert ON concert.title = sample.title
WHERE NOT EXISTS (
    SELECT 1 FROM ticket
    WHERE ticket.user_id = customer.user_id
      AND ticket.concert_id = concert.concert_id
);

COMMIT;
