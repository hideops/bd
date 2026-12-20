CREATE FUNCTION reserve_item()
RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    IF NEW.quantity IS NULL OR NEW.quantity <= 0 THEN
        RAISE EXCEPTION 'Quantity must be positive';
    END IF;

    IF NOT EXISTS (
        SELECT 1
        FROM orders
        WHERE id = NEW.order_id AND status = 'new'
        FOR UPDATE
    ) THEN
        RAISE EXCEPTION 'Order is not open';
    END IF;

    UPDATE stock
    SET quantity = quantity-NEW.quantity
    WHERE product_id = NEW.product_id AND quantity>=NEW.quantity;
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Not enough stock';
    END IF;

    SELECT price INTO NEW.price
    FROM products
    WHERE id = NEW.product_id;
    RETURN NEW;
END;
$$;

CREATE TRIGGER reserve
BEFORE INSERT ON order_items
FOR EACH ROW
EXECUTE FUNCTION reserve_item();


CREATE FUNCTION check_payment()
RETURNS trigger
LANGUAGE plpgsql AS $$
DECLARE
    total numeric;

BEGIN
    IF NOT EXISTS (
        SELECT 1
        FROM orders
        WHERE id = NEW.order_id AND status = 'new'
        FOR UPDATE
    ) THEN
        RAISE EXCEPTION 'Order is not open';
    END IF;
    SELECT sum(quantity*price) INTO total
    FROM order_items
    WHERE order_id = NEW.order_id;
    IF total IS NULL OR total <> NEW.amount THEN
        RAISE EXCEPTION 'Wrong payment amount';
    END IF;
    UPDATE orders
    SET status = 'paid'
    WHERE id = NEW.order_id;
    RETURN NEW;
END;
$$;

CREATE TRIGGER payment
BEFORE INSERT ON payments
FOR EACH ROW
EXECUTE FUNCTION check_payment();

CREATE FUNCTION log_change()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp AS $$
BEGIN
    INSERT INTO audit (entity, operation, old_data, new_data)
    VALUES (
        TG_TABLE_NAME,
        TG_OP,
        CASE WHEN TG_OP <> 'INSERT' THEN to_jsonb(OLD) END,
        CASE WHEN TG_OP <> 'DELETE' THEN to_jsonb(NEW) END
    );
    RETURN NULL;
END;
$$;

CREATE TRIGGER audit_orders
AFTER INSERT OR UPDATE OR DELETE ON orders
FOR EACH ROW
EXECUTE FUNCTION log_change();

CREATE TRIGGER audit_products
AFTER INSERT OR UPDATE OR DELETE ON products
FOR EACH ROW
EXECUTE FUNCTION log_change();


CREATE FUNCTION place_order(cid int, addr text, items jsonb)
RETURNS int
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp AS $$
DECLARE
    oid int;
    item record;

BEGIN
    IF items IS NULL OR jsonb_typeof(items) <> 'array' THEN
        RAISE EXCEPTION 'Items must be an array';
    END IF;
    IF jsonb_array_length(items) = 0 THEN
        RAISE EXCEPTION 'Empty order';
    END IF;
    INSERT INTO orders(customer_id)
    VALUES(cid)
    RETURNING id INTO oid;
    FOR item IN
        SELECT *
        FROM jsonb_to_recordset(items) AS x(product_id int, quantity int)
        ORDER BY product_id
    LOOP
        INSERT INTO order_items
        VALUES(oid, item.product_id, item.quantity, 1);
    END LOOP;
    IF (SELECT SUM(quantity*price)
        FROM order_items
        WHERE order_id = oid) > 999999999999.99 THEN
        RAISE EXCEPTION 'Order total is too large';
    END IF;
    INSERT INTO deliveries(order_id, address)
    VALUES(oid, addr);
    RETURN oid;
END;
$$;


CREATE FUNCTION cancel_order(oid int)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp AS $$
BEGIN
    UPDATE orders
    SET status = 'cancelled'
    WHERE id = oid AND status = 'new';
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Only unpaid orders can be cancelled';
    END IF;
    PERFORM s.product_id
    FROM stock s
    JOIN order_items i ON i.product_id = s.product_id
    WHERE i.order_id = oid
    ORDER BY s.product_id
    FOR UPDATE OF s;
    UPDATE stock s
    SET quantity = s.quantity+i.quantity
    FROM order_items i
    WHERE i.order_id = oid AND i.product_id = s.product_id;
    UPDATE deliveries
    SET status = 'cancelled'
    WHERE order_id = oid;
END;
$$;

CREATE FUNCTION pay_order(oid int, total numeric)
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp AS $$
    INSERT INTO payments (order_id, amount)
    VALUES (oid, total);
$$;

CREATE VIEW order_totals AS
SELECT
    o.id,
    o.customer_id,
    o.status,
    COALESCE(SUM(i.price * i.quantity), 0) AS total
FROM orders o
LEFT JOIN order_items i ON i.order_id = o.id
GROUP BY o.id;

CREATE VIEW catalog AS
SELECT
    p.id,
    p.name,
    p.price,
    c.name AS category,
    s.quantity
FROM products p
JOIN categories c ON c.id = p.category_id
LEFT JOIN stock s ON s.product_id = p.id;

CREATE MATERIALIZED VIEW sales_daily AS
SELECT
    paid_at::date AS day,
    COUNT(*) AS orders,
    SUM(amount) AS revenue
FROM payments
GROUP BY 1;
