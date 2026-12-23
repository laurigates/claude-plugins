# configure-dockerfile Reference

Dockerfile templates for `/configure:dockerfile` and `/configure:container`.
Replace `OWNER/REPO`, the vendor, the port and the health path with the
project's own.

## Frontend (Node build, nginx runtime)

```dockerfile
FROM node:26-alpine AS build

ARG VITE_SENTRY_DSN

WORKDIR /app

COPY package*.json ./
RUN --mount=type=cache,target=/root/.npm npm ci

COPY . .
RUN --mount=type=cache,target=/root/.npm \
    --mount=type=cache,target=/app/node_modules/.vite \
    --mount=type=secret,id=sentry_auth_token,env=SENTRY_AUTH_TOKEN \
    npm run build

FROM nginxinc/nginx-unprivileged:1.30-alpine

# OCI labels for GHCR integration
LABEL org.opencontainers.image.source="https://github.com/OWNER/REPO" \
      org.opencontainers.image.description="Production frontend application" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.vendor="Your Organization"

# Dynamic labels via build args
ARG VERSION=dev
ARG BUILD_DATE
ARG VCS_REF
LABEL org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.revision="${VCS_REF}"

COPY --from=build /app/dist /usr/share/nginx/html
COPY nginx/default.conf.template /etc/nginx/templates/

USER 101

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget --no-verbose --tries=1 --spider http://127.0.0.1:8080/health || exit 1
```

`nginx/default.conf.template` (nginx renders it into `conf.d/default.conf` at
start; only defined environment variables are substituted, so `$uri` survives):

```nginx
server {
    listen 8080;
    root /usr/share/nginx/html;

    location = /health {
        access_log off;
        default_type text/plain;
        return 200 "ok\n";
    }

    location / {
        try_files $uri $uri/ /index.html;
    }
}
```

- **Why the unprivileged image.** The official `nginx` image starts as root:
  its `conf.d` is root-owned, so with another `USER` the entrypoint reports it
  as not writable and skips the template, and its pid file is in `/run`.
  `nginxinc/nginx-unprivileged` runs as UID 101, listens on 8080 and keeps its
  pid and temp files in `/tmp`.
- **`npm ci` installs devDependencies on purpose.** The build needs them; the
  runtime stage copies only `dist`, so they never reach the final image.
- **Secrets are mounted, not passed as `ARG`.** A build arg is recorded in the
  image history. Build with
  `docker build --secret id=sentry_auth_token,env=SENTRY_AUTH_TOKEN .`, or the
  `secrets:` input of `docker/build-push-action`. `VITE_*` values end up in the
  browser bundle anyway, so an `ARG` is fine for those.
- **The health check uses `127.0.0.1`.** `localhost` can resolve to `::1`, and
  this server listens on IPv4 only.

## Python Service

```dockerfile
FROM python:3.14-slim AS builder

WORKDIR /app

RUN pip install --no-cache-dir uv

COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project

FROM python:3.14-slim

# OCI labels for GHCR integration
LABEL org.opencontainers.image.source="https://github.com/OWNER/REPO" \
      org.opencontainers.image.description="Production Python API server" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.vendor="Your Organization"

ARG VERSION=dev
ARG BUILD_DATE
ARG VCS_REF
LABEL org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.revision="${VCS_REF}"

RUN groupadd -g 1001 appgroup && \
    useradd -u 1001 -g appgroup -s /bin/false appuser

WORKDIR /app

COPY --from=builder /app/.venv /app/.venv
COPY --chown=appuser:appgroup . .

ENV PATH="/app/.venv/bin:$PATH" \
    PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

USER 1001

EXPOSE 8000

HEALTHCHECK --interval=30s --timeout=3s --start-period=10s --retries=3 \
  CMD python -c "import urllib.request; urllib.request.urlopen('http://127.0.0.1:8000/health')" || exit 1

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
```

- **`--no-install-project`** installs only the dependencies. Without it,
  `uv sync` also builds the project itself when `pyproject.toml` has a
  `[build-system]`, and fails because the source is not copied yet. The
  template runs the app from the copied source.
- **The health check uses Python** because `python:*-slim` ships neither `curl`
  nor `wget`.

## Go (scratch)

```dockerfile
FROM golang:1.26-alpine AS builder

WORKDIR /app

COPY go.mod go.sum ./
RUN go mod download

COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build -ldflags="-s -w" -o /app/server ./cmd/server

FROM scratch

LABEL org.opencontainers.image.source="https://github.com/OWNER/REPO" \
      org.opencontainers.image.description="Production Go service" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.vendor="Your Organization"

COPY --from=builder /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/

COPY --from=builder /app/server /server

USER 1001:1001

EXPOSE 8080

ENTRYPOINT ["/server"]
```

`scratch` has no shell or `wget`, so a `HEALTHCHECK` can only run the binary
itself. Add one when the server has a probe mode
(`HEALTHCHECK CMD ["/server", "-healthcheck"]`); otherwise report HEALTHCHECK as
SKIP and rely on the orchestrator's probes.
