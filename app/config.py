import os


def _require_env(name):
    value = os.environ.get(name)
    if not value:
        raise RuntimeError(
            f"Required environment variable {name} is not set. "
            "Set it in .env (see .env.example).")
    return value


class Config:
    SECRET_KEY = _require_env('SECRET_KEY')
    FLASK_RUN_PORT = os.environ.get('FLASK_RUN_PORT')
    SQLALCHEMY_TRACK_MODIFICATIONS = False
    # SQLAlchemy only accepts postgresql:// but managed postgres add-ons
    # often hand out postgres:// urls, so normalize the scheme here.
    SQLALCHEMY_DATABASE_URI = _require_env('DATABASE_URL').replace(
        'postgres://', 'postgresql://')
    SQLALCHEMY_ECHO = False

    # Uploads pass through this app on their way to S3; cap request bodies.
    MAX_CONTENT_LENGTH = 8 * 1024 * 1024

    if os.environ.get('FLASK_ENV') == 'production':
        SESSION_COOKIE_SECURE = True
        SESSION_COOKIE_HTTPONLY = True
        SESSION_COOKIE_SAMESITE = 'Lax'
