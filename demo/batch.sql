\set ON_ERROR_STOP on
BEGIN;

CREATE TEMP TABLE incoming(name text, email text);

\copy incoming FROM 'customers.csv' CSV HEADER

DO $$
BEGIN
    IF EXISTS(SELECT 1
    FROM incoming
    WHERE name IS NULL OR name !~ '[^[:space:]]' OR email IS NULL OR email !~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$') THEN
        RAISE EXCEPTION 'Invalid customer';
    END IF;
END;
$$;

INSERT INTO customers(name, email) SELECT name, email
FROM incoming;

COMMIT;
