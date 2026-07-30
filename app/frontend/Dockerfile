# use the lightweight nginx alpine image as the base — serves static files efficiently
FROM nginx:alpine

# copy the HTML file into the default nginx web root so it gets served at /
COPY index.html /usr/share/nginx/html/index.html

# replace the default nginx config with our custom one that adds the /api/ proxy rule
COPY nginx.conf /etc/nginx/conf.d/default.conf

# tell Docker this container listens on port 80 (standard HTTP port)
EXPOSE 80
