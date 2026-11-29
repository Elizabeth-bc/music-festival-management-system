-- Run only after both migrations have been applied. This test is rolled back.
BEGIN;

DO $$
DECLARE
    test_user_id BIGINT;
    test_artist_id BIGINT;
    test_venue_id BIGINT;
    test_festival_id BIGINT;
    test_concert_id BIGINT;
    test_ticket_id BIGINT;
    status_ticket_id BIGINT;
    inventory INTEGER;
    revenue NUMERIC(14, 2);
BEGIN
    test_user_id := register_user(
        'Appollon SQL Test Customer',
        'sql-test-' || txid_current() || '@example.test',
        'test-only-not-a-real-password-hash'
    );

    INSERT INTO artist (name)
    VALUES ('Appollon SQL Test Artist ' || txid_current())
    RETURNING artist_id INTO test_artist_id;

    INSERT INTO venue (name, city, capacity)
    VALUES ('Appollon SQL Test Venue ' || txid_current(), 'Test City', 2)
    RETURNING venue_id INTO test_venue_id;

    BEGIN
        PERFORM register_user(
            'Duplicate Appollon SQL Test Customer',
            'sql-test-' || txid_current() || '@example.test',
            'test-only-not-a-real-password-hash'
        );
        RAISE EXCEPTION 'Duplicate email registration should have failed';
    EXCEPTION
        WHEN unique_violation THEN NULL;
    END;

    INSERT INTO festival (name, start_date, end_date, venue_id)
    VALUES (
        'Appollon SQL Test Festival ' || txid_current(),
        CURRENT_DATE,
        CURRENT_DATE + 1,
        test_venue_id
    )
    RETURNING festival_id INTO test_festival_id;

    INSERT INTO concert (
        title, concert_date, start_time, ticket_price, available_tickets,
        artist_id, venue_id, festival_id
    )
    VALUES (
        'Appollon SQL Test Concert ' || txid_current(),
        CURRENT_DATE + 1,
        TIME '20:00',
        10.00,
        2,
        test_artist_id,
        test_venue_id,
        test_festival_id
    )
    RETURNING concert_id INTO test_concert_id;

    IF get_artist_concert_count(test_artist_id) <> 1 THEN
        RAISE EXCEPTION 'Artist concert count function returned the wrong value';
    END IF;

    BEGIN
        INSERT INTO concert (
            title, concert_date, start_time, ticket_price, available_tickets,
            artist_id, venue_id, festival_id
        )
        VALUES (
            'Appollon SQL Capacity Test',
            CURRENT_DATE + 2,
            TIME '18:00',
            10.00,
            3,
            test_artist_id,
            test_venue_id,
            test_festival_id
        );
        RAISE EXCEPTION 'Concert capacity above venue capacity should have failed';
    EXCEPTION
        WHEN check_violation THEN NULL;
    END;

    test_ticket_id := purchase_ticket(test_user_id, test_concert_id, 2);

    SELECT available_tickets INTO inventory
    FROM concert
    WHERE concert_id = test_concert_id;
    IF inventory <> 0 THEN
        RAISE EXCEPTION 'Ticket insert trigger did not decrement concert inventory';
    END IF;

    SELECT calculate_festival_revenue(test_festival_id) INTO revenue;
    IF revenue <> 20.00 THEN
        RAISE EXCEPTION 'Festival revenue function returned %, expected 20.00', revenue;
    END IF;

    BEGIN
        PERFORM purchase_ticket(test_user_id, test_concert_id, 1);
        RAISE EXCEPTION 'Sold-out purchase should have failed';
    EXCEPTION
        WHEN check_violation THEN NULL;
    END;

    BEGIN
        INSERT INTO concert (
            title, concert_date, start_time, ticket_price, available_tickets,
            artist_id, venue_id, festival_id
        )
        VALUES (
            'Appollon SQL Duplicate Schedule Test',
            CURRENT_DATE + 1,
            TIME '20:00',
            10.00,
            2,
            test_artist_id,
            test_venue_id,
            test_festival_id
        );
        RAISE EXCEPTION 'Duplicate venue/date/time schedule should have failed';
    EXCEPTION
        WHEN unique_violation THEN NULL;
    END;

    DELETE FROM ticket WHERE ticket_id = test_ticket_id;
    SELECT available_tickets INTO inventory
    FROM concert
    WHERE concert_id = test_concert_id;
    IF inventory <> 2 THEN
        RAISE EXCEPTION 'Ticket delete trigger did not restore concert inventory';
    END IF;

    INSERT INTO ticket (user_id, concert_id, quantity, status)
    VALUES (test_user_id, test_concert_id, 1, 'cancelled')
    RETURNING ticket_id INTO status_ticket_id;
    SELECT available_tickets INTO inventory
    FROM concert
    WHERE concert_id = test_concert_id;
    IF inventory <> 2 THEN
        RAISE EXCEPTION 'Cancelled ticket unexpectedly consumed inventory';
    END IF;

    UPDATE ticket SET status = 'paid' WHERE ticket_id = status_ticket_id;
    SELECT available_tickets INTO inventory
    FROM concert
    WHERE concert_id = test_concert_id;
    IF inventory <> 1 THEN
        RAISE EXCEPTION 'Changing a ticket to paid did not reserve inventory';
    END IF;

    UPDATE ticket SET status = 'refunded' WHERE ticket_id = status_ticket_id;
    SELECT available_tickets INTO inventory
    FROM concert
    WHERE concert_id = test_concert_id;
    IF inventory <> 2 THEN
        RAISE EXCEPTION 'Refunding a ticket did not restore inventory';
    END IF;
END;
$$;

ROLLBACK;
