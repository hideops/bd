
CREATE TABLE customers (
    id serial PRIMARY KEY,
    name text NOT NULL CHECK(name ~ '[^[:space:]]'),
    email text UNIQUE NOT NULL CHECK(email ~ '^[^@[:space:]]+@[^@[:space:]]+[.][^@[:space:]]+$')
);

CREATE TABLE categories (
    id serial PRIMARY KEY,
    name text UNIQUE NOT NULL CHECK(name ~ '[^[:space:]]')
);

CREATE TABLE products (
    id serial PRIMARY KEY,
    category_id int NOT NULL REFERENCES categories ON UPDATE CASCADE,
    name text NOT NULL CHECK(name ~ '[^[:space:]]'),
    price numeric(12, 2) NOT NULL CHECK(price>0 AND price<>'NaN'::numeric)
);

CREATE TABLE stock (
    product_id int PRIMARY KEY REFERENCES products ON DELETE CASCADE,
    quantity int NOT NULL CHECK(quantity>=0)
);

CREATE TABLE orders (
    id serial PRIMARY KEY,
    customer_id int NOT NULL REFERENCES customers,
    created_at timestamptz NOT NULL DEFAULT now(),
    status text NOT NULL DEFAULT 'new' CHECK(status IN ('new', 'paid', 'cancelled'))
);

CREATE TABLE order_items (
    order_id int REFERENCES orders,
    product_id int REFERENCES products,
    quantity int NOT NULL CHECK(quantity>0),
    price numeric(12, 2) NOT NULL CHECK(price>0 AND price<>'NaN'::numeric),
    PRIMARY KEY(order_id, product_id)
);

CREATE TABLE payments (
    id serial PRIMARY KEY,
    order_id int UNIQUE NOT NULL REFERENCES orders,
    amount numeric(14, 2) NOT NULL CHECK(amount>0 AND amount<>'NaN'::numeric),
    paid_at timestamptz NOT NULL DEFAULT now()
);

CREATE TABLE deliveries (
    order_id int PRIMARY KEY REFERENCES orders,
    address text NOT NULL CHECK(address ~ '[^[:space:]]'),
    status text NOT NULL DEFAULT 'pending' CHECK(status IN ('pending', 'cancelled', 'shipped'))
);

CREATE TABLE audit (
    id bigserial PRIMARY KEY,
    entity text,
    operation text,
    changed_at timestamptz DEFAULT now(),
    old_data jsonb,
    new_data jsonb
);
