# Paddy App API foundation

This is the first backend slice. It provides process liveness and PostgreSQL
readiness checks only. It does **not** yet implement Google sign-in, workspace
authorization, purchase writes, or customer data endpoints.

## Local development

Python 3.11 or newer is required.

```bash
python -m pip install -e ".[dev]"
export DATABASE_URL='postgresql://USER:PASSWORD@HOST:5432/DATABASE'
uvicorn paddy_app.api:app --host 127.0.0.1 --port 8000
```

- `GET /healthz` checks whether the API process is responding.
- `GET /readyz` checks whether the configured PostgreSQL database accepts a
  short connection and query. It returns HTTP 503 when the database is missing
  or unavailable.
- Interactive API documentation is available at `/docs` during development.

Keep database credentials in environment variables or a deployment secret
manager. Never put them in source control or a mobile application.

## Not production-ready

The API currently has no authentication or business-data routes. Do not expose
it as a customer service or connect financial writes until Google ID-token
validation, workspace membership authorization, transaction-scoped tenant
context, migrations, audit records, and integration tests are implemented.
