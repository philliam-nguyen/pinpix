from flask import Blueprint, jsonify
from flask_login import login_required
from app.models import db, User

user_routes = Blueprint('users', __name__)


@user_routes.route('/')
@login_required
def users():
    """
    Query for all users and returns them in a list of user dictionaries
    """
    users = User.query.all()
    return {'users': [user.to_public_dict() for user in users]}


@user_routes.route('/<int:id>')
@login_required
def user(id):
    """
    Query for a user by id and returns that user in a dictionary
    """
    user = db.session.get(User, id)
    if not user:
        return {"error": "User not found"}, 404
    return user.to_public_dict()

@user_routes.route('/username/<string:username>')
@login_required
def username(username):
    """
    Query for a user by username and returns that user in a dictionary
    """
    user = User.query.filter(User.username == username).first()
    if not user:
        return {"error": "User not found"}, 404
    return user.to_public_dict()
