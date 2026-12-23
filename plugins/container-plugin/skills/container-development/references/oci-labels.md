# Container Labels (OCI Annotations)

Container labels provide metadata for image discovery, linking, and documentation. **GitHub Container Registry (GHCR) specifically supports OCI annotations** to link images to repositories and display descriptions.

### Labels GHCR Reads

| Label | Purpose | Example |
|-------|---------|---------|
| `org.opencontainers.image.source` | **Links the package to the repository** (it can then inherit the repository's access permissions) | `https://github.com/owner/repo` |
| `org.opencontainers.image.description` | Package description (max 512 chars) | `Production API server` |
| `org.opencontainers.image.licenses` | SPDX license identifier (max 256 chars) | `MIT`, `Apache-2.0` |

### Recommended Labels

| Label | Purpose | Example |
|-------|---------|---------|
| `org.opencontainers.image.version` | Semantic version | `1.2.3` |
| `org.opencontainers.image.revision` | Git commit SHA | `abc1234` |
| `org.opencontainers.image.created` | Build timestamp (RFC 3339) | `2025-01-19T12:00:00Z` |
| `org.opencontainers.image.title` | Human-readable name | `My Application` |
| `org.opencontainers.image.vendor` | Organization name | `Example Corp` |
| `org.opencontainers.image.url` | Project homepage | `https://example.com` |
| `org.opencontainers.image.documentation` | Documentation URL | `https://docs.example.com` |
| `org.opencontainers.image.authors` | Contact details | `team@example.com` |
| `org.opencontainers.image.base.name` | Base image reference | `docker.io/library/alpine:3.24` |

### Adding Labels in Dockerfile

```dockerfile
# Static labels (set at build time)
LABEL org.opencontainers.image.source="https://github.com/owner/repo" \
      org.opencontainers.image.description="Production API server" \
      org.opencontainers.image.licenses="MIT" \
      org.opencontainers.image.vendor="Example Corp"

# Dynamic labels (via build args). They change on every build, so put them late:
# every instruction after them is rebuilt
ARG VERSION=dev
ARG BUILD_DATE
ARG VCS_REF

LABEL org.opencontainers.image.version="${VERSION}" \
      org.opencontainers.image.created="${BUILD_DATE}" \
      org.opencontainers.image.revision="${VCS_REF}"
```

### Adding Labels at Build Time

```bash
docker build \
  --label "org.opencontainers.image.source=https://github.com/owner/repo" \
  --label "org.opencontainers.image.description=My container image" \
  --label "org.opencontainers.image.licenses=MIT" \
  --build-arg VERSION=1.2.3 \
  --build-arg BUILD_DATE=$(date -u +"%Y-%m-%dT%H:%M:%SZ") \
  --build-arg VCS_REF=$(git rev-parse --short HEAD) \
  -t myapp:1.2.3 .
```

### GitHub Actions with docker/metadata-action

The `docker/metadata-action` automatically generates OCI labels from repository metadata:

```yaml
- id: meta
  uses: docker/metadata-action@v5.10.0
  with:
    images: ghcr.io/${{ github.repository }}
    labels: |
      org.opencontainers.image.title=My Application
      org.opencontainers.image.description=Production API server
      org.opencontainers.image.vendor=Example Corp

- uses: docker/build-push-action@v6.19.2
  with:
    context: .
    push: true
    tags: ${{ steps.meta.outputs.tags }}
    labels: ${{ steps.meta.outputs.labels }}
```

**Labels metadata-action generates:** `title`, `description`, `url`, `source`, `version`,
`created`, `revision` and `licenses`, from the repository's metadata and the Git ref. An
entry under `labels:` overrides the generated one.

### Multi-Architecture Images

A label is stored in each platform's image config. The page of a multi-arch GHCR package
takes its description from an **annotation on the image index**, which labels do not set:

```yaml
- id: meta
  uses: docker/metadata-action@v5.10.0
  env:
    DOCKER_METADATA_ANNOTATIONS_LEVELS: manifest,index
  with:
    images: ghcr.io/${{ github.repository }}

- uses: docker/build-push-action@v6.19.2
  with:
    context: .
    platforms: linux/amd64,linux/arm64
    push: true
    tags: ${{ steps.meta.outputs.tags }}
    labels: ${{ steps.meta.outputs.labels }}
    annotations: ${{ steps.meta.outputs.annotations }}
```

### Inspecting Labels

```bash
# Local image
docker inspect --format='{{json .Config.Labels}}' myapp:latest | jq

# Remote image
skopeo inspect docker://ghcr.io/owner/myapp:latest | jq '.Labels'
crane config ghcr.io/owner/myapp:latest | jq '.config.Labels'

# Annotations on the index
docker buildx imagetools inspect --raw ghcr.io/owner/myapp:latest | jq '.annotations'
```
