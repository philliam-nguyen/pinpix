# PinPix

PinPix is a Pinterest-style image board app. Users upload images, view pin
details, and organize pins into collections (boards).

- Live demo: https://pinpix.phillip-nguyen.dev
- Repository: https://github.com/philliam-nguyen/pinpix

## Stack

- Backend: Flask, Flask-SQLAlchemy, Flask-Migrate (Alembic), Flask-Login,
  Flask-WTF. Code lives in `app/`.
- Frontend: React, Redux, React Router, built with Vite. Code lives in
  `react-vite/`.
- Database: SQLite for local development, PostgreSQL in production.
- Image storage: AWS S3 (via boto3).

## Local setup

### Prerequisites

- Python 3.9 and pipenv
- Node.js and npm
- An AWS S3 bucket and access keys if you want image uploads to work

### 1. Clone

```bash
git clone https://github.com/philliam-nguyen/pinpix.git
cd pinpix
```

### 2. Backend dependencies

```bash
pipenv install
```

This installs the packages pinned in `Pipfile` / `Pipfile.lock`.

### 3. Environment variables

Copy `.env.example` to `.env` and fill in the values:

```bash
cp .env.example .env
```

| Variable       | Purpose                                                   |
| -------------- | --------------------------------------------------------- |
| `SECRET_KEY`   | Flask secret key. Use your own random value.              |
| `DATABASE_URL` | `sqlite:///dev.db` for local development.                 |
| `SCHEMA`       | Schema name, used only in production (PostgreSQL).        |
| `S3_BUCKET`    | S3 bucket name for uploaded images.                       |
| `S3_KEY`       | AWS access key ID.                                        |
| `S3_SECRET`    | AWS secret access key.                                    |

The S3 variables are not in `.env.example`; add them yourself. `.flaskenv`
already sets `FLASK_APP=app`, `FLASK_DEBUG=true`, and `FLASK_RUN_PORT=8000`.

With `DATABASE_URL=sqlite:///dev.db`, Flask-SQLAlchemy creates the database at
`instance/dev.db`. The `instance/` folder is gitignored.

### 4. Database migrations and seed data

```bash
pipenv shell
flask db upgrade
flask seed all
```

To clear seed data, run `flask seed undo`.

### 5. Run the backend

```bash
flask run
```

The API runs at http://127.0.0.1:8000.

### 6. Run the frontend

In a second terminal:

```bash
cd react-vite
npm install
npm run dev
```

The Vite dev server proxies `/api` requests to the Flask server on port 8000.

### Production build

```bash
cd react-vite
npm run build
```

This writes the bundle to `react-vite/dist`, which Flask serves as its static
folder. `dist` is gitignored and is not committed.

## Project layout

```
app/            Flask app: API routes, models, forms, seeds
migrations/     Alembic migration scripts
react-vite/     React frontend
Dockerfile      Container build for deployment
```
