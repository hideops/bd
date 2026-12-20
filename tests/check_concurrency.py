import threading
import time

import psycopg
from psycopg.types.json import Jsonb


with psycopg.connect(dbname='shop') as setup:
    pid = setup.execute("SELECT add_product(1,'Concurrency test',1,10,'')").fetchone()[0]

items = Jsonb([{'product_id': pid, 'quantity': 7}])
errors = []
started = threading.Event()


def second_order():
    try:
        with psycopg.connect(dbname='shop') as second:
            second.execute("SET statement_timeout = '10s'")
            started.set()
            second.execute("SELECT place_order(2,'B',%s)", (items,))
    except psycopg.Error as exc:
        errors.append(exc.diag.message_primary)


try:
    with psycopg.connect(dbname='shop') as first:
        oid = first.execute("SELECT place_order(1,'A',%s)", (items,)).fetchone()[0]
        thread = threading.Thread(target=second_order)
        thread.start()
        assert started.wait(5), 'Second connection did not start'
        time.sleep(0.3)
        assert thread.is_alive(), 'Second purchase must wait for the stock lock'
        first.commit()
    thread.join(12)
    assert not thread.is_alive()
    assert errors == ['Not enough stock'], errors
    with psycopg.connect(dbname='shop') as check:
        left = check.execute('SELECT quantity FROM stock WHERE product_id=%s', (pid,)).fetchone()[0]
        count = check.execute('SELECT count(*) FROM order_items WHERE product_id=%s', (pid,)).fetchone()[0]
        assert (left, count) == (3, 1)
    print('Concurrency check passed: remaining=3, one order, second refused')
finally:
    with psycopg.connect(dbname='shop') as cleanup:
        cleanup.execute('DELETE FROM deliveries WHERE order_id IN (SELECT order_id FROM order_items WHERE product_id=%s)', (pid,))
        orders = cleanup.execute('DELETE FROM order_items WHERE product_id=%s RETURNING order_id', (pid,)).fetchall()
        for (oid,) in orders:
            cleanup.execute('DELETE FROM orders WHERE id=%s', (oid,))
        cleanup.execute('DELETE FROM products WHERE id=%s', (pid,))
