---
created: 2026-01-15
modified: 2026-12-23
reviewed: 2026-12-23
name: go-containers
description: "Go container optimization — scratch/distroless images, static binaries, CGO, ldflags, trimpath (846MB to 2.5MB). Use when working with Go containers or optimizing Go image sizes."
user-invocable: false
allowed-tools: Bash(go build *), Bash(go tool nm *), Bash(go version *), Bash(ls *), Bash(wc *), Bash(ldd *), Bash(docker build *), Bash(docker images *), Bash(docker history *), Read, Grep, Glob, Edit, Write, TodoWrite, WebSearch, WebFetch
---

# Go Container Optimization

Expert knowledge for building minimal, secure Go container images using static compilation, scratch/distroless base images, and Go-specific build optimizations.

## When to Use This Skill

| Use this skill when... | Use `container-development` instead when... |
|---|---|
| Building or auditing a Dockerfile for a Go application | Writing language-agnostic multi-stage build patterns |
| Choosing between `scratch`, `distroless`, and Alpine for a Go binary | Hardening any container against non-root / least-privilege standards |
| Driving down a Go image from hundreds of MB to single-digit MB | Composing services with Docker Compose |
| Resolving CGO / static-link issues specific to Go | Optimizing a Node.js (`nodejs-containers`) or Python (`python-containers`) image |

## Core Expertise

**Go's Unique Advantages**:
- Compiles to single static binary (no runtime dependencies)
- Can run on `scratch` base (literally empty image)
- No interpreter, VM, or system libraries needed at runtime
- Enables smallest possible container images (2-5MB)

**Key Capabilities**:
- Static binary compilation with CGO_ENABLED=0
- Binary stripping with ldflags (-w, -s)
- Scratch and distroless base images
- CA certificate handling for HTTPS
- CGO considerations when C libraries are required

## The Optimization Journey: 846MB → 2.5MB

This demonstrates systematic optimization achieving 99.7% size reduction:

Steps 1-3 (full Debian 846MB, Alpine 312MB, multi-stage 15MB) are in [REFERENCE.md](REFERENCE.md#the-optimization-journey-early-steps). Steps 4-5 produce the production image.

### Step 4: Strip Binary & Optimize Build Flags (8MB)

```dockerfile
# ✅ BETTER: Optimized build flags
# Build stage
FROM golang:1.27-alpine AS builder
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY . .

# Optimized build with stripping
RUN CGO_ENABLED=0 GOOS=linux go build \
    -ldflags="-s" \
    -trimpath \
    -o main .

# Runtime stage with CA certificates
FROM alpine:3.24
RUN apk --no-cache add ca-certificates
WORKDIR /app
COPY --from=builder /app/main .
EXPOSE 8080
CMD ["./main"]
```

**Build Flag Explanations**:

| Flag | Purpose | Impact |
|------|---------|--------|
| `CGO_ENABLED=0` | Disable CGO, create static binary | Removes dynamic library dependencies |
| `-ldflags="-s"` | Omit the symbol table and the DWARF debug information | About a third smaller |
| `-ldflags="-w"` | Omit only the DWARF debug information | About a quarter smaller |
| `-trimpath` | Remove file system paths | Security: no local path leakage |

`-s` implies `-w`, so `-w -s` builds the same binary. `-a` and `-installsuffix cgo` are
leftovers from before the Go 1.10 build cache; they only slow the build down.

**Additions**:
- CA certificates for HTTPS requests
- Fully static binary (no dynamic dependencies)

**Image size: 8MB** (47% reduction from 15MB)

### Step 5: Scratch or Distroless (2.5MB)

**Option A: Scratch (Absolute Minimum)**

```dockerfile
# Build stage
FROM golang:1.27-alpine AS builder
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY . .

# Optimized static build
RUN CGO_ENABLED=0 GOOS=linux go build \
    -ldflags="-s" \
    -trimpath \
    -o main .

# Runtime stage - scratch (empty image)
FROM scratch

# Copy CA certificates from builder
COPY --from=builder /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/

# Copy binary
COPY --from=builder /app/main /main

# scratch has no /etc/passwd, so the user must be numeric
USER 65534:65534
EXPOSE 8080
CMD ["/main"]
```

**Image size: 2.5MB** (68% reduction from 8MB)

**Option B: Distroless (Slightly Larger, Easier Debugging)**

```dockerfile
# Build stage (same as above)
FROM golang:1.27-alpine AS builder
WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY . .
RUN CGO_ENABLED=0 GOOS=linux go build \
    -ldflags="-s" \
    -trimpath \
    -o main .

# Runtime stage - distroless
# :nonroot runs as uid 65532; without it the image runs as root
FROM gcr.io/distroless/static-debian13:nonroot

COPY --from=builder /app/main /main
EXPOSE 8080
CMD ["/main"]
```

**Distroless advantages**:
- Includes CA certificates automatically
- Minimal OS files (passwd, nsswitch.conf)
- No shell (security benefit)
- Slightly larger (~2-3MB more) but includes useful metadata

**Image size: ~4-5MB**

## Performance Impact

Scratch versus Debian: 99.7% smaller image, 98% faster pull, 62% faster startup. Full measurement table: [REFERENCE.md](REFERENCE.md#performance-impact).

## Security Impact

| Image Type | Vulnerabilities | Attack Surface |
|------------|-----------------|----------------|
| **Debian-based** | 63 CVEs | Full OS, shell, package manager, utilities |
| **Alpine-based** | 12 CVEs | Minimal OS, shell, package manager |
| **Scratch** | 0 CVEs | Binary only, no OS |
| **Distroless** | 0-2 CVEs | Binary + minimal runtime, no shell |

**Security benefits of scratch/distroless**:
- No shell → no shell injection attacks
- No package manager → no supply chain attacks
- No OS utilities → minimal attack surface
- No unnecessary libraries → fewer vulnerabilities

## When to Use Each Approach

| Use Case | Recommended Base | Reason |
|----------|------------------|--------|
| **Production services** | Scratch or Distroless | Minimal size, maximum security |
| **Services with C dependencies** | Scratch if linked statically, else Alpine | See [CGO](#advanced-cgo-considerations) |
| **Development/debugging** | Alpine | Need shell access for troubleshooting |
| **Legacy apps** | Debian slim | Compatibility requirements |

## Go-Specific .dockerignore

Exclude VCS metadata, Go build artifacts, editor files, docs, CI config, `.env` files, logs, test files and Docker files from the build context. Full file: [REFERENCE.md](REFERENCE.md#go-specific-dockerignore).

## Binary Size Analysis

```bash
# Build with different optimization levels
go build -o main-default .
go build -ldflags="-w" -o main-w .
go build -ldflags="-s" -o main-s .

# Compare sizes
ls -l main-*

# A small net/http server, Go 1.27:
# main-default: 6.9MB
# main-w:       5.0MB (no DWARF)
# main-s:       4.7MB (no DWARF, no symbol table)

# Further analyze binary
go tool nm main-default | wc -l   # Count symbols
go version -m main-s              # Embedded build settings, including CGO_ENABLED
ldd main-s                        # Fails on a static binary ("not a dynamic executable")
```

## Advanced: CGO Considerations

A CGO binary needs its C library at run time, unless you link it statically. On an Alpine
builder musl makes that easy, and the result runs on `scratch`:

```dockerfile
FROM golang:1.27-alpine AS builder

# C toolchain (add the -dev and -static packages of other C libraries you use)
RUN apk add --no-cache gcc musl-dev

WORKDIR /app
COPY go.mod go.sum ./
RUN go mod download
COPY . .

RUN CGO_ENABLED=1 GOOS=linux go build \
    -trimpath \
    -ldflags="-s -linkmode external -extldflags '-static'" \
    -o main .

FROM scratch
COPY --from=builder /etc/ssl/certs/ca-certificates.crt /etc/ssl/certs/
COPY --from=builder /app/main /main
USER 65534:65534
CMD ["/main"]
```

If a C library has no static build, leave out `-linkmode external -extldflags '-static'` and
use the same Alpine release as the builder for the runtime stage. A binary linked against
musl does not start on Debian or distroless, nor the reverse.

## Common Go Database Drivers

| Driver | CGO Required | Minimum Base |
|--------|--------------|--------------|
| `github.com/lib/pq` (PostgreSQL) | No | Scratch |
| `github.com/go-sql-driver/mysql` | No | Scratch |
| `github.com/mattn/go-sqlite3` | Yes | Scratch if linked statically, else Alpine |
| `modernc.org/sqlite` (pure Go) | No | Scratch |

## Agentic Optimizations

Go-specific container commands for fast development:

| Context | Command | Purpose |
|---------|---------|---------|
| **Quick build** | `go build -ldflags="-s" -o app .` | Build stripped binary |
| **Check size** | `ls -lh app` | Verify binary size |
| **Test static** | `ldd app` | Verify no dynamic deps |
| **Container build** | `docker build -t app .` | Fast build with cache |
| **Size check** | `docker images app --format "{{.Size}}"` | Check final image size |
| **Layer analysis** | `docker history app:latest --human` | See layer sizes |

## Best Practices

**Always**:
- Use `CGO_ENABLED=0` unless you need C libraries
- Strip binaries with `-ldflags="-s"`
- Use `-trimpath` to remove filesystem paths
- Prefer `scratch` or `distroless` for production
- Version pin Go and base images (never use `latest`)

**Never**:
- Ship the Go compiler in production images
- Use full Debian/Ubuntu bases for Go apps
- Include debug symbols in production binaries
- Run as root user (even in scratch, use `USER 65534`)

## Related Skills

- `container-development` - General container patterns, multi-stage builds, security
- `nodejs-containers` - Node.js-specific container optimizations
- `python-containers` - Python-specific container optimizations
