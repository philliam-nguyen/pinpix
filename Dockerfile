FROM python:3.15-alpine

# psycopg2 builds from source and needs libpq headers plus a C toolchain
RUN apk add --no-cache postgresql-dev gcc musl-dev

WORKDIR /var/www

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt psycopg2

COPY . .

# Lets `flask db upgrade` / `flask seed all` run as compose jobs on this image
ENV FLASK_APP=app

# Bind 0.0.0.0 so the port is reachable from the tailscale sidecar's netns
CMD ["gunicorn", "--bind", "0.0.0.0:8000", "--workers", "2", "app:app"]
