
import psycopg
from psycopg.rows import dict_row
from psycopg.types.json import Jsonb
from reports import queries


with psycopg.connect(dbname='shop', row_factory=dict_row) as conn:
    cid = conn.execute(
        "INSERT INTO customers(name,email) VALUES('Report test','report-test@example.org') RETURNING id"
    ).fetchone()['id']
    cat = conn.execute(
        "INSERT INTO categories(name) VALUES('Report test') RETURNING id"
    ).fetchone()['id']
    first = conn.execute("SELECT add_product(%s,'First',10,5,'') id", (cat,)).fetchone()['id']
    second = conn.execute("SELECT add_product(%s,'Second',20,20,'') id", (cat,)).fetchone()['id']

    def order(pid, qty):
        items = Jsonb([{'product_id': pid, 'quantity': qty}])
        return conn.execute('SELECT place_order(%s,%s,%s) id', (cid, 'Test', items)).fetchone()['id']

    unpaid = order(first, 2)
    paid1 = order(first, 1)
    paid2 = order(second, 2)
    conn.execute('SELECT pay_order(%s,10)', (paid1,))
    conn.execute('SELECT pay_order(%s,40)', (paid2,))
    conn.execute("UPDATE payments SET paid_at='2090-01-10' WHERE order_id=%s", (paid1,))
    conn.execute("UPDATE payments SET paid_at='2090-02-10' WHERE order_id=%s", (paid2,))

    low = conn.execute(queries[0]).fetchall()
    assert any(row['id'] == first and row['quantity'] == 2 for row in low)

    pending = conn.execute(queries[3]).fetchall()
    assert any(row['id'] == unpaid and row['total'] == 20 for row in pending)
    assert not any(row['id'] == paid1 for row in pending)

    ranked = conn.execute(queries[6]).fetchall()
    ranks = {row['id']: (row['position'], row['revenue']) for row in ranked if row['category_id'] == cat}
    assert ranks == {first: (2, 10), second: (1, 40)}

    monthly = conn.execute(queries[7]).fetchall()
    feb = next(row for row in monthly if row['month'].year == 2090 and row['month'].month == 2)
    assert feb['revenue'] == 40 and feb['previous'] == 10 and feb['difference'] == 30

    conn.execute('SELECT refresh_sales()')
    daily = conn.execute(queries[4]).fetchall()
    assert any(row['day'].year == 2090 and row['day'].month == 2 and row['revenue'] == 40 for row in daily)

    conn.rollback()
    print('5 report checks passed')
