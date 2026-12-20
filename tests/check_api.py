import json
from urllib.request import Request, urlopen
from urllib.error import HTTPError
from uuid import uuid4
import os


base = os.getenv('API_URL', 'http://localhost:8000')


def request(method, path, data=None, expected=200):
    body = None if data is None else json.dumps(data).encode()
    req = Request(base + path, data=body, method=method, headers={'Content-Type': 'application/json'})
    try:
        with urlopen(req, timeout=10) as res:
            assert res.status == expected
            return json.load(res)
    except HTTPError as exc:
        assert exc.code == expected, (exc.code, exc.read())


email = f'test-{uuid4().hex}@example.org'
cid = request('POST', '/customers', {'name': 'API test', 'email': email})[0]['id']
try:
    row = request('PUT', f'/customers/{cid}', {'name': 'Updated', 'email': email})
    assert row['name'] == 'Updated'
    assert request('POST', '/customers', {'name': 'Bad', 'email': 'bad'}, 422) is None
    data = {'category_id': 1, 'name': 'API test', 'price': '12.50', 'quantity': 5}
    pid = request('POST', '/products', data)[0]['id']
    try:
        row = request('PUT', f'/products/{pid}', {**data, 'price': '13.50'})
        assert float(row['price']) == 13.5
        assert request('GET', f'/products/{pid}')['id'] == pid
        request('POST', '/orders', {
            'customer_id': cid, 'address': 'Test',
            'items': [{'product_id': pid, 'quantity': 99}]
        }, 409)
    finally:
        request('DELETE', f'/products/{pid}')
    for i in range(1, 9):
        assert isinstance(request('GET', f'/reports/{i}'), list)
finally:
    request('DELETE', f'/customers/{cid}')
print('API checks passed')
