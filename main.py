import os
from decimal import Decimal
import psycopg
from psycopg.rows import dict_row
from psycopg.types.json import Jsonb
from fastapi import FastAPI, HTTPException, Query
from pydantic import BaseModel, Field
from reports import queries
app = FastAPI(title='Internet shop')


def run(sql, params=()):
    try:
        with psycopg.connect(
            host=os.getenv('DB_HOST', 'db'),
            port=os.getenv('DB_PORT', '5432'),
            dbname='shop',
            user='shop_app',
            password=os.environ['APP_PASSWORD'],
            row_factory=dict_row,
        ) as conn:
            cur = conn.execute(sql, params)
            return cur.fetchall() if cur.description else {'ok': True}
    except psycopg.OperationalError:
        raise HTTPException(503, 'Database unavailable')
    except psycopg.Error as e:
        raise HTTPException(409, e.diag.message_primary or 'Database error')


class Customer(BaseModel):
    name: str = Field(min_length=1)
    email: str = Field(pattern='^[^@\\s]+@[^@\\s]+\\.[^@\\s]+$')


class Product(BaseModel):
    category_id: int = Field(gt=0)
    name: str = Field(min_length=1)
    price: Decimal = Field(gt=0, max_digits=12, decimal_places=2)
    description: str = ''


class NewProduct(Product):
    quantity: int = Field(ge=0)


class Item(BaseModel):
    product_id: int = Field(gt=0)
    quantity: int = Field(gt=0)


class Order(BaseModel):
    customer_id: int = Field(gt=0)
    address: str = Field(min_length=1)
    items: list[Item] = Field(min_length=1)


@app.get('/customers')
def customers(
    search: str='',
    descending: bool=False,
    limit: int=Query(20, ge=1, le=100),
    offset: int=Query(0, ge=0),
):
    direction = 'DESC' if descending else 'ASC'
    return run(
        f'SELECT * FROM customers WHERE name ILIKE %s ORDER BY id {direction} LIMIT %s OFFSET %s',
        ('%' + search + '%', limit, offset),
    )


@app.post('/customers')
def create_customer(data: Customer):
    return run(
        'INSERT INTO customers(name,email) VALUES(%s,%s) RETURNING *',
        (data.name, data.email),
    )


@app.put('/customers/{id}')
def update_customer(id: int, data: Customer):
    rows = run(
        'UPDATE customers SET name=%s,email=%s WHERE id=%s RETURNING *',
        (data.name, data.email, id),
    )
    if not rows:
        raise HTTPException(404, 'Customer not found')
    return rows[0]


@app.delete('/customers/{id}')
def delete_customer(id: int):
    rows = run('DELETE FROM customers WHERE id=%s RETURNING id', (id,))
    if not rows:
        raise HTTPException(404, 'Customer not found')
    return rows[0]


@app.get('/products')
def products(
    search: str='',
    limit: int=Query(20, ge=1, le=100),
    offset: int=Query(0, ge=0),
    descending: bool=False,
):
    direction = 'DESC' if descending else 'ASC'
    return run(
        f'SELECT * FROM catalog WHERE name ILIKE %s ORDER BY price {direction},id LIMIT %s OFFSET %s',
        ('%' + search + '%', limit, offset),
    )


@app.get('/categories')
def categories():
    return run('SELECT * FROM categories ORDER BY id')


@app.get('/products/{id}')
def product(id: int):
    rows = run('SELECT * FROM products WHERE id=%s', (id,))
    if not rows:
        raise HTTPException(404, 'Product not found')
    return rows[0]


@app.post('/products')
def create_product(data: NewProduct):
    return run(
        'SELECT add_product(%s,%s,%s,%s,%s) id',
        (data.category_id, data.name, data.price, data.quantity, data.description),
    )


@app.put('/products/{id}')
def update_product(id: int, data: Product):
    rows = run(
        'UPDATE products SET category_id=%s,name=%s,price=%s,description=%s WHERE id=%s RETURNING *',
        (data.category_id, data.name, data.price, data.description, id),
    )
    if not rows:
        raise HTTPException(404, 'Product not found')
    return rows[0]


@app.delete('/products/{id}')
def delete_product(id: int):
    rows = run('DELETE FROM products WHERE id=%s RETURNING id', (id,))
    if not rows:
        raise HTTPException(404, 'Product not found')
    return rows[0]


@app.get('/orders')
def orders(status: str='', limit: int=Query(20, ge=1, le=100), offset: int=Query(0, ge=0)):
    return run(
        "SELECT * FROM order_totals WHERE status LIKE %s ORDER BY id DESC LIMIT %s OFFSET %s",
        (status or '%', limit, offset),
    )


@app.post('/orders')
def order(data: Order):
    return run(
        'SELECT place_order(%s,%s,%s) id',
        (data.customer_id, data.address, Jsonb([i.model_dump() for i in data.items])),
    )


@app.post('/orders/{id}/pay')
def pay(id: int, amount: Decimal=Query(gt=0, max_digits=14, decimal_places=2)):
    return run('SELECT pay_order(%s,%s)', (id, amount))


@app.post('/orders/{id}/cancel')
def cancel(id: int):
    return run('SELECT cancel_order(%s)', (id,))


@app.get('/reports/{number}')
def report(number: int):
    if not 1 <= number <= len(queries):
        raise HTTPException(404, 'Report not found')
    return run(queries[number - 1])


@app.post('/reports/refresh')
def refresh():
    return run('SELECT refresh_sales()')
