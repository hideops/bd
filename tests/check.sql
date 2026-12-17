\set ON_ERROR_STOP on
BEGIN;

DO $$
DECLARE
    oid int;
    before_qty int;
    before_orders int;
    cid int;
    spare_id int;
    old_price numeric;
BEGIN
    INSERT INTO customers(name, email)
    VALUES('Test', 'test@example.org')
    RETURNING id INTO cid;
    UPDATE customers SET name = 'Updated' WHERE id = cid;
    IF (SELECT name FROM customers WHERE id = cid) <> 'Updated' THEN
        RAISE EXCEPTION 'CRUD update failed';
    END IF;
    INSERT INTO customers(name, email) VALUES('Spare', 'spare@example.org')
    RETURNING id INTO spare_id;
    DELETE FROM customers WHERE id = spare_id;
    IF EXISTS(SELECT 1 FROM customers WHERE id = spare_id) THEN
        RAISE EXCEPTION 'CRUD delete failed';
    END IF;

    BEGIN
        INSERT INTO customers(name,email) VALUES('Bad', 'no-email');
        RAISE EXCEPTION 'Expected email error' USING ERRCODE = 'XX000';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    BEGIN
        UPDATE stock SET quantity = -1 WHERE product_id = 1;
        RAISE EXCEPTION 'Expected stock check' USING ERRCODE = 'XX000';
    EXCEPTION WHEN check_violation THEN NULL;
    END;
    BEGIN
        INSERT INTO products(category_id,name,price) VALUES(-1,'Bad',1);
        RAISE EXCEPTION 'Expected FK error' USING ERRCODE = 'XX000';
    EXCEPTION WHEN foreign_key_violation THEN NULL;
    END;

    SELECT quantity INTO before_qty FROM stock WHERE product_id = 1;
    SELECT count(*) INTO before_orders FROM orders;
    SELECT price INTO old_price FROM products WHERE id = 1;

    BEGIN
        PERFORM place_order(cid, 'Test', '[{"product_id":1,"quantity":1},{"product_id":2,"quantity":999999}]');
        RAISE EXCEPTION 'Expected stock error' USING ERRCODE = 'XX000';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Not enough stock' THEN RAISE; END IF;
    END;
    IF (SELECT count(*) FROM orders) <> before_orders
       OR (SELECT quantity FROM stock WHERE product_id = 1) <> before_qty THEN
        RAISE EXCEPTION 'Rollback failed';
    END IF;

    oid := place_order(cid, 'Test', '[{"product_id":1,"quantity":2}]');
    IF (SELECT total FROM order_totals WHERE id = oid) <> 2*old_price THEN
        RAISE EXCEPTION 'Total failed';
    END IF;
    IF (SELECT quantity FROM catalog WHERE id = 1) <> before_qty-2 THEN
        RAISE EXCEPTION 'Catalog failed';
    END IF;
    IF NOT EXISTS(SELECT 1 FROM deliveries WHERE order_id = oid AND status = 'pending') THEN
        RAISE EXCEPTION 'Delivery missing';
    END IF;

    BEGIN
        PERFORM pay_order(oid, 2*old_price+1);
        RAISE EXCEPTION 'Expected amount error' USING ERRCODE = 'XX000';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Wrong payment amount' THEN RAISE; END IF;
    END;
    IF (SELECT status FROM orders WHERE id = oid) <> 'new'
       OR EXISTS(SELECT 1 FROM payments WHERE order_id = oid) THEN
        RAISE EXCEPTION 'Payment rollback failed';
    END IF;

    PERFORM cancel_order(oid);
    IF (SELECT quantity FROM stock WHERE product_id = 1) <> before_qty
       OR (SELECT status FROM deliveries WHERE order_id = oid) <> 'cancelled' THEN
        RAISE EXCEPTION 'Cancel failed';
    END IF;

    oid := place_order(cid, 'Test', '[{"product_id":1,"quantity":1}]');
    UPDATE products SET price = old_price + 1 WHERE id = 1;
    PERFORM pay_order(oid, old_price);
    IF (SELECT status FROM orders WHERE id = oid) <> 'paid' THEN
        RAISE EXCEPTION 'Payment failed';
    END IF;
    BEGIN
        PERFORM cancel_order(oid);
        RAISE EXCEPTION 'Expected cancel error' USING ERRCODE = 'XX000';
    EXCEPTION WHEN raise_exception THEN
        IF SQLERRM <> 'Only unpaid orders can be cancelled' THEN RAISE; END IF;
    END;
    IF NOT EXISTS(SELECT 1 FROM audit WHERE entity='orders' AND operation='UPDATE'
                  AND (new_data->>'id')::int=oid AND new_data->>'status'='paid')
       OR NOT EXISTS(SELECT 1 FROM audit WHERE entity='products' AND operation='UPDATE'
                     AND (new_data->>'id')::int=1 AND (new_data->>'price')::numeric=old_price+1) THEN
        RAISE EXCEPTION 'Audit failed';
    END IF;
    RAISE NOTICE 'SQL checks passed';
END;
$$;

ROLLBACK;
