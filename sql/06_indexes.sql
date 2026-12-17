CREATE INDEX orders_customer_idx ON orders(customer_id);
CREATE INDEX orders_date_idx ON orders(created_at);
CREATE INDEX customers_name_idx ON customers(name);
