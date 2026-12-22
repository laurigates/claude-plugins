# Python Container Optimization - Reference

Detailed reference material for Python container optimization patterns.

## The Optimization Steps

| Step | What it removes | `python:3.14` base, unpacked |
|------|-----------------|------------------------------|
| Full base | (starting point) | about 1 GB: Debian with compilers and headers |
| Slim base | Compilers, headers, documentation | 125 MB |
| Multi-stage with a virtual environment | Build tools, caches and lock files that the build added | 125 MB plus the virtual environment |

What remains after the last step is the application's own dependencies. Measure the
result with `docker history`.

### Multi-Stage with a Virtual Environment

```dockerfile
# Build stage
FROM python:3.14-slim AS builder
WORKDIR /app

COPY --from=ghcr.io/astral-sh/uv:0.14.0 /uv /bin/
ENV UV_LINK_MODE=copy UV_COMPILE_BYTECODE=1

COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project

COPY . .

# Runtime stage
FROM python:3.14-slim
WORKDIR /app

# Create non-root user
RUN addgroup --gid 1001 appgroup && \
    adduser --uid 1001 --gid 1001 --disabled-password appuser

# Copy virtual environment
COPY --from=builder --chown=appuser:appgroup /app/.venv /app/.venv
COPY --chown=appuser:appgroup . .

ENV PATH="/app/.venv/bin:$PATH"
USER appuser

CMD ["python", "-m", "myapp"]
```

`--no-install-project` installs only the dependencies, so the layer stays cached until
the lock file changes. It is also required here: without it uv builds the project, and
the source is not in the image yet. The examples start the app from its source
directory. To install the project itself (console scripts, a `src/` layout), run
`uv sync --frozen --no-dev --no-editable` after `COPY . .` in the builder; the default
editable install points at `/app/src` and breaks when only `.venv` is copied.

## Package Manager Patterns

### poetry

```dockerfile
FROM python:3.14-slim AS builder
WORKDIR /app

# Install poetry
RUN pip install --no-cache-dir poetry

# Configure poetry to create venv in project
ENV POETRY_VIRTUALENVS_IN_PROJECT=1 \
    POETRY_NO_INTERACTION=1

COPY pyproject.toml poetry.lock ./
RUN poetry install --only=main --no-root

COPY . .
RUN poetry install --only=main

# Runtime
FROM python:3.14-slim
COPY --from=builder /app/.venv /app/.venv
ENV PATH="/app/.venv/bin:$PATH"
```

### pip with requirements.txt

```dockerfile
FROM python:3.14-slim AS builder
WORKDIR /app

# Install to specific directory
COPY requirements.txt .
RUN pip install --no-cache-dir --prefix=/install -r requirements.txt

# Runtime
FROM python:3.14-slim
COPY --from=builder /install /usr/local
```

## Python-Specific .dockerignore

```
# Python artifacts
__pycache__/
*.py[cod]
*$py.class
*.so
.Python

# Virtual environments
venv/
env/
ENV/
.venv/
virtualenv/

# Distribution / packaging
build/
develop-eggs/
dist/
.eggs/
sdist/
wheels/
*.egg-info/
.installed.cfg
*.egg
MANIFEST

# Testing
.pytest_cache/
.tox/
.coverage
.coverage.*
htmlcov/
.hypothesis/
*.cover

# Type checking
.mypy_cache/
.pytype/
.pyre/
.pyright/

# Development
.vscode/
.idea/
*.swp
.DS_Store
.env
.env.*

# Documentation
# Keep README.md if pyproject.toml has readme = "README.md" and the image installs the project
*.md
!README.md
docs/

# CI/CD
.github/
.gitlab-ci.yml
Jenkinsfile

# Version control
.git
.gitignore

# Docker
Dockerfile*
docker-compose*.yml
.dockerignore

# Jupyter
.ipynb_checkpoints/
*.ipynb

# Database
*.db
*.sqlite

# Logs
*.log
logs/
```

## Handling C Extensions

### Packages without a Wheel

numpy, pandas, scipy, pillow and psycopg publish wheels that bring their own
libraries: they need no compiler and no apt packages. Use this pattern only when
`uv sync` starts compiling something.

```dockerfile
# Build stage - includes build tools
FROM python:3.14-slim AS builder
WORKDIR /app

# Install build dependencies
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    gcc \
    g++ \
    python3-dev \
    && rm -rf /var/lib/apt/lists/*

COPY --from=ghcr.io/astral-sh/uv:0.14.0 /uv /bin/
ENV UV_LINK_MODE=copy UV_COMPILE_BYTECODE=1
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project

# Runtime stage - only runtime libraries
FROM python:3.14-slim
WORKDIR /app

# Install only runtime dependencies (no compilers)
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    libpq5 \
    && rm -rf /var/lib/apt/lists/*

RUN addgroup --gid 1001 appgroup && \
    adduser --uid 1001 --gid 1001 --disabled-password appuser

COPY --from=builder --chown=appuser:appgroup /app/.venv /app/.venv
COPY --chown=appuser:appgroup app/ /app/app/

ENV PATH="/app/.venv/bin:$PATH"
USER appuser
CMD ["python", "-m", "app"]
```

### Database Drivers

| Driver | Build stage | Runtime stage |
|--------|-------------|---------------|
| `psycopg[binary]` | nothing | nothing (libpq is in the wheel) |
| `psycopg[c]` | `gcc libpq-dev` | `libpq5` |
| `mysqlclient` | `gcc pkg-config default-libmysqlclient-dev` | `libmariadb3` |

## Framework-Specific Patterns

### FastAPI / Uvicorn

```dockerfile
FROM python:3.14-slim AS builder
WORKDIR /app
COPY --from=ghcr.io/astral-sh/uv:0.14.0 /uv /bin/
ENV UV_LINK_MODE=copy UV_COMPILE_BYTECODE=1
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project
COPY . .

FROM python:3.14-slim
WORKDIR /app
RUN addgroup --gid 1001 appgroup && \
    adduser --uid 1001 --gid 1001 --disabled-password appuser

COPY --from=builder --chown=appuser:appgroup /app/.venv /app/.venv
COPY --chown=appuser:appgroup app/ /app/app/

ENV PATH="/app/.venv/bin:$PATH" \
    PYTHONUNBUFFERED=1

USER appuser
EXPOSE 8000

CMD ["uvicorn", "app.main:app", "--host", "0.0.0.0", "--port", "8000"]
```

### Django

```dockerfile
FROM python:3.14-slim AS builder
WORKDIR /app
COPY --from=ghcr.io/astral-sh/uv:0.14.0 /uv /bin/
ENV UV_LINK_MODE=copy UV_COMPILE_BYTECODE=1
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project
COPY . .

# Collect static files
RUN .venv/bin/python manage.py collectstatic --noinput

FROM python:3.14-slim
WORKDIR /app
RUN addgroup --gid 1001 appgroup && \
    adduser --uid 1001 --gid 1001 --disabled-password appuser

COPY --from=builder --chown=appuser:appgroup /app/.venv /app/.venv
COPY --chown=appuser:appgroup --from=builder /app/staticfiles /app/staticfiles
COPY --chown=appuser:appgroup . .

ENV PATH="/app/.venv/bin:$PATH" \
    PYTHONUNBUFFERED=1 \
    DJANGO_SETTINGS_MODULE=project.settings

USER appuser
EXPOSE 8000

CMD ["gunicorn", "project.wsgi:application", "--bind", "0.0.0.0:8000"]
```

### Flask / Gunicorn

```dockerfile
FROM python:3.14-slim AS builder
WORKDIR /app
COPY --from=ghcr.io/astral-sh/uv:0.14.0 /uv /bin/
ENV UV_LINK_MODE=copy UV_COMPILE_BYTECODE=1
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project
COPY . .

FROM python:3.14-slim
WORKDIR /app
RUN addgroup --gid 1001 appgroup && \
    adduser --uid 1001 --gid 1001 --disabled-password appuser

COPY --from=builder --chown=appuser:appgroup /app/.venv /app/.venv
COPY --chown=appuser:appgroup app/ /app/app/

ENV PATH="/app/.venv/bin:$PATH" \
    PYTHONUNBUFFERED=1

USER appuser
EXPOSE 8000

CMD ["gunicorn", "-w", "4", "-b", "0.0.0.0:8000", "app:create_app()"]
```

## Distroless for Python

```dockerfile
# Build stage
FROM python:3.13-slim AS builder
WORKDIR /app
COPY --from=ghcr.io/astral-sh/uv:0.14.0 /uv /bin/
ENV UV_LINK_MODE=copy UV_COMPILE_BYTECODE=1
COPY pyproject.toml uv.lock ./
RUN uv sync --frozen --no-dev --no-install-project
COPY . .

# Runtime with distroless
# This image has Python 3.13
FROM gcr.io/distroless/python3-debian13

WORKDIR /app
COPY --from=builder /app/.venv/lib/python3.13/site-packages /app/site-packages
COPY --from=builder /app/app /app/app

ENV PYTHONPATH=/app/site-packages
CMD ["app/main.py"]
```

**Note**: The builder must use the interpreter version of the distroless image (debian13:
3.13, debian12: 3.11), which you cannot choose. That and the lack of a shell make slim
the simpler choice.

## Common Issues

### ImportError with Native Extensions

```dockerfile
# "cannot open shared object file": install the library in the runtime stage
# (libpq5 for psycopg[c])
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    libpq5 \
    && rm -rf /var/lib/apt/lists/*
```

### Slow Builds

```dockerfile
# Keep the uv cache between builds
COPY --from=ghcr.io/astral-sh/uv:0.14.0 /uv /bin/
COPY pyproject.toml uv.lock ./
RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync --frozen --no-dev --no-install-project
```

### Large Image Sizes

```bash
# Find what's taking space
docker history app:latest --human --no-trunc

# Largest installed packages (a uv environment has no pip in it)
docker run --rm app sh -c 'du -sh /app/.venv/lib/python*/site-packages/* | sort -h | tail'

# Remove unnecessary packages from requirements
```
