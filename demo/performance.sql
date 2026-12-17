\set ON_ERROR_STOP on
BEGIN;

DROP INDEX IF EXISTS orders_customer_idx, orders_date_idx, customers_name_idx;

INSERT INTO customers(name, email)
SELECT 'Load '||i, 'load'||i||'@example.org'
FROM generate_series(1, 100000) i;

INSERT INTO orders(customer_id, created_at)
SELECT id, now()-row_number() OVER(ORDER BY id)*interval '1 minute'
FROM customers
WHERE email LIKE 'load%@example.org';

INSERT INTO deliveries(order_id, address)
SELECT o.id, 'Load address'
FROM orders o JOIN customers c ON c.id=o.customer_id
WHERE c.email LIKE 'load%@example.org';

UPDATE stock SET quantity=quantity+2000;

INSERT INTO order_items(order_id,product_id,quantity,price)
SELECT o.id, 1+o.id%100, 1, 1
FROM orders o JOIN customers c ON c.id=o.customer_id
WHERE c.email LIKE 'load%@example.org';

SELECT id AS load_id FROM customers WHERE email='load50000@example.org' \gset
ANALYZE customers;
ANALYZE orders;

\echo BEFORE: orders by customer
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM orders WHERE customer_id = :load_id;
\echo BEFORE: recent orders
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM orders
WHERE created_at>now()-interval '1 hour' ORDER BY created_at;
\echo BEFORE: exact customer name
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM customers WHERE name = 'Load 50000';

CREATE INDEX orders_customer_idx ON orders(customer_id);
CREATE INDEX orders_date_idx ON orders(created_at);
CREATE INDEX customers_name_idx ON customers(name);

ANALYZE customers;
ANALYZE orders;

\echo AFTER: orders by customer
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM orders WHERE customer_id = :load_id;
\echo AFTER: recent orders
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM orders
WHERE created_at>now()-interval '1 hour' ORDER BY created_at;
\echo AFTER: exact customer name
EXPLAIN (ANALYZE, BUFFERS) SELECT * FROM customers WHERE name = 'Load 50000';

ROLLBACK;
