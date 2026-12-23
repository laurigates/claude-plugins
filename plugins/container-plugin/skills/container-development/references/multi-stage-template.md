# Multi-Stage Build Template

```dockerfile
# Build stage - includes all build tools
FROM <language>:<version> AS builder
WORKDIR /app

# Copy dependency manifests first (better caching)
# (or go.mod go.sum, pyproject.toml uv.lock, ...)
COPY package.json package-lock.json ./

# Install dependencies
RUN <install-command>

# Copy source code
COPY . .

# Build application
RUN <build-command>

# Runtime stage - minimal
FROM <minimal-base>
WORKDIR /app

# Create non-root user. This is the Alpine (BusyBox) form.
# Debian: groupadd --gid 1001 appgroup && useradd --uid 1001 --gid 1001 appuser
RUN addgroup -g 1001 appgroup && \
    adduser -D -u 1001 -G appgroup appuser

# Copy only what's needed from builder
COPY --from=builder --chown=appuser:appgroup /app/dist ./dist

USER appuser
EXPOSE <port>

HEALTHCHECK --interval=30s CMD <health-check-command>

CMD [<start-command>]
```

A `#` is a comment only at the start of a line. After an instruction it becomes an
argument: `COPY src/ ./src/  # app code` fails, because the last word is read as the
destination.
