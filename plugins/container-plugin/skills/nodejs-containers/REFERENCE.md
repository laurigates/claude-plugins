# Node.js Container Optimization - Reference

Detailed reference material for Node.js container optimization patterns.

## The Optimization Journey: 900MB to 50-100MB

### Step 1: The Problem - Full Node Base (900MB)

```dockerfile
# Includes full Debian, all dependencies, build tools
FROM node:24
WORKDIR /app
COPY . .
RUN npm install
EXPOSE 3000
CMD ["node", "server.js"]
```

**Issues**:
- Full Debian base (~120MB)
- All npm dependencies including devDependencies
- Build tools and compilers for native modules
- Source files and tests in production image

**Image size: ~900MB**

### Step 2: Alpine Base (350MB)

```dockerfile
FROM node:24-alpine
WORKDIR /app
COPY . .
RUN npm install
EXPOSE 3000
CMD ["node", "server.js"]
```

**Improvements**:
- Alpine Linux (~5MB vs ~120MB Debian)
- Still includes all dependencies (dev + prod)
- Still includes source files

**Image size: ~350MB** (61% reduction)

### Step 3: Production Dependencies Only (200MB)

```dockerfile
FROM node:24-alpine
WORKDIR /app
COPY package*.json ./
RUN npm ci --omit=dev
COPY . .
EXPOSE 3000
USER node
CMD ["node", "server.js"]
```

**Improvements**:
- Only production dependencies
- Running as non-root user
- Better layer caching (package.json separate)

**Image size: ~200MB** (43% reduction from 350MB)

### Step 4: Multi-Stage Build for Static Sites (50-70MB)

```dockerfile
# Build stage - includes devDependencies for building
FROM node:24-alpine AS build
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npm run build

# Runtime stage - nginx that runs as uid 101 and listens on 8080
FROM nginxinc/nginx-unprivileged:1.29-alpine

COPY --from=build /app/dist /usr/share/nginx/html

EXPOSE 8080

HEALTHCHECK --interval=30s --timeout=3s --start-period=5s --retries=3 \
  CMD wget -q --spider http://127.0.0.1:8080/ || exit 1
```

**Image size: ~50-70MB** (80% reduction from 200MB)

Adding `USER` to the plain `nginx` image is not enough: it cannot write `/run/nginx.pid`, so
it exits at start, and its default site listens on port 80.

## Node.js-Specific .dockerignore

```
# Dependencies
node_modules/
npm-debug.log
yarn-debug.log
yarn-error.log
.pnpm-store/

# Lock files of the package managers you do not use (delete the line of the one you use;
# a comment after a pattern on the same line becomes part of the pattern)
yarn.lock
pnpm-lock.yaml

# Testing
coverage/
.nyc_output/
*.test.js
*.test.ts
*.spec.js
*.spec.ts
__tests__/
__mocks__/
test/
tests/

# Build output
dist/
build/
.next/
.nuxt/
.cache/
.parcel-cache/
out/

# Development
.env
.env.*
.vscode/
.idea/
*.swp
.DS_Store

# Source maps (if not needed in production)
*.map

# Documentation
README.md
*.md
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
```

## Distroless for Node.js

```dockerfile
# Build stage: Debian, because distroless is glibc. Native modules built on Alpine
# (musl) do not load there
FROM node:24-slim AS build
WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npm run build && npm prune --omit=dev

# :nonroot runs as uid 65532; without it the image runs as root
FROM gcr.io/distroless/nodejs24-debian13:nonroot

WORKDIR /app
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/dist ./dist
COPY --from=build /app/package.json ./

EXPOSE 3000
# The entrypoint is already `node`
CMD ["dist/server.js"]
```

**Distroless advantages**:
- No shell, package manager (security)
- Minimal CVEs (2-4 vs 45-60)
- About 215MB unpacked before the app (`node:24-alpine`: about 245MB)
- Harder to debug (no shell access)

## Framework-Specific Patterns

### Next.js

Needs `output: 'standalone'` in `next.config.js`.

```dockerfile
FROM node:24-alpine AS deps
WORKDIR /app
COPY package*.json ./
RUN npm ci

FROM node:24-alpine AS build
WORKDIR /app
COPY --from=deps /app/node_modules ./node_modules
COPY . .
RUN npm run build

FROM node:24-alpine
WORKDIR /app
# server.js listens on $HOSTNAME, which Docker sets to the container ID
ENV NODE_ENV=production HOSTNAME=0.0.0.0

COPY --from=build /app/.next/standalone ./
COPY --from=build /app/.next/static ./.next/static
COPY --from=build /app/public ./public

USER node
EXPOSE 3000
CMD ["node", "server.js"]
```

### Express.js, NestJS

Use the multi-stage server pattern in [SKILL.md](SKILL.md#optimized-multi-stage-pattern-node-servers).
For NestJS the start command is `CMD ["node", "dist/main.js"]`.

## Monorepo Patterns (Turborepo, Nx)

```dockerfile
FROM node:24-alpine AS base
RUN npm install -g turbo pnpm

FROM base AS pruner
WORKDIR /app
COPY . .
RUN turbo prune @myapp/api --docker

FROM base AS installer
WORKDIR /app
COPY --from=pruner /app/out/json/ .
RUN pnpm install --frozen-lockfile

COPY --from=pruner /app/out/full/ .
RUN pnpm turbo run build --filter=@myapp/api
# A self-contained copy of the app with its production dependencies
RUN pnpm --filter=@myapp/api deploy --prod /prod

FROM base AS runner
WORKDIR /app
COPY --from=installer /prod ./

USER node
EXPOSE 3000
CMD ["node", "dist/main.js"]
```

Copying the root `node_modules` instead does not work with pnpm: the app's dependencies are
linked from `apps/api/node_modules`, so `dist/main.js` fails with `Cannot find module`.

## Common Issues

### Native Modules (node-gyp)

```dockerfile
# If you have native modules
FROM node:24-alpine AS build

# Install build dependencies
RUN apk add --no-cache python3 make g++

WORKDIR /app
COPY package*.json ./
RUN npm ci
COPY . .
RUN npm run build && npm prune --omit=dev

# Runtime stage
FROM node:24-alpine
WORKDIR /app
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/dist ./dist
USER node
CMD ["node", "dist/server.js"]
```

### Canvas and Image Processing

`sharp` ships prebuilt binaries for Alpine and needs none of this. For `canvas` built from
source:

```dockerfile
FROM node:24-alpine AS build

# Install image libraries
RUN apk add --no-cache \
    build-base \
    cairo-dev \
    jpeg-dev \
    pango-dev \
    giflib-dev \
    pixman-dev

WORKDIR /app
COPY package*.json ./
RUN npm ci --build-from-source
COPY . .
RUN npm run build && npm prune --omit=dev

FROM node:24-alpine
RUN apk add --no-cache cairo libjpeg-turbo pango giflib pixman
WORKDIR /app
COPY --from=build /app/node_modules ./node_modules
COPY --from=build /app/dist ./dist
USER node
CMD ["node", "dist/server.js"]
```
