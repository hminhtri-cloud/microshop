FROM node:24-bookworm-slim AS frontend
WORKDIR /src

COPY frontend/package.json frontend/package-lock.json ./
RUN npm ci --include=dev --include=optional

COPY frontend/ ./
RUN npm run build

FROM python:3.12-slim-bookworm
ENV PYTHONDONTWRITEBYTECODE=1 PYTHONUNBUFFERED=1

RUN apt-get update \
    && apt-get install -y --no-install-recommends nginx \
    && rm -rf /var/lib/apt/lists/* /etc/nginx/sites-enabled/default \
    && ln -sf /dev/stdout /var/log/nginx/access.log \
    && ln -sf /dev/stderr /var/log/nginx/error.log

COPY services/auth-service/requirements.txt /opt/microshop/auth-service/
COPY services/product-service/requirements.txt /opt/microshop/product-service/
COPY services/order-service/requirements.txt /opt/microshop/order-service/

# Isolate each service's dependencies, matching its standalone Dockerfile.
RUN set -eu; \
    for service in auth-service product-service order-service; do \
      service_dir="/opt/microshop/$service"; \
      python -m venv "$service_dir/venv"; \
      "$service_dir/venv/bin/pip" install --no-cache-dir --timeout 120 --retries 10 \
        -r "$service_dir/requirements.txt"; \
    done

COPY services/auth-service/app/ /opt/microshop/auth-service/app/
COPY services/product-service/app/ /opt/microshop/product-service/app/
COPY services/order-service/app/ /opt/microshop/order-service/app/
COPY --from=frontend /src/dist/ /usr/share/nginx/html/
COPY frontend/nginx.conf /etc/nginx/conf.d/microshop.conf

EXPOSE 80 8000
CMD ["nginx", "-g", "daemon off;"]
