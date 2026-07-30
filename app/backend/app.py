import os                                          # used to read environment variables like DATABASE_URL
import json                                        # used to convert task data to/from string for Redis storage
import redis                                       # Redis client library to connect to ElastiCache
from flask import Flask, request, jsonify          # Flask core: app factory, request data, JSON responses
from flask_sqlalchemy import SQLAlchemy            # ORM to interact with PostgreSQL using Python classes
from flask_cors import CORS                        # allows the frontend (different origin) to call this API

app = Flask(__name__)                              # create the Flask application instance
CORS(app)                                          # enable cross-origin requests so the frontend can talk to this API

app.config["SQLALCHEMY_DATABASE_URI"] = os.getenv("DATABASE_URL")        # read the PostgreSQL connection string from environment
app.config["SQLALCHEMY_TRACK_MODIFICATIONS"] = False                      # disable modification tracking to save memory

db = SQLAlchemy(app)                               # initialise SQLAlchemy and bind it to the Flask app

cache = redis.Redis(                               # create a Redis connection using environment variables
    host=os.getenv("REDIS_HOST", "localhost"),     # Redis host — comes from ElastiCache endpoint in production
    port=int(os.getenv("REDIS_PORT", 6379)),       # Redis port — default is 6379
    decode_responses=True                          # automatically decode bytes to strings so we don't have to do it manually
)

CACHE_KEY = "tasks"                                # the key name used to store/retrieve the tasks list in Redis

class Task(db.Model):                              # define the Task table as a Python class
    id = db.Column(db.Integer, primary_key=True)   # auto-incrementing integer ID, unique per task
    title = db.Column(db.String(200), nullable=False)  # task title, max 200 characters, cannot be empty
    done = db.Column(db.Boolean, default=False)    # whether the task is completed, defaults to false

    def to_dict(self):                             # helper method to convert a Task object to a plain dictionary
        return {"id": self.id, "title": self.title, "done": self.done}  # returns id, title, done as a dict

with app.app_context():                            # push an application context so db operations work outside a request
    db.create_all()                                # create the tasks table in PostgreSQL if it doesn't already exist

@app.route("/tasks", methods=["GET"])              # handle GET /tasks — returns all tasks
def get_tasks():
    cached = cache.get(CACHE_KEY)                  # check if tasks are already stored in Redis
    if cached:                                     # if Redis has the data, return it immediately without hitting the database
        return jsonify(json.loads(cached))         # convert the JSON string back to a list and return it
    tasks = [t.to_dict() for t in Task.query.all()]   # no cache hit — query all tasks from PostgreSQL
    cache.setex(CACHE_KEY, 60, json.dumps(tasks))  # store the result in Redis for 60 seconds to cache it
    return jsonify(tasks)                          # return the tasks list as a JSON response

@app.route("/tasks", methods=["POST"])             # handle POST /tasks — creates a new task
def create_task():
    data = request.get_json()                      # parse the JSON body sent by the frontend
    task = Task(title=data["title"])               # create a new Task object with the provided title
    db.session.add(task)                           # stage the new task to be saved
    db.session.commit()                            # write the new task to PostgreSQL
    cache.delete(CACHE_KEY)                        # invalidate the cache so the next GET fetches fresh data
    return jsonify(task.to_dict()), 201            # return the created task with HTTP 201 Created status

@app.route("/tasks/<int:task_id>", methods=["PUT"])   # handle PUT /tasks/<id> — updates an existing task
def update_task(task_id):
    task = Task.query.get_or_404(task_id)          # fetch the task by ID, return 404 if not found
    data = request.get_json()                      # parse the JSON body with updated fields
    task.title = data.get("title", task.title)     # update title if provided, otherwise keep existing
    task.done = data.get("done", task.done)        # update done status if provided, otherwise keep existing
    db.session.commit()                            # save the changes to PostgreSQL
    cache.delete(CACHE_KEY)                        # invalidate the cache so the next GET reflects the update
    return jsonify(task.to_dict())                 # return the updated task as JSON

@app.route("/tasks/<int:task_id>", methods=["DELETE"])  # handle DELETE /tasks/<id> — deletes a task
def delete_task(task_id):
    task = Task.query.get_or_404(task_id)          # fetch the task by ID, return 404 if not found
    db.session.delete(task)                        # mark the task for deletion
    db.session.commit()                            # remove the task from PostgreSQL
    cache.delete(CACHE_KEY)                        # invalidate the cache so the deleted task no longer appears
    return "", 204                                 # return empty response with HTTP 204 No Content

@app.route("/health")                              # handle GET /health — used by Kubernetes liveness probe
def health():
    return jsonify({"status": "ok"})               # return a simple ok response to confirm the app is running

if __name__ == "__main__":                         # only runs when executing the file directly, not via gunicorn
    app.run(host="0.0.0.0", port=5000)             # start the dev server, listen on all interfaces on port 5000
