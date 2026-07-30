# use the official Python 3.11 slim image as the base — slim keeps the image size small
FROM python:3.11-slim

# set the working directory inside the container — all following commands run from here
WORKDIR /app

# copy requirements.txt first so Docker can cache this layer and skip reinstalling if it hasn't changed
COPY requirements.txt .

# install all Python dependencies without caching the pip download files to keep image size small
RUN pip install --no-cache-dir -r requirements.txt

# copy the Flask application code into the container
COPY app.py .

# tell Docker this container listens on port 5000 (documentation only, doesn't actually open the port)
EXPOSE 5000

# start the app using gunicorn — binds to all interfaces on port 5000, runs the app object from app.py
CMD ["gunicorn", "--bind", "0.0.0.0:5000", "app:app"]
