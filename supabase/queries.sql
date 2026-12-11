-- Q1: Customers ranked by total money spent.
SELECT u.user_id, u.full_name, u.email, SUM(t.total_price) AS money_spent
FROM "user" AS u
JOIN ticket AS t ON t.user_id = u.user_id
WHERE u.role = 'customer' AND t.status = 'paid'
GROUP BY u.user_id, u.full_name, u.email
ORDER BY money_spent DESC
LIMIT 10;

-- Q2: Artists ranked by number of concerts.
SELECT a.artist_id, a.name, COUNT(c.concert_id) AS concert_count
FROM artist AS a
LEFT JOIN concert AS c ON c.artist_id = a.artist_id
GROUP BY a.artist_id, a.name
ORDER BY concert_count DESC, a.name;

-- Q3: Venues whose capacity is above the average venue capacity.
SELECT venue_id, name, city, capacity
FROM venue
WHERE capacity > (SELECT AVG(capacity) FROM venue)
ORDER BY capacity DESC;

-- Q4: Ticket revenue and tickets sold per festival.
SELECT f.festival_id, f.name,
       COUNT(t.ticket_id) AS ticket_orders,
       COALESCE(SUM(t.quantity) FILTER (WHERE t.status = 'paid'), 0) AS tickets_sold
       COALESCE(SUM(t.total_price) FILTER (WHERE t.status = 'paid'), 0) AS revenue
FROM festival AS f
LEFT JOIN concert AS c ON c.festival_id = f.festival_id
LEFT JOIN ticket AS t ON t.concert_id = c.concert_id
GROUP BY f.festival_id, f.name
ORDER BY revenue DESC, f.name;

-- Q5: Upcoming concerts in the next 30 days, including artist and venue.
SELECT c.concert_id, c.title, c.concert_date, c.start_time,
       a.name AS artist, v.name AS venue, v.city, c.ticket_price,
       c.available_tickets
FROM concert AS c
JOIN artist AS a ON a.artist_id = c.artist_id
JOIN venue AS v ON v.venue_id = c.venue_id
WHERE c.concert_date BETWEEN CURRENT_DATE AND CURRENT_DATE + 30
ORDER BY c.concert_date, c.start_time;

-- Q6: Ticket orders, quantities and paid revenue per concert.
SELECT c.concert_id, c.title, c.concert_date, v.name AS venue,
       COUNT(t.ticket_id) AS ticket_orders,
       COALESCE(SUM(t.quantity) FILTER (WHERE t.status = 'paid'), 0) AS tickets_sold,
       COALESCE(SUM(t.total_price) FILTER (WHERE t.status = 'paid'), 0) AS revenue
FROM concert AS c
JOIN venue AS v ON v.venue_id = c.venue_id
LEFT JOIN ticket AS t ON t.concert_id = c.concert_id
GROUP BY c.concert_id, c.title, c.concert_date, v.name
ORDER BY revenue DESC, c.concert_date;

-- Q7: Concerts that have sold less than 50% of their venue capacity.
SELECT c.concert_id, c.title, c.concert_date, v.name AS venue,
       v.capacity,
       COALESCE(SUM(t.quantity) FILTER (WHERE t.status = 'paid'), 0) AS tickets_sold,
       round(
           100.0 * COALESCE(SUM(t.quantity) FILTER (WHERE t.status = 'paid'), 0)
           / NULLIF(v.capacity, 0),
           1
       ) AS capacity_sold_percent
FROM concert AS c
JOIN venue AS v ON v.venue_id = c.venue_id
LEFT JOIN ticket AS t ON t.concert_id = c.concert_id
GROUP BY c.concert_id, c.title, c.concert_date, v.name, v.capacity
HAVING COALESCE(SUM(t.quantity) FILTER (WHERE t.status = 'paid'), 0) < v.capacity * 0.5
ORDER BY capacity_sold_percent, c.concert_date;
