# API Plugin

Skills for testing HTTP APIs and for replaying the requests a server-rendered web form sends.

## Skills

| Skill | Use it for |
|-------|------------|
| `api-testing` | Endpoint tests with Supertest (TypeScript/JavaScript) and httpx2/pytest (Python): requests, authentication, cookies, uploads, schema validation, GraphQL, database state |
| `web-form-replay` | Writing or fixing a client that logs in to or posts to a server-rendered web app, or a replayed post that returns HTTP 200 but saves nothing |

Both load automatically when the request matches. For example:

```
How do I test an endpoint that needs a bearer token with Supertest?
```

Contract-testing infrastructure (Pact, OpenAPI validation, JSON Schema/Zod setup, breaking-change checks in CI) is `configure-plugin:configure-api-tests`:

```
/configure:api-tests --check-only
/configure:api-tests --fix --type pact
```

## Installation

```bash
claude plugin marketplace add laurigates/claude-plugins
claude plugin install api-plugin@laurigates-claude-plugins
```

## References

- [Supertest](https://github.com/ladjs/supertest)
- [httpx2](https://github.com/pydantic/httpx2)
- [FastAPI testing guide](https://fastapi.tiangolo.com/tutorial/testing/)
