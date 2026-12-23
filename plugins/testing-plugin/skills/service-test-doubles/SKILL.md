---
created: 2026-12-13
modified: 2026-12-23
reviewed: 2026-12-23
name: service-test-doubles
description: "Stub servers for outbound HTTP in tests: MSW, respx, pytest-httpserver, httptest, wiremock, WireMock. Use when code calls another service and tests hit the network or mock the client."
args: "[path] [--lang <ts|py|go|rust|jvm>]"
argument-hint: "[path] [--lang <ts|py|go|rust|jvm>]"
allowed-tools: Read, Glob, Grep, Write, Edit
---

# /test:service-test-doubles

Code that calls another service needs a test of that call that is fast,
offline and honest about the wire. Fowler/Vocke (*The Practical Test Pyramid*)
put it in a narrow integration test: the real HTTP client against a stub
server on localhost, with a contract test keeping the stub truthful.

| Approach | Exercises | Verdict |
|---|---|---|
| Real third-party or staging service | everything, slowly and flakily | E2E only, never per-commit |
| Mock the HTTP client object (`jest.mock('axios')`, `patch('requests.get')`) | only your call site; URL, headers, serialization and error mapping go untested | replace |
| **Stub server** on localhost, real client | URL, method, headers, body encoding, status and error handling | default |
| Stub server + contract test | the stub-server row, plus the stub's responses are pinned to what the provider really sends | target |

## When to Use This Skill

| Use this skill when... | Use instead when... |
|---|---|
| Testing a client for another service or third-party API | Setting up the integration test runner, compose file, CI job: `configure-plugin:configure-integration-tests` |
| Tests patch the HTTP library or call the real service | Keeping the stub's responses equal to the provider's: `configure-plugin:configure-api-tests` (Pact, schemas) |
| Choosing between a stub, a fake and a mock | Judging an existing suite's overmocking: `testing-plugin:test-quality-analysis` |

## Parameters

- `[path]`: the code to cover; defaults to the working directory.
- `--lang`: skip detection and use that ecosystem's row in the stub-server table.

## Execution

Execute this workflow:

### Step 1: Find outbound calls

Grep `$ARGUMENTS` (or the working directory) for HTTP clients: `fetch(`,
`axios`, `ky`, `got`, `requests.`, `httpx.`, `aiohttp`, `http.Client`,
`reqwest`, `RestTemplate`, `WebClient`. Group the call sites by the service
they reach (base URL or client class). For each service, note whether the base
URL is injectable (constructor argument, setting, environment variable). A
hard-coded URL is the first change to make: a stub server needs it.

### Step 2: Read how each service is tested today

For each service, find its tests and classify them: real network, patched
client library, stub server, or none. Patched client libraries and real network
calls are the findings.

### Step 3: Write stub-server tests

Use the library from this table for the project's ecosystem. Each test starts
the stub, points the client's base URL at it, and asserts both the result and
the request the client sent.

| Ecosystem | Library | Shape |
|---|---|---|
| TypeScript/JS | MSW (`msw/node`) | `setupServer(http.get(url, () => HttpResponse.json(body)))` |
| Python (httpx) | respx | `respx.get(url).mock(return_value=httpx.Response(200, json=body))` |
| Python (any client) | pytest-httpserver | `httpserver.expect_request("/path").respond_with_json(body)`; base URL from `httpserver.url_for("/")` |
| Go | `net/http/httptest` | `httptest.NewServer(handler)`; base URL `srv.URL` |
| Rust | wiremock | `Mock::given(method("GET")).and(path("/x")).respond_with(ResponseTemplate::new(200))` on `MockServer::start().await` |
| JVM / any language, out of process | WireMock | JSON mappings under `mappings/`, run in a container (Testcontainers module) |

Cover, per service, at least: the success path with a realistic body, one
4xx, one 5xx or timeout, and any retry or pagination the client implements.
Keep response bodies in fixture files, not inline literals, so Step 4 can pin
them.

```typescript
// MSW: a narrow integration test of the users client
import { setupServer } from 'msw/node';
import { http, HttpResponse } from 'msw';
import user42 from './fixtures/user-42.json';

let seen: Request | undefined;
const server = setupServer(
  http.get('http://users.test/users/:id', ({ request }) => {
    seen = request;
    return HttpResponse.json(user42);
  }),
);
beforeAll(() => server.listen({ onUnhandledFrame: 'error' }));
afterEach(() => server.resetHandlers());
afterAll(() => server.close());

it('fetches a user with the auth header', async () => {
  const client = new UsersClient({ baseUrl: 'http://users.test', token: 't' });
  expect(await client.get(42)).toMatchObject({ id: 42 });
  expect(seen?.headers.get('authorization')).toBe('Bearer t');
});
```

```python
# pytest-httpserver: the same test for a Python client
def test_get_user(httpserver):
    httpserver.expect_request(
        "/users/42", headers={"Authorization": "Bearer t"}
    ).respond_with_json(load_fixture("user-42.json"))
    client = UsersClient(base_url=httpserver.url_for("/"), token="t")
    assert client.get(42).id == 42
```

Make unhandled requests fail the test: `onUnhandledFrame: 'error'` in MSW 3
(`onUnhandledRequest` in MSW 2; each version ignores the other's name and lets
the request through to the network);
`assert_all_mocked=True` in respx (the default, so do not turn it off);
`httpserver.check_assertions()` after the call in pytest-httpserver, which
answers an unmatched URL with a 500 and raises only there. A stub that
silently answers an unexpected URL hides the bug the test exists for.

### Step 4: Keep the stubs honest

A stub only proves the client handles the stub. Pin its fixtures to the
provider:

| Situation | Pin with |
|---|---|
| You own both services | Consumer-driven contract (Pact): the consumer test generates the pact, the provider verifies it. `configure-plugin:configure-api-tests` |
| Both repos are yours and share one payload | The same fixture file in both repos with a CI drift check: `testing-plugin:contract-fixture-mirror` |
| Third-party API with an OpenAPI spec | Validate each fixture against the spec in the test suite |
| Third-party API, no spec | A scheduled job that calls the real sandbox and diffs the response shape against the fixture |

### Step 5: Report

List each service, how it was tested before, the tests added, and which Step 4
pin keeps its stub honest. Name any service left on a patched client and why.

## Related

- `configure-plugin:configure-integration-tests`: runner, compose and CI setup
- `configure-plugin:configure-api-tests`: Pact and schema contracts
- `testing-plugin:test-tier-selection`: where stub-server tests sit (integration, one boundary each)
- `testing-plugin:test-quality-analysis`: overmocking and doubles smells
