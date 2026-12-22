---
created: 2026-01-15
modified: 2026-12-22
reviewed: 2026-12-22
name: python-containers
description: "Python container optimization — slim images (not Alpine), virtualenv, multi-stage, pip/poetry/uv, musl gotchas. Use when working with Python containers or optimizing image sizes."
user-invocable: false
allowed-tools: Bash(docker build *), Bash(docker images *), Bash(docker history *), Bash(uv export *), Bash(head *), Read, Grep, Glob, Edit, Write, TodoWrite, WebSearch, WebFetch
---

# Python Container Optimization

Expert knowledge for building optimized Python container images using slim base images, virtual environments, modern package managers (uv, poetry), and multi-stage build patterns.

## When to Use This Skill

| Use this skill when... | Use `container-development` instead when... |
|------------------------|---------------------------------------------|
| Building Python-specific Dockerfiles | General multi-stage build patterns |
| Optimizing Python image sizes | Language-agnostic container security |
| Handling pip/poetry/uv in containers | Docker Compose configuration |
| Dealing with musl/glibc issues | Non-Python container optimization |

## Core Expertise

**Python Container Challenges**:
- Large base images with unnecessary packages (~1GB)
- Alpine needs `musllinux` wheels or a compiler (musl vs glibc)
- Complex dependency management (pip, poetry, pipenv, uv)
- Compiled C extensions requiring build tools
- Virtual environment handling in containers

**Key Capabilities**:
- Slim-based images
- Multi-stage builds with modern tools (uv recommended)
- Virtual environment optimization
- Compiled extension handling
- Non-root user configuration

## Slim or Alpine

Use `slim` unless you have checked that every dependency works on musl. The large
packages (numpy, pandas, scipy, pillow, psycopg) now publish `musllinux` wheels, but:
- A package without one compiles from source on Alpine: slower builds, and compilers
  in the build stage
- musl's allocator and small thread stacks can slow down or crash native code
- The saving is about 75 MB unpacked (`python:3.14-slim` 125 MB, `-alpine` 51 MB)

## Optimized Dockerfile Pattern (uv)

The result is the slim base (125 MB unpacked) plus the virtual environment:

```dockerfile
# Both stages MUST share this interpreter version — see below.
ARG PYTHON_VERSION=3.14

# Build stage
FROM python:${PYTHON_VERSION}-slim AS builder
WORKDIR /app

COPY --from=ghcr.io/astral-sh/uv:0.14.0 /uv /bin/
ENV UV_LINK_MODE=copy UV_COMPILE_BYTECODE=1

# Copy dependency files
COPY pyproject.toml uv.lock ./

# Dependencies only: the project's source is not copied yet
RUN uv sync --frozen --no-dev --no-install-project

# Runtime stage
FROM python:${PYTHON_VERSION}-slim
WORKDIR /app

# Install only runtime dependencies (if needed)
RUN apt-get update && \
    apt-get install -y --no-install-recommends \
    libpq5 \
    && rm -rf /var/lib/apt/lists/*

# Create non-root user
RUN addgroup --gid 1001 appgroup && \
    adduser --uid 1001 --gid 1001 --disabled-password appuser

# Copy only what's needed
COPY --from=builder --chown=appuser:appgroup /app/.venv /app/.venv
COPY --chown=appuser:appgroup app/ /app/app/

ENV PATH="/app/.venv/bin:$PATH" \
    PYTHONUNBUFFERED=1 \
    PYTHONDONTWRITEBYTECODE=1

USER appuser
EXPOSE 8000

HEALTHCHECK --interval=30s CMD python -c "import urllib.request as u; u.urlopen('http://localhost:8000/health', timeout=3)"

CMD ["python", "-m", "app"]
```

## Interpreter Coupling — Both Stages, One Version

The pattern above copies a virtualenv across a stage boundary:

```dockerfile
COPY --from=builder /app/.venv /app/.venv
```

That venv is **not** portable across Python minor versions. Its packages live in
`/app/.venv/lib/python<X.Y>/site-packages`, and any compiled extension inside it
carries that version's ABI tag. Run it on a different minor version and the
interpreter looks in a directory that does not exist, so the venv is dropped from
`sys.path` **entirely** — not one missing package, all of them:

```
runtime python : 3.14.7
venv libdirs   : python3.12
sys.path       : ['', '/usr/local/lib/python314.zip',
                  '/usr/local/lib/python3.14',
                  '/usr/local/lib/python3.14/lib-dynload']
```

The symptom is `ModuleNotFoundError` on the **first non-stdlib import** the
entrypoint reaches, which reliably sends people hunting for a missing dependency
rather than a mismatched interpreter.

Drive both `FROM` lines from **one** `ARG`, as the example does. Renovate expands
`ARG` defaults used in `FROM`, so the version stays updatable while the halves
cannot drift apart.

### Why a bot can split the stages

Renovate matches images by name. When both stages name the same image it updates
them together; when they name *different* images — a builder like
`ghcr.io/astral-sh/uv:python3.12-alpine` next to a runtime of
`python:3.12-alpine` — its python rule matches only the second and moves that one
alone. Nothing in the diff shows a coupling was broken.

So copy the uv binary in rather than switching base images, and both stages stay
on the same `python:` base. A named stage lets Renovate update the uv version too:

```dockerfile
ARG PYTHON_VERSION=3.14
FROM ghcr.io/astral-sh/uv:0.14.0 AS uv

FROM python:${PYTHON_VERSION}-slim AS build
COPY --from=uv /uv /uvx /bin/

FROM python:${PYTHON_VERSION}-slim AS runtime
COPY --from=build /app/.venv /app/.venv
```

### Verify it, and give the check teeth

A `docker build` that succeeds proves the layers assembled, not that anything can
start. Run the image before publishing it, and assert the venv is on the path
rather than just importing something:

```sh
docker run --rm -i "$IMAGE" /app/.venv/bin/python - <<'EOF'
import sys
assert [p for p in sys.path if "/app/.venv/" in p], sys.path
print("ok", sys.version.split()[0])
EOF
```

`-i` is load-bearing. Without it docker does not forward stdin, `python -` reads
an **empty script**, and the check exits **0 having asserted nothing** — it then
passes on every image, including a broken one. Confirm any such gate by running
it against a deliberately mismatched build and requiring it to fail.

## Package Manager Summary

| Manager | Speed | Command | Notes |
|---------|-------|---------|-------|
| **uv** | 10-100x faster | `uv sync --frozen --no-dev --no-install-project` | Recommended |
| **poetry** | Standard | `poetry install --only=main` | Set `POETRY_VIRTUALENVS_IN_PROJECT=1` |
| **pip** | Standard | `pip install --no-cache-dir --prefix=/install -r requirements.txt` | Use `--prefix` for multi-stage |

## Agentic Optimizations

| Context | Command | Purpose |
|---------|---------|---------|
| **Quick build** | `docker build -t app .` | Fast build with cache |
| **Size check** | `docker images app --format "table {{.Repository}}\t{{.Size}}"` | Check image size |
| **Layer analysis** | `docker history app:latest --human \| head -20` | Find large layers |
| **Test imports** | `docker run --rm app python -c "import app"` | Verify imports work |
| **Dependency list** | `uv export --frozen --no-dev --no-hashes` | The environment has no pip; pip in the image lists the base image's packages |
| **Security scan** | `trivy image app` or `grype app` | Check OS and Python packages |

## Best Practices

- Use `slim` unless every dependency is known to work on musl
- Use uv for fastest builds (10-100x faster than pip)
- Use multi-stage builds
- Set `PYTHONUNBUFFERED=1` and `PYTHONDONTWRITEBYTECODE=1`, and compile bytecode at build time (`UV_COMPILE_BYTECODE=1`), or every start compiles again
- Run as non-root user
- Use virtual environments and pin dependencies with lock files
- Use `--no-cache-dir` with pip

For detailed examples, advanced patterns, and best practices, see [REFERENCE.md](REFERENCE.md).

## Related Skills

- `container-development` - General container patterns, multi-stage builds, security
- `go-containers` - Go-specific container optimizations
- `nodejs-containers` - Node.js-specific container optimizations
