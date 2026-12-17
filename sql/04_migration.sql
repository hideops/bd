ALTER TABLE products ADD COLUMN description text NOT NULL DEFAULT '';

CREATE FUNCTION add_product(cat int, title text, cost numeric, qty int, descr text)
RETURNS int
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, pg_temp AS $$
DECLARE
    pid int;
BEGIN
    INSERT INTO products(category_id, name, price, description)
    VALUES(cat, title, cost, descr)
    RETURNING id INTO pid;
    INSERT INTO stock(product_id, quantity) VALUES(pid, qty);
    RETURN pid;
END;
$$;
