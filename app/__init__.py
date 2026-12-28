import os
from flask import Flask, render_template, request, session, redirect
from flask_migrate import Migrate
from flask_wtf.csrf import CSRFProtect
from werkzeug.middleware.proxy_fix import ProxyFix
from flask_login import LoginManager
from .seeds import seed_commands
from .config import Config

from .models import db, User

from .api.user_routes import user_routes
from .api.auth_routes import auth_routes
from .api.image_routes import image_routes
from .api.collection_routes import collection_routes
from .api.comment_routes import comment_routes

app = Flask(__name__, static_folder='../react-vite/dist', static_url_path='/')

# Setup login manager
login = LoginManager(app)
login.login_view = 'auth.unauthorized'


@login.user_loader
def load_user(id):
    return db.session.get(User, int(id))


# Tell flask about our seed commands
app.cli.add_command(seed_commands)

app.config.from_object(Config)
app.register_blueprint(user_routes, url_prefix='/api/users')
app.register_blueprint(auth_routes, url_prefix='/api/auth')
app.register_blueprint(image_routes, url_prefix='/api/images')
app.register_blueprint(collection_routes, url_prefix='/api/collections')
app.register_blueprint(comment_routes, url_prefix="/api/comments")
db.init_app(app)
Migrate(app, db)

# Application Security
CSRFProtect(app)

# Behind CloudFront + nginx: both append to X-Forwarded-For (hence x_for=2);
# nginx sets X-Forwarded-Proto and X-Forwarded-Host once each.
app.wsgi_app = ProxyFix(app.wsgi_app, x_for=2, x_proto=1, x_host=1)


# In production, redirect any plain-http request to https. ProxyFix has
# already resolved the real scheme from X-Forwarded-Proto, so
# request.is_secure is the single source of truth.
@app.before_request
def https_redirect():
    if os.environ.get('FLASK_ENV') == 'production':
        if not request.is_secure:
            url = request.url.replace('http://', 'https://', 1)
            code = 301
            return redirect(url, code=code)


@app.route("/api/docs")
def api_help():
    """
    Returns all API routes and their doc strings
    """
    acceptable_methods = ['GET', 'POST', 'PUT', 'PATCH', 'DELETE']
    route_list = { rule.rule: [[ method for method in rule.methods if method in acceptable_methods ],
                    app.view_functions[rule.endpoint].__doc__ ]
                    for rule in app.url_map.iter_rules() if rule.endpoint != 'static' }
    return route_list


@app.route('/', defaults={'path': ''})
@app.route('/<path:path>')
def react_root(path):
    """
    This route will direct to the public directory in our
    react builds in the production environment for favicon
    or index.html requests
    """
    if path.startswith('api/'):
        return {'errors': {'message': 'Not Found'}}, 404
    if path == 'favicon.ico':
        return app.send_from_directory('public', 'favicon.ico')
    return app.send_static_file('index.html')


@app.errorhandler(404)
def not_found(e):
    # API clients get JSON. Everything else gets the React app when this
    # server has a build to serve (the demo API container does not).
    if request.path.startswith('/api/'):
        return {'errors': {'message': 'Not Found'}}, 404
    index = os.path.join(app.static_folder, 'index.html')
    if os.path.exists(index):
        return app.send_static_file('index.html')
    return {'errors': {'message': 'Not Found'}}, 404
