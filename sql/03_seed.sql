INSERT INTO categories(name)
VALUES ('Books'), ('Electronics'), ('Home');

INSERT INTO customers(name, email)
SELECT (ARRAY['Anna', 'Ivan', 'Maria', 'Pavel', 'Olga'])[1+i%5]
       || ' ' || (ARRAY['Orlov', 'Ivanov', 'Petrov', 'Smirnov'])[1+i%4]
       || ' ' || i, 'customer'||i||'@example.org'
FROM generate_series(1, 200) i;

INSERT INTO products(category_id, name, price)
SELECT 1+i%3,
    CASE i%3
        WHEN 0 THEN 'Notebook'
        WHEN 1 THEN 'USB cable'
        ELSE 'Mug'
    END || ' ' || i,
    10+i
FROM generate_series(1, 100) i;

INSERT INTO stock SELECT id, 100
FROM products;

DO $$
DECLARE
    i int;
    oid int;
    pid int;
BEGIN
    FOR i IN 1..400 LOOP
        pid := 1+i%90;
        oid := place_order(1+i%130, 'Street '||i,
            jsonb_build_array(jsonb_build_object('product_id', pid, 'quantity', 1+i%3)));
        UPDATE orders SET created_at = now()-i*interval '1 day'
        WHERE id = oid;
        IF i%3 = 0 THEN
            PERFORM cancel_order(oid);
        ELSIF i%3 = 1 THEN
            PERFORM pay_order(oid, (SELECT total FROM order_totals WHERE id = oid));
            UPDATE payments SET paid_at = (SELECT created_at FROM orders WHERE id = oid)
            WHERE order_id = oid;
            IF i%2 = 0 THEN
                UPDATE deliveries SET status = 'shipped' WHERE order_id = oid;
            END IF;
        END IF;
    END LOOP;
END;
$$;

UPDATE stock SET quantity = 3 WHERE product_id IN (98, 99);
UPDATE products SET price = price + 5 WHERE id IN (2, 3);

REFRESH MATERIALIZED VIEW sales_daily;
