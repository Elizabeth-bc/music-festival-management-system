CREATE OR REPLACE FUNCTION f_user_ticket_count_demo(p_user_id bigint) RETURNS int LANGUAGE sql AS $$ SELECT COUNT(*)::int FROM ticket WHERE user_id = p_user_id; $$; 

 

CREATE OR REPLACE FUNCTION f_festival_days_demo(p_festival_id bigint) RETURNS int LANGUAGE sql AS $$ SELECT (end_date - start_date) + 1 FROM festival WHERE festival_id = p_festival_id; $$; 

 

CREATE OR REPLACE FUNCTION f_ticket_with_fee_demo(p_price numeric) RETURNS numeric LANGUAGE sql AS $$ SELECT ROUND(p_price * 1.10, 2); $$; 

 

CREATE OR REPLACE PROCEDURE p_cancel_ticket_demo(p_ticket_id bigint) LANGUAGE plpgsql AS $$ BEGIN UPDATE ticket SET status = 'cancelled' WHERE ticket_id = p_ticket_id; END; $$; 

 

CREATE OR REPLACE PROCEDURE p_drop_price_demo(p_concert_id bigint, p_amount numeric) LANGUAGE plpgsql AS $$ BEGIN UPDATE concert SET ticket_price = GREATEST(0, ticket_price - p_amount) WHERE concert_id = p_concert_id; END; $$; 

 

CREATE OR REPLACE PROCEDURE p_set_stock_demo(p_concert_id bigint, p_stock int) LANGUAGE plpgsql AS $$ BEGIN UPDATE concert SET available_tickets = p_stock WHERE concert_id = p_concert_id; END; 

 

CREATE TABLE IF NOT EXISTS simple_log_demo ( id bigserial PRIMARY KEY, info text, created_at timestamptz DEFAULT now() ); 

 

CREATE OR REPLACE FUNCTION tf_check_qty_demo() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN IF NEW.quantity <= 0 THEN RAISE EXCEPTION 'Bilet adedi 0 veya negatif olamaz'; END IF; RETURN NEW; END; $$; CREATE TRIGGER t_check_qty_demo BEFORE INSERT ON ticket FOR EACH ROW EXECUTE FUNCTION tf_check_qty_demo(); 

 

CREATE OR REPLACE FUNCTION tf_log_ticket_demo() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN INSERT INTO simple_log_demo(info) VALUES ('Yeni bilet eklendi: ID=' || NEW.ticket_id); RETURN NEW; END; $$; CREATE TRIGGER t_log_ticket_demo AFTER INSERT ON ticket FOR EACH ROW EXECUTE FUNCTION tf_log_ticket_demo(); 

 

CREATE OR REPLACE FUNCTION tf_check_dates_demo() RETURNS trigger LANGUAGE plpgsql AS $$ BEGIN IF NEW.end_date < NEW.start_date THEN RAISE EXCEPTION 'Bitis tarihi baslangictan once olamaz'; END IF; RETURN NEW; END; $$; CREATE TRIGGER t_check_dates_demo BEFORE INSERT OR UPDATE ON festival FOR EACH ROW EXECUTE FUNCTION tf_check_dates_demo(); 

 

SELECT f_user_ticket_count_demo(1) AS user_ticket_number, f_festival_days_demo(1) AS festival_day_number, f_ticket_with_fee_demo(500) AS komisyonlu_fiyat; -- Procedure testleri CALL p_drop_price_demo(1, 50); CALL p_set_stock_demo(1, 100); CALL p_cancel_ticket_demo(1);  SELECT * FROM simple_log_demo ORDER BY id DESC;