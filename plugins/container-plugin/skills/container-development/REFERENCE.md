# Container Development Reference

Comprehensive reference for Docker multi-stage builds, 12-factor app principles, security best practices, Skaffold workflows, and Docker Compose patterns.

## Table of Contents

- [Multi-Stage Build Patterns](#multi-stage-build-patterns)
- [12-Factor App Principles](#12-factor-app-principles)
- [Security Best Practices](#security-best-practices)
- [Skaffold Workflows](#skaffold-workflows)
- [Docker Compose Patterns](#docker-compose-patterns)
- [Performance Optimization](#performance-optimization)
- [Advanced Dockerfile Patterns](#advanced-dockerfile-patterns)

---

## Multi-Stage Build Patterns

Multi-stage builds separate build-time dependencies from runtime, dramatically reducing image sizes (60-95% reduction typical).

### Generic Multi-Stage Template

The annotated builder/runtime template is [references/multi-stage-template.md](references/multi-stage-template.md).

### Language-Specific Examples

For detailed multi-stage build patterns optimized for specific languages:
- **Go**: See `go-containers` skill - scratch/distroless patterns
- **Node.js**: See `nodejs-containers` skill - npm/yarn/pnpm patterns
- **Python**: See `python-containers` skill - uv/poetry/pip patterns

### Optimized Layer Caching

```dockerfile
# Bad: Invalidates cache on any file change
FROM node:24-alpine
WORKDIR /app
COPY . .
RUN npm install

# Good: Cache dependencies separately
FROM node:24-alpine
WORKDIR /app
# Copy only dependency files first
COPY package*.json ./
RUN npm ci --omit=dev
# Copy application code last
COPY . .
CMD ["node", "index.js"]
```

### Build-Time Variables

```dockerfile
FROM alpine:3.24 AS builder

# Build arguments
ARG VERSION=latest
ARG BUILD_DATE
ARG VCS_REF

# Use build args for dynamic labels
LABEL org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.revision="${VCS_REF}"

# Conditional builds
ARG BUILD_ENV=production
RUN if [ "$BUILD_ENV" = "development" ]; then \
      apk add --no-cache git vim curl; \
    fi

# Build command:
# docker build \
#   --build-arg VERSION=1.2.3 \
#   --build-arg BUILD_DATE=$(date -u +"%Y-%m-%dT%H:%M:%SZ") \
#   --build-arg VCS_REF=$(git rev-parse --short HEAD) \
#   -t myapp:1.2.3 .
```

---

## OCI Container Labels

Label tables, Dockerfile and build-time forms, `docker/metadata-action`, inspection and
multi-arch annotations: [references/oci-labels.md](references/oci-labels.md).

---

## 12-Factor App Principles

### I. Codebase

```dockerfile
# Single codebase tracked in version control
FROM node:24-alpine

# Include git metadata for tracking
ARG VCS_REF
LABEL vcs.ref="${VCS_REF}"

WORKDIR /app
COPY . .
```

### II. Dependencies

```dockerfile
# Explicitly declare dependencies
FROM python:3.14-slim

# Use lock files for reproducible builds
COPY requirements.txt requirements-lock.txt ./
RUN pip install --no-cache-dir -r requirements-lock.txt

# Install the system libraries the app needs explicitly; never assume the base has them
RUN apt-get update && apt-get install -y --no-install-recommends \
    libpq5 \
    && rm -rf /var/lib/apt/lists/*
```

### III. Config

```dockerfile
# Store config in environment variables
FROM node:24-alpine

# Never hardcode config
# Bad: ENV DATABASE_URL=postgres://localhost/db
# Good: Pass at runtime via -e or docker-compose

ENV NODE_ENV=production
# Config comes from runtime environment
CMD ["node", "server.js"]
```

```yaml
# docker-compose.yml
services:
  app:
    image: myapp
    environment:
      DATABASE_URL: ${DATABASE_URL}
      API_KEY: ${API_KEY}
    env_file:
      - .env
```

### IV. Backing Services

```dockerfile
# Treat backing services as attached resources
FROM node:24-alpine
WORKDIR /app

# Connect via environment variables
# DATABASE_URL, REDIS_URL, STORAGE_URL, etc.

COPY . .
CMD ["node", "server.js"]
```

```yaml
# docker-compose.yml
services:
  app:
    environment:
      DATABASE_URL: postgresql://postgres:password@db:5432/myapp  # gitleaks:allow
      REDIS_URL: redis://redis:6379
      S3_ENDPOINT: http://minio:9000

  db:
    image: postgres:16

  redis:
    image: redis:7-alpine

  minio:
    image: minio/minio
```

### V. Build, Release, Run

```dockerfile
# Strict separation of stages
# Build stage
FROM node:24-alpine AS build
WORKDIR /app
COPY . .
RUN npm ci && npm run build

# Release stage (immutable)
FROM node:24-alpine AS release
WORKDIR /app
COPY --from=build /app/dist ./dist
COPY --from=build /app/package*.json ./
RUN npm ci --omit=dev

# Run stage
FROM node:24-alpine
WORKDIR /app
COPY --from=release /app ./
USER node
CMD ["node", "dist/server.js"]
```

### VI. Processes

```dockerfile
# Execute as stateless processes
FROM python:3.14-slim

# Don't store state in the container
# Use external services for sessions, cache, etc.

WORKDIR /app
COPY . .

# Process should be stateless and share-nothing
CMD ["gunicorn", "--bind", "0.0.0.0:8000", "app:app"]
```

### VII. Port Binding

```dockerfile
# Export services via port binding
FROM node:24-alpine
WORKDIR /app

# Expose port for binding
EXPOSE 3000

# App binds to port at runtime
ENV PORT=3000
CMD ["node", "server.js"]
```

### VIII. Concurrency

```dockerfile
# Scale out via the process model
FROM node:24-alpine
WORKDIR /app

# Single process per container
# Scale horizontally with multiple containers
CMD ["node", "server.js"]
```

```yaml
# docker-compose.yml
services:
  web:
    image: myapp
    deploy:
      replicas: 3  # Scale horizontally
```

### IX. Disposability

```dockerfile
# Fast startup and graceful shutdown
FROM node:24-alpine
WORKDIR /app
COPY . .

# SIGTERM is the default stop signal. `docker stop` sends SIGKILL 10 seconds later,
# Kubernetes after terminationGracePeriodSeconds (30 by default)
STOPSIGNAL SIGTERM
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s \
  CMD node healthcheck.js

CMD ["node", "server.js"]
```

```javascript
// Graceful shutdown handler
process.on('SIGTERM', () => {
  console.log('SIGTERM received, closing server...');
  server.close(() => {
    console.log('Server closed');
    process.exit(0);
  });
});
```

### X. Dev/Prod Parity

```dockerfile
# Use same image for dev and prod
FROM node:24-alpine AS base
WORKDIR /app
COPY package*.json ./
RUN npm ci

# Development
FROM base AS development
ENV NODE_ENV=development
COPY . .
CMD ["npm", "run", "dev"]

# Production
FROM base AS production
ENV NODE_ENV=production
COPY . .
RUN npm run build
USER node
CMD ["node", "dist/server.js"]
```

```yaml
# docker-compose.dev.yml
services:
  app:
    build:
      target: development
    volumes:
      - .:/app
      - /app/node_modules

# docker-compose.prod.yml
services:
  app:
    build:
      target: production
```

### XI. Logs

```dockerfile
# Treat logs as event streams
FROM node:24-alpine
WORKDIR /app

# Write to stdout/stderr, not files
# Container runtime handles log aggregation
CMD ["node", "server.js"]
```

```javascript
// Log to stdout/stderr
console.log('INFO: Server started');
console.error('ERROR: Database connection failed');

// Use structured logging
const logger = pino();
logger.info({ userId: 123 }, 'User logged in');
```

### XII. Admin Processes

```dockerfile
# Run admin tasks as one-off processes
FROM python:3.14-slim
WORKDIR /app

# Same image for app and admin tasks
COPY . .

# Default command
CMD ["gunicorn", "app:app"]

# Run admin task:
# docker run myapp python manage.py migrate
# docker run myapp python manage.py shell
```

---

## Security Best Practices

### Minimal Base Images

| Base | Unpacked size | Shell |
|------|---------------|-------|
| `gcr.io/distroless/static-debian13` | about 7 MB | no |
| `alpine:3` | about 13 MB | yes |
| `debian:13-slim` | about 120 MB | yes |

Distroless images run as **root** unless the tag says otherwise: `:latest` has user 0,
`:nonroot` has user 65532.

```dockerfile
# Distroless for a static Go binary
FROM gcr.io/distroless/static-debian13:nonroot
COPY --from=builder /app/main /
CMD ["/main"]
```

Node.js and Python on distroless: see the `nodejs-containers` and `python-containers` skills.

### Non-Root User

```dockerfile
# Always run as non-root user
FROM alpine:3.24

# Create non-root user
RUN addgroup -g 1000 appuser && \
    adduser -D -u 1000 -G appuser appuser

WORKDIR /app
COPY --chown=appuser:appuser . .

# Switch to non-root
USER appuser

CMD ["./app"]
```

### Secret Management

```dockerfile
# NEVER include secrets in image
# Bad:
# COPY .env .
# ENV API_KEY=secret123

# Good: Use build secrets (BuildKit)
# docker build --secret id=npmrc,src=$HOME/.npmrc .

FROM node:24-alpine
WORKDIR /app

# Mount secret during build
RUN --mount=type=secret,id=npmrc,dst=/root/.npmrc \
    npm ci

# Or use runtime secrets
CMD ["node", "server.js"]
# Pass at runtime: docker run -e API_KEY=$API_KEY myapp
```

### Image Scanning

```bash
# Scan with Trivy
docker run --rm -v /var/run/docker.sock:/var/run/docker.sock \
  aquasec/trivy image myapp:latest

# Scan with Grype
grype myapp:latest

# Scan with Docker Scout
docker scout cves myapp:latest

# CI/CD Integration
docker build -t myapp:$VERSION .
trivy image --exit-code 1 --severity HIGH,CRITICAL myapp:$VERSION
```

### Vulnerability Management

```dockerfile
# Keep base images updated
FROM node:24-alpine

# Update packages
RUN apk upgrade --no-cache

# Or pin a full version and let a bot bump it
FROM node:24.24.0-alpine3.24
```

### Read-Only Filesystem

```dockerfile
FROM alpine:3.24
RUN adduser -D appuser
USER appuser
WORKDIR /app
COPY --chown=appuser:appuser . .

# Create writable temp directory
VOLUME /tmp

CMD ["./app"]
```

```yaml
# docker-compose.yml
services:
  app:
    image: myapp
    read_only: true
    tmpfs:
      - /tmp
      - /var/run
```

### Security Scanning in CI

```yaml
# .github/workflows/security.yml
name: Security Scan
on: [push]

jobs:
  scan:
    runs-on: ubuntu-latest
    permissions:
      contents: read
      security-events: write  # upload-sarif
    steps:
      - uses: actions/checkout@v4.4.0

      - name: Build image
        run: docker build -t myapp:${{ github.sha }} .

      - name: Run Trivy scanner
        uses: aquasecurity/trivy-action@v0.36.0
        with:
          image-ref: myapp:${{ github.sha }}
          format: 'sarif'
          output: 'trivy-results.sarif'
          severity: 'CRITICAL,HIGH'

      - name: Upload results
        uses: github/codeql-action/upload-sarif@v2.28.1
        with:
          sarif_file: 'trivy-results.sarif'
```

---

## Skaffold Workflows

In the v4 schemas the manifest list is the top-level `manifests.rawYaml`. The older
`deploy.kubectl.manifests` is rejected with `field manifests not found`. Check a file with
`skaffold diagnose --yaml-only`; `skaffold fix` converts a file that still has a v2 `apiVersion`.

### Basic skaffold.yaml

```yaml
apiVersion: skaffold/v4beta14
kind: Config
metadata:
  name: myapp

build:
  artifacts:
    - image: myapp
      docker:
        dockerfile: Dockerfile
        buildArgs:
          VERSION: "{{.VERSION}}"

manifests:
  rawYaml:
    - k8s/*.yaml

portForward:
  - resourceType: service
    resourceName: myapp
    port: 8080
    localPort: 8080
```

### Development Workflow

```yaml
# skaffold.yaml
apiVersion: skaffold/v4beta14
kind: Config

build:
  artifacts:
    - image: myapp
      sync:
        manual:
          - src: "src/**/*.js"
            dest: /app   # the whole relative path is kept: /app/src/...
      docker:
        dockerfile: Dockerfile.dev

manifests:
  rawYaml:
    - k8s/dev/*.yaml

profiles:
  - name: dev
    activation:
      - command: dev
    patches:
      - op: add
        path: /build/artifacts/0/docker/target
        value: development
```

```bash
# Start development mode
skaffold dev

# Debug mode
skaffold debug

# Run once
skaffold run

# Cleanup
skaffold delete
```

### Multi-Service Setup

```yaml
apiVersion: skaffold/v4beta14
kind: Config

build:
  artifacts:
    - image: frontend
      context: ./frontend
      docker:
        dockerfile: Dockerfile

    - image: backend
      context: ./backend
      docker:
        dockerfile: Dockerfile

    - image: worker
      context: ./worker
      docker:
        dockerfile: Dockerfile

manifests:
  rawYaml:
    - k8s/frontend/*.yaml
    - k8s/backend/*.yaml
    - k8s/worker/*.yaml
```

### Profiles for Different Environments

```yaml
apiVersion: skaffold/v4beta14
kind: Config

build:
  artifacts:
    - image: myapp

manifests:
  rawYaml:
    - k8s/base/*.yaml

profiles:
  - name: dev
    build:
      artifacts:
        - image: myapp
          docker:
            target: development
    manifests:
      rawYaml:
        - k8s/base/*.yaml
        - k8s/dev/*.yaml

  - name: staging
    build:
      googleCloudBuild: {}
    manifests:
      rawYaml:
        - k8s/base/*.yaml
        - k8s/staging/*.yaml

  - name: prod
    build:
      googleCloudBuild: {}
    manifests:
      rawYaml:
        - k8s/base/*.yaml
        - k8s/prod/*.yaml
```

```bash
# Use specific profile
skaffold dev -p dev
skaffold run -p staging
skaffold run -p prod
```

---

## Docker Compose Patterns

### Multi-Service Application

```yaml
services:
  frontend:
    build:
      context: ./frontend
      dockerfile: Dockerfile
    ports:
      - "3000:3000"
    environment:
      - API_URL=http://backend:8000
    depends_on:
      - backend
    networks:
      - app-network

  backend:
    build:
      context: ./backend
      dockerfile: Dockerfile
    ports:
      - "8000:8000"
    environment:
      - DATABASE_URL=postgresql://postgres:password@db:5432/myapp  # gitleaks:allow
      - REDIS_URL=redis://redis:6379
    depends_on:
      db:
        condition: service_healthy
      redis:
        condition: service_started
    networks:
      - app-network
    volumes:
      - ./backend:/app

  db:
    image: postgres:16-alpine
    environment:
      POSTGRES_DB: myapp
      POSTGRES_USER: postgres
      POSTGRES_PASSWORD: password
    volumes:
      - postgres-data:/var/lib/postgresql/data
    healthcheck:
      test: ["CMD-SHELL", "pg_isready -U postgres"]
      interval: 10s
      timeout: 5s
      retries: 5
    networks:
      - app-network

  redis:
    image: redis:7-alpine
    volumes:
      - redis-data:/data
    networks:
      - app-network

volumes:
  postgres-data:
  redis-data:

networks:
  app-network:
    driver: bridge
```

### Development vs Production

```yaml
# docker-compose.yml (base)
services:
  app:
    build:
      context: .
      dockerfile: Dockerfile
    environment:
      NODE_ENV: ${NODE_ENV:-production}

# docker-compose.dev.yml (development overrides)
services:
  app:
    build:
      target: development
    volumes:
      - .:/app
      - /app/node_modules
    environment:
      NODE_ENV: development
      DEBUG: "app:*"
    command: npm run dev

# docker-compose.prod.yml (production overrides)
services:
  app:
    build:
      target: production
    restart: always
    environment:
      NODE_ENV: production
```

```bash
# Development
docker compose -f docker-compose.yml -f docker-compose.dev.yml up

# Production
docker compose -f docker-compose.yml -f docker-compose.prod.yml up -d
```

### Health Checks

```yaml
services:
  web:
    image: nginx:alpine
    healthcheck:
      test: ["CMD", "wget", "--quiet", "--tries=1", "--spider", "http://localhost/health"]
      interval: 30s
      timeout: 10s
      retries: 3
      start_period: 40s

  api:
    image: myapi
    healthcheck:
      test: ["CMD-SHELL", "curl -f http://localhost:8000/health || exit 1"]
      interval: 30s
      timeout: 10s
      retries: 3
```

### Resource Limits

```yaml
services:
  app:
    image: myapp
    deploy:
      resources:
        limits:
          cpus: '2'
          memory: 2G
        reservations:
          cpus: '0.5'
          memory: 512M
      restart_policy:
        condition: on-failure
        delay: 5s
        max_attempts: 3
```

---

## Performance Optimization

### Layer Caching Strategy

```dockerfile
# Optimize layer order for caching
FROM node:24-alpine

WORKDIR /app

# 1. Copy and install system dependencies (rarely changes)
RUN apk add --no-cache python3 make g++

# 2. Copy dependency manifests (changes occasionally)
COPY package*.json ./

# 3. Install dependencies, including the devDependencies the build needs
#    (cached unless manifests change)
RUN npm ci

# 4. Copy source code (changes frequently)
COPY . .

# 5. Build (only runs if source changes)
RUN npm run build

CMD ["node", "dist/server.js"]
```

### .dockerignore Best Practices

A comprehensive `.dockerignore` file reduces build context size, speeds up builds, and prevents sensitive files from entering images.

#### Universal Exclusions

```
# Version control
.git
.gitignore
.gitattributes
.hg

# IDE and editors
.vscode/
.idea/
*.swp
*.swo
*~
.DS_Store
.project
.settings/
*.sublime-project
*.sublime-workspace

# Documentation (unless needed in image)
README.md
*.md
docs/
LICENSE
CONTRIBUTING.md

# CI/CD
.github/
.gitlab-ci.yml
.travis.yml
.circleci/
Jenkinsfile
azure-pipelines.yml

# Environment and secrets
.env
.env.*
*.env
secrets/
credentials/
*.key
*.pem
*.crt

# Docker files
Dockerfile*
docker-compose*.yml
.dockerignore

# Build artifacts
dist/
build/
out/
bin/
target/
tmp/
temp/

# Logs
*.log
logs/
npm-debug.log*
yarn-debug.log*
yarn-error.log*

# Test coverage
coverage/
.nyc_output/
*.cover
htmlcov/
```

#### Language-Specific Additions

The `nodejs-containers`, `python-containers` and `go-containers` skills each carry a complete
`.dockerignore` in their REFERENCE.md.

A `#` starts a comment only at the beginning of a line. `yarn.lock  # only if using npm` is
read as one pattern and ignores nothing.

#### Impact on Build Performance

| Build Context | Without .dockerignore | With .dockerignore | Improvement |
|---------------|----------------------|-------------------|-------------|
| **Node.js project** | 450MB (node_modules) | 12MB | 97% reduction |
| **Python project** | 180MB (venv, pycache) | 8MB | 96% reduction |
| **Go project** | 95MB (vendor, .git) | 2MB | 98% reduction |

**Build time improvements:**
- Initial build: 15-30% faster
- Subsequent builds: 40-60% faster (better cache hits)

### BuildKit Optimizations

```dockerfile
# syntax=docker/dockerfile:1

FROM node:24-alpine

# Enable BuildKit cache mounts
RUN --mount=type=cache,target=/root/.npm \
    npm install -g npm@latest

WORKDIR /app

# Cache npm modules
RUN --mount=type=bind,source=package.json,target=package.json \
    --mount=type=bind,source=package-lock.json,target=package-lock.json \
    --mount=type=cache,target=/root/.npm \
    npm ci --omit=dev

COPY . .
CMD ["node", "server.js"]
```

BuildKit has been the default builder since Docker Engine 23; `DOCKER_BUILDKIT=1` is only
needed on older engines.

### Image Size Reduction

```dockerfile
# Use multi-stage to remove build dependencies
FROM node:24 AS builder
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npm run build && npm prune --omit=dev

# Minimal runtime image
FROM node:24-alpine
WORKDIR /app
COPY --from=builder /app/dist ./dist
COPY --from=builder /app/node_modules ./node_modules
COPY package.json ./
USER node
CMD ["node", "dist/server.js"]
```

```bash
# Compare image sizes
docker images

# Analyze image layers
docker history myapp:latest

# Use dive to explore image
dive myapp:latest
```

---

## Advanced Dockerfile Patterns

### Health Checks

```dockerfile
FROM node:24-alpine
WORKDIR /app
COPY . .

# Built-in health check
HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD node healthcheck.js || exit 1

CMD ["node", "server.js"]
```

```javascript
// healthcheck.js
const http = require('http');

const options = {
  host: 'localhost',
  port: 3000,
  path: '/health',
  timeout: 2000
};

const req = http.request(options, (res) => {
  process.exit(res.statusCode === 200 ? 0 : 1);
});

req.on('error', () => process.exit(1));
req.end();
```

### Signal Handling

```dockerfile
FROM node:24-alpine
WORKDIR /app

# Use tini as init system
RUN apk add --no-cache tini
ENTRYPOINT ["/sbin/tini", "--"]

COPY . .
CMD ["node", "server.js"]
```

### Logging Configuration

```dockerfile
FROM python:3.14-slim
WORKDIR /app

# Log to stdout/stderr
ENV PYTHONUNBUFFERED=1

# Configure logging
COPY logging.conf /etc/logging.conf
ENV LOG_CONFIG=/etc/logging.conf

COPY . .
CMD ["python", "app.py"]
```

### Development Tools Integration

```dockerfile
# Multi-target for dev tools
FROM node:24-alpine AS base
WORKDIR /app
COPY package*.json ./
RUN npm ci

FROM base AS development
# Development tools
RUN npm install -g nodemon
COPY . .
CMD ["nodemon", "server.js"]

FROM base AS production
COPY . .
USER node
CMD ["node", "server.js"]
```

---

## Additional Resources

- **Docker Documentation**: https://docs.docker.com/
- **Dockerfile Best Practices**: https://docs.docker.com/build/building/best-practices/
- **12-Factor App**: https://12factor.net/
- **Skaffold Documentation**: https://skaffold.dev/docs/
- **Docker Compose Documentation**: https://docs.docker.com/compose/
- **Container Security**: https://cheatsheetseries.owasp.org/cheatsheets/Docker_Security_Cheat_Sheet.html
