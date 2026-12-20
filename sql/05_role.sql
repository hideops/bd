\getenv pw APP_PASSWORD

CREATE ROLE shop_app LOGIN PASSWORD :'pw';

REVOKE CREATE ON SCHEMA public FROM PUBLIC;
REVOKE EXECUTE ON ALL FUNCTIONS IN SCHEMA public FROM PUBLIC;

GRANT USAGE ON SCHEMA public TO shop_app;

GRANT SELECT ON customers, categories, products, orders, order_items,
    payments, deliveries, catalog, order_totals, sales_daily TO shop_app;

GRANT INSERT (name, email),
      UPDATE (name, email)
ON customers TO shop_app;

GRANT DELETE ON customers TO shop_app;

GRANT USAGE ON SEQUENCE customers_id_seq TO shop_app;
GRANT UPDATE (category_id, name, price, description), DELETE ON products TO shop_app;

GRANT EXECUTE ON FUNCTION
    place_order(int, text, jsonb),
    cancel_order(int),
    pay_order(int, numeric),
    add_product(int, text, numeric, int, text)
TO shop_app;

CREATE FUNCTION refresh_sales()
RETURNS void
LANGUAGE sql
SECURITY DEFINER
SET search_path = public, pg_temp AS $$
    REFRESH MATERIALIZED VIEW sales_daily;
$$;

REVOKE EXECUTE ON FUNCTION refresh_sales() FROM PUBLIC;
GRANT EXECUTE ON FUNCTION refresh_sales() TO shop_app;

GRANT SELECT ON customers, categories, products, orders, order_items,
    payments, deliveries, catalog, order_totals, sales_daily TO shop_app;