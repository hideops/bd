# Интернет-магазин

## Запуск

```powershell
Copy-Item .env.example .env
notepad .env
docker compose up --build -d
docker compose ps
```

Swagger: http://localhost:8000/docs

## Проверка SQL

```powershell
Get-Content tests/check.sql -Raw | docker compose exec -T db psql -U postgres -d shop -v ON_ERROR_STOP=1
```

## Проверка API

```powershell
docker compose exec -T -e API_URL=http://localhost:8000 app python tests/check_api.py
```

## Проверка отчетов и конкурентного доступа

```powershell
$env:PGPASSWORD = ((Get-Content .env | Where-Object { $_ -match '^POSTGRES_PASSWORD=' }) -split '=',2)[1]
docker compose exec -T -e PGHOST=db -e PGUSER=postgres -e PGPASSWORD -e PYTHONPATH=/app app python tests/check_reports.py
docker compose exec -T -e PGHOST=db -e PGUSER=postgres -e PGPASSWORD app python tests/check_concurrency.py
Remove-Item Env:PGPASSWORD
```

## Пакетный импорт

```powershell
docker compose cp demo/batch.sql db:/tmp/batch.sql
docker compose cp demo/customers.csv db:/tmp/customers.csv
docker compose exec -T -w /tmp db psql -U postgres -d shop -f batch.sql
```

## Производительность

```powershell
Get-Content demo/performance.sql -Raw | docker compose exec -T db psql -U postgres -d shop -v ON_ERROR_STOP=1
```

Результаты замера на PostgreSQL 16.2:

| Запрос | До, мс | После, мс |
|---|---:|---:|
| Заказы покупателя | 4.040 | 0.025 |
| Заказы за последний час | 4.986 | 0.013 |
| Поиск покупателя по имени | 4.983 | 0.074 |

Индексы ускоряют чтение, но требуют дополнительной памяти и затрат при изменении данных.

## Остановка

```powershell
docker compose down
```

## Запуск на macOS

```bash
[ -f .env ] || cp .env.example .env
open -e .env
docker compose up --build -d
docker compose ps
```

Swagger: http://localhost:8000/docs

## Проверка SQL

```bash
docker compose exec -T db psql -U postgres -d shop -v ON_ERROR_STOP=1 < tests/check.sql
```

## Проверка API

```bash
docker compose exec -T -e API_URL=http://localhost:8000 app python tests/check_api.py
```

## Проверка отчетов и конкурентного доступа

```bash
export PGPASSWORD="$(docker compose exec -T db printenv POSTGRES_PASSWORD)"
docker compose exec -T -e PGHOST=db -e PGUSER=postgres -e PGPASSWORD -e PYTHONPATH=/app app python tests/check_reports.py
docker compose exec -T -e PGHOST=db -e PGUSER=postgres -e PGPASSWORD app python tests/check_concurrency.py
unset PGPASSWORD
```

## Пакетный импорт

```bash
docker compose cp demo/batch.sql db:/tmp/batch.sql
docker compose cp demo/customers.csv db:/tmp/customers.csv
docker compose exec -T -w /tmp db psql -U postgres -d shop -f batch.sql
```

## Производительность

```bash
docker compose exec -T db psql -U postgres -d shop -v ON_ERROR_STOP=1 < demo/performance.sql
```

## Остановка

```bash
docker compose down
```
