BEGIN;

CREATE OR REPLACE FUNCTION register_user(
    p_full_name TEXT,
    p_email TEXT,
    p_password_hash TEXT,
    p_role TEXT DEFAULT 'customer'
)
RETURNS BIGINT
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
DECLARE
    new_user_id BIGINT;
BEGIN
    IF p_full_name IS NULL OR length(trim(p_full_name)) = 0 THEN
        RAISE EXCEPTION 'Full name is required'
            USING ERRCODE = '22023';
    END IF;
    IF p_email IS NULL OR length(trim(p_email)) = 0 THEN
        RAISE EXCEPTION 'Email is required'
            USING ERRCODE = '22023';
    END IF;
    IF p_password_hash IS NULL OR length(p_password_hash) = 0 THEN
        RAISE EXCEPTION 'Password hash is required'
            USING ERRCODE = '22023';
    END IF;
    IF p_role IS NULL OR p_role NOT IN ('admin', 'employee', 'customer') THEN
        RAISE EXCEPTION 'Unsupported user role'
            USING ERRCODE = '22023';
    END IF;

    INSERT INTO "user" (full_name, email, password_hash, role)
    VALUES (trim(p_full_name), lower(trim(p_email)), p_password_hash, p_role)
    RETURNING user_id INTO new_user_id;

    RETURN new_user_id;
EXCEPTION
    WHEN unique_violation THEN
        RAISE EXCEPTION 'An account with that email already exists'
            USING ERRCODE = '23505';
END;
$$;

CREATE OR REPLACE FUNCTION purchase_ticket(
    p_user_id BIGINT,
    p_concert_id BIGINT,
    p_quantity INTEGER
)
RETURNS BIGINT
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
DECLARE
    concert_record concert%ROWTYPE;
    ticket_user_role TEXT;
    new_ticket_id BIGINT;
BEGIN
    IF p_quantity IS NULL OR p_quantity < 1 THEN
        RAISE EXCEPTION 'Ticket quantity must be at least one'
            USING ERRCODE = '22023';
    END IF;

    SELECT role INTO ticket_user_role
    FROM "user"
    WHERE user_id = p_user_id;
    IF NOT FOUND OR ticket_user_role <> 'customer' THEN
        RAISE EXCEPTION 'Tickets can only be issued to customer accounts'
            USING ERRCODE = '22023';
    END IF;

    SELECT * INTO concert_record
    FROM concert
    WHERE concert_id = p_concert_id
    FOR UPDATE;
    IF NOT FOUND OR concert_record.concert_date < CURRENT_DATE THEN
        RAISE EXCEPTION 'Concert is unavailable for purchase'
            USING ERRCODE = 'P0001';
    END IF;
    IF p_quantity > concert_record.available_tickets THEN
        RAISE EXCEPTION 'Only % tickets remain',
            concert_record.available_tickets
            USING ERRCODE = '23514';
    END IF;

    INSERT INTO ticket (user_id, concert_id, quantity)
    VALUES (p_user_id, p_concert_id, p_quantity)
    RETURNING ticket_id INTO new_ticket_id;

    RETURN new_ticket_id;
END;
$$;

CREATE OR REPLACE FUNCTION calculate_festival_revenue(p_festival_id BIGINT)
RETURNS NUMERIC(14, 2)
LANGUAGE sql
STABLE
SET search_path = public, pg_temp
AS $$
    SELECT COALESCE(SUM(t.total_price), 0)::NUMERIC(14, 2)
    FROM ticket AS t
    JOIN concert AS c ON c.concert_id = t.concert_id
    WHERE c.festival_id = p_festival_id
      AND t.status = 'paid'
$$;

CREATE OR REPLACE FUNCTION get_artist_concert_count(p_artist_id BIGINT)
RETURNS BIGINT
LANGUAGE sql
STABLE
SET search_path = public, pg_temp
AS $$
    SELECT COUNT(*)
    FROM concert
    WHERE artist_id = p_artist_id
$$;

CREATE OR REPLACE FUNCTION enforce_unique_concert_schedule()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
BEGIN
    IF EXISTS (
        SELECT 1
        FROM concert AS c
        WHERE c.venue_id = NEW.venue_id
          AND c.concert_date = NEW.concert_date
          AND c.start_time = NEW.start_time
          AND c.concert_id IS DISTINCT FROM NEW.concert_id
    ) THEN
        RAISE EXCEPTION 'A concert is already scheduled at this venue and time'
            USING ERRCODE = '23505';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER concert_schedule_guard
BEFORE INSERT OR UPDATE OF venue_id, concert_date, start_time
ON concert
FOR EACH ROW
EXECUTE FUNCTION enforce_unique_concert_schedule();

CREATE OR REPLACE FUNCTION enforce_concert_capacity()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
DECLARE
    venue_capacity INTEGER;
BEGIN
    SELECT capacity INTO venue_capacity
    FROM venue
    WHERE venue_id = NEW.venue_id;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Venue does not exist'
            USING ERRCODE = '23503';
    END IF;
    IF NEW.available_tickets > venue_capacity THEN
        RAISE EXCEPTION 'Available tickets cannot exceed venue capacity'
            USING ERRCODE = '23514';
    END IF;
    RETURN NEW;
END;
$$;

CREATE TRIGGER concert_capacity_guard
BEFORE INSERT OR UPDATE OF venue_id, available_tickets
ON concert
FOR EACH ROW
EXECUTE FUNCTION enforce_concert_capacity();

CREATE OR REPLACE FUNCTION maintain_ticket_inventory()
RETURNS TRIGGER
LANGUAGE plpgsql
SET search_path = public, pg_temp
AS $$
DECLARE
    stock_available INTEGER;
    current_price NUMERIC(10, 2);
    event_date DATE;
BEGIN
    IF TG_OP = 'INSERT' THEN
        SELECT available_tickets, ticket_price, concert_date
        INTO stock_available, current_price, event_date
        FROM concert
        WHERE concert_id = NEW.concert_id
        FOR UPDATE;
        IF NOT FOUND THEN
            RAISE EXCEPTION 'Concert does not exist'
                USING ERRCODE = '23503';
        END IF;
        IF NEW.status = 'paid' THEN
            IF event_date < CURRENT_DATE THEN
                RAISE EXCEPTION 'Tickets cannot be sold for a past concert'
                    USING ERRCODE = '23514';
            END IF;
            IF NEW.quantity > stock_available THEN
                RAISE EXCEPTION 'Only % tickets remain', stock_available
                    USING ERRCODE = '23514';
            END IF;
            UPDATE concert
            SET available_tickets = available_tickets - NEW.quantity
            WHERE concert_id = NEW.concert_id;
        END IF;
        NEW.total_price := round(current_price * NEW.quantity, 2);
        RETURN NEW;
    ELSIF TG_OP = 'UPDATE' THEN
        IF NEW.concert_id = OLD.concert_id
           AND OLD.status = 'paid'
           AND NEW.status <> 'paid' THEN
            UPDATE concert
            SET available_tickets = available_tickets + OLD.quantity
            WHERE concert_id = OLD.concert_id;
        ELSIF NEW.concert_id = OLD.concert_id
           AND OLD.status <> 'paid'
           AND NEW.status = 'paid' THEN
            SELECT available_tickets, ticket_price, concert_date
            INTO stock_available, current_price, event_date
            FROM concert
            WHERE concert_id = NEW.concert_id
            FOR UPDATE;
            IF NOT FOUND THEN
                RAISE EXCEPTION 'Concert does not exist'
                    USING ERRCODE = '23503';
            END IF;
            IF event_date < CURRENT_DATE THEN
                RAISE EXCEPTION 'Tickets cannot be sold for a past concert'
                    USING ERRCODE = '23514';
            END IF;
            stock_available := stock_available + OLD.quantity;
            IF NEW.quantity > stock_available THEN
                RAISE EXCEPTION 'Only % tickets are available', stock_available
                    USING ERRCODE = '23514';
            END IF;
            UPDATE concert
            SET available_tickets = stock_available - NEW.quantity
            WHERE concert_id = NEW.concert_id;
        ELSIF NEW.concert_id = OLD.concert_id
           AND OLD.status = 'paid'
           AND NEW.status = 'paid' THEN
            SELECT available_tickets, ticket_price, concert_date
            INTO stock_available, current_price, event_date
            FROM concert
            WHERE concert_id = NEW.concert_id
            FOR UPDATE;
            IF NOT FOUND THEN
                RAISE EXCEPTION 'Concert does not exist'
                    USING ERRCODE = '23503';
            END IF;
            stock_available := stock_available + OLD.quantity;
            IF NEW.quantity > stock_available THEN
                RAISE EXCEPTION 'Only % tickets are available', stock_available
                    USING ERRCODE = '23514';
            END IF;
            UPDATE concert
            SET available_tickets = stock_available - NEW.quantity
            WHERE concert_id = NEW.concert_id;
        ELSIF NEW.concert_id <> OLD.concert_id THEN
            PERFORM c.concert_id
            FROM concert AS c
            WHERE c.concert_id IN (OLD.concert_id, NEW.concert_id)
            ORDER BY c.concert_id
            FOR UPDATE;

            IF OLD.status = 'paid' THEN
                UPDATE concert
                SET available_tickets = available_tickets + OLD.quantity
                WHERE concert_id = OLD.concert_id;
            END IF;

            SELECT available_tickets, ticket_price, concert_date
            INTO stock_available, current_price, event_date
            FROM concert
            WHERE concert_id = NEW.concert_id;
            IF NOT FOUND THEN
                RAISE EXCEPTION 'Concert does not exist'
                    USING ERRCODE = '23503';
            END IF;
            IF NEW.status = 'paid' THEN
                IF event_date < CURRENT_DATE THEN
                    RAISE EXCEPTION 'Tickets cannot be sold for a past concert'
                        USING ERRCODE = '23514';
                END IF;
                IF NEW.quantity > stock_available THEN
                    RAISE EXCEPTION 'Only % tickets remain', stock_available
                        USING ERRCODE = '23514';
                END IF;
                UPDATE concert
                SET available_tickets = available_tickets - NEW.quantity
                WHERE concert_id = NEW.concert_id;
            END IF;
        ELSE
            SELECT ticket_price INTO current_price
            FROM concert
            WHERE concert_id = NEW.concert_id;
        END IF;
        IF NEW.status = 'paid' THEN
            NEW.total_price := round(current_price * NEW.quantity, 2);
        END IF;
        RETURN NEW;
    ELSE
        IF OLD.status = 'paid' THEN
            UPDATE concert
            SET available_tickets = available_tickets + OLD.quantity
            WHERE concert_id = OLD.concert_id;
        END IF;
        RETURN OLD;
    END IF;
END;
$$;

CREATE TRIGGER ticket_inventory_guard
BEFORE INSERT OR UPDATE OR DELETE
ON ticket
FOR EACH ROW
EXECUTE FUNCTION maintain_ticket_inventory();

REVOKE ALL ON FUNCTION register_user(TEXT, TEXT, TEXT, TEXT) FROM PUBLIC;
REVOKE ALL ON FUNCTION purchase_ticket(BIGINT, BIGINT, INTEGER) FROM PUBLIC;
REVOKE ALL ON FUNCTION calculate_festival_revenue(BIGINT) FROM PUBLIC;
REVOKE ALL ON FUNCTION get_artist_concert_count(BIGINT) FROM PUBLIC;
REVOKE ALL ON FUNCTION enforce_unique_concert_schedule() FROM PUBLIC;
REVOKE ALL ON FUNCTION enforce_concert_capacity() FROM PUBLIC;
REVOKE ALL ON FUNCTION maintain_ticket_inventory() FROM PUBLIC;

REVOKE ALL ON FUNCTION register_user(TEXT, TEXT, TEXT, TEXT) FROM anon, authenticated;
REVOKE ALL ON FUNCTION purchase_ticket(BIGINT, BIGINT, INTEGER) FROM anon, authenticated;
REVOKE ALL ON FUNCTION calculate_festival_revenue(BIGINT) FROM anon, authenticated;
REVOKE ALL ON FUNCTION get_artist_concert_count(BIGINT) FROM anon, authenticated;

GRANT EXECUTE ON FUNCTION register_user(TEXT, TEXT, TEXT, TEXT) TO appollon_runtime;
GRANT EXECUTE ON FUNCTION purchase_ticket(BIGINT, BIGINT, INTEGER) TO appollon_runtime;
GRANT EXECUTE ON FUNCTION calculate_festival_revenue(BIGINT) TO appollon_runtime;
GRANT EXECUTE ON FUNCTION get_artist_concert_count(BIGINT) TO appollon_runtime;

COMMIT;
