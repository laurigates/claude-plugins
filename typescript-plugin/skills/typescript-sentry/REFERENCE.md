# TypeScript Sentry - Reference

Detailed reference material for Sentry SDK integration. Examples target SDK v11
and Sentry CLI v4.

## Initialization Examples

### Bun Setup

Create `instrument.ts` in project root:

```typescript
import * as Sentry from "@sentry/bun";

Sentry.init({
  dsn: process.env.SENTRY_DSN,
  environment: process.env.NODE_ENV,
  release: process.env.npm_package_version,

  // Performance monitoring (1.0 = 100% in dev, lower in prod)
  tracesSampleRate: process.env.NODE_ENV === "production" ? 0.1 : 1.0,

  // v11 collects user info, HTTP bodies and query data unless told not to
  dataCollection: {
    userInfo: false,
    httpBodies: [],
    databaseQueryData: false,
  },
});
```

Launch with preload:

```bash
bun --preload ./instrument.ts app.ts
```

### Node.js Setup

```typescript
import * as Sentry from "@sentry/node";

Sentry.init({
  dsn: process.env.SENTRY_DSN,
  environment: process.env.NODE_ENV,
  release: process.env.npm_package_version,
  tracesSampleRate: 0.1,
  integrations: [
    // On by default; listed only to pass options
    Sentry.expressIntegration({
      shouldHandleError: (error) => Number(error.statusCode ?? 500) >= 500,
    }),
  ],
});
```

Load it before the application, so that the libraries it instruments are not
imported first. `--require` is not supported in v11, for CommonJS apps either:

```bash
node --import ./instrument.js app.js
```

## Context & Enrichment

### Scoped Context

```typescript
Sentry.withScope((scope) => {
  scope.setTag("transaction", "checkout");
  scope.setExtra("cartValue", cart.total);
  scope.setUser({ id: user.id, email: user.email });

  Sentry.captureException(error);
});
```

### Global Tags

```typescript
Sentry.setTag("app.version", "2.1.0");
Sentry.setTag("deployment.region", "us-east-1");
```

### User Context

```typescript
Sentry.setUser({
  id: user.id,
  email: user.email,
  username: user.username,
  ip_address: "{{auto}}", // Ask Sentry to use the connection's IP address
});

// Clear on logout
Sentry.setUser(null);
```

### Breadcrumbs

Breadcrumbs are buffered until an error is captured:

```typescript
// Manual breadcrumb
Sentry.addBreadcrumb({
  category: "auth",
  message: "User logged in",
  level: "info",
  data: { method: "oauth", provider: "github" },
});

// Navigation breadcrumb
Sentry.addBreadcrumb({
  category: "navigation",
  message: "Navigated to /checkout",
  level: "info",
});

// HTTP breadcrumb (usually automatic)
Sentry.addBreadcrumb({
  category: "http",
  message: "POST /api/orders",
  level: "info",
  data: { status_code: 201 },
});
```

## Performance Monitoring

### Basic Span

```typescript
Sentry.startSpan(
  {
    op: "db.query",
    name: "SELECT users",
  },
  () => {
    return db.query("SELECT * FROM users");
  }
);
```

### Async Span

```typescript
const result = await Sentry.startSpan(
  {
    op: "http.client",
    name: "Fetch external API",
  },
  async () => {
    const response = await fetch("https://api.example.com/data");
    return response.json();
  }
);
```

### Nested Spans

```typescript
await Sentry.startSpan({ op: "task", name: "Process order" }, async () => {
  await Sentry.startSpan({ op: "db.query", name: "Fetch order" }, async () => {
    await db.query("SELECT * FROM orders WHERE id = ?", [orderId]);
  });

  await Sentry.startSpan({ op: "http.client", name: "Charge payment" }, async () => {
    await stripe.charges.create({ amount: order.total });
  });

  await Sentry.startSpan({ op: "queue.publish", name: "Send confirmation" }, async () => {
    await queue.publish("email.send", { orderId });
  });
});
```

### Span Attributes

```typescript
Sentry.startSpan(
  {
    op: "db.query",
    name: "Bulk insert",
    attributes: {
      "db.system.name": "postgresql",
      "db.operation.name": "INSERT",
      "app.rows_inserted": records.length,
    },
  },
  () => db.batchInsert(records)
);
```

### Sampling Configuration

```typescript
Sentry.init({
  // Either a fixed rate (tracesSampleRate: 0.1) or a function. If both are
  // set, tracesSampleRate is ignored.
  tracesSampler: ({ name, inheritOrSampleWith }) => {
    if (name === "GET /health") return 0;
    if (name.startsWith("POST /checkout")) return 1.0;
    // Follow the upstream service's decision, otherwise sample 10%
    return inheritOrSampleWith(0.1);
  },
});
```

The sampler runs when the root span starts, so it cannot see whether the
request will fail. Errors are captured separately and are not affected by it.

## Cron Monitoring

### withMonitor (Simplest)

```typescript
// Basic usage
Sentry.withMonitor("daily-cleanup", async () => {
  await cleanupOldRecords();
});

// With configuration
Sentry.withMonitor(
  "hourly-sync",
  async () => {
    await syncExternalData();
  },
  {
    schedule: { type: "crontab", value: "0 * * * *" },
    checkinMargin: 5,  // Grace period (minutes)
    maxRuntime: 30,    // Timeout (minutes)
    timezone: "UTC",
  }
);
```

### Check-In Monitoring (Two-Step)

```typescript
const checkInId = Sentry.captureCheckIn({
  monitorSlug: "nightly-report",
  status: "in_progress",
});

try {
  await generateReport();

  Sentry.captureCheckIn({
    checkInId,
    monitorSlug: "nightly-report",
    status: "ok",
  });
} catch (error) {
  Sentry.captureCheckIn({
    checkInId,
    monitorSlug: "nightly-report",
    status: "error",
  });
  throw error;
}
```

### Auto-Instrument Cron Libraries

```typescript
// node-cron
import cron from "node-cron";
const instrumentedCron = Sentry.cron.instrumentNodeCron(cron);

instrumentedCron.schedule(
  "0 * * * *",
  () => processQueue(),
  { name: "queue-processor" }
);

// cron package
import { CronJob } from "cron";
const InstrumentedCronJob = Sentry.cron.instrumentCron(CronJob, "my-job");

new InstrumentedCronJob("0 0 * * *", () => dailyTask());
```

## Source Maps

### TypeScript Configuration

```json
{
  "compilerOptions": {
    "sourceMap": true,
    "inlineSources": true
  }
}
```

A bundler ignores these and needs its own setting, for example
`build.sourcemap: "hidden"` in Vite.

### Upload with Sentry CLI

```bash
# Install CLI (v4: the package and the command are both `sentry`)
bun add -D sentry

# Injects missing debug IDs into ./dist, then uploads
npx sentry sourcemap upload your-org/your-project ./dist \
  --release "$(npm pkg get version | tr -d '"')"
```

Upload the same files you deploy: the debug ID injected into them is what
matches an event to its source map. In CI the command waits up to five minutes
for processing and fails if it fails (`--no-wait` returns at once). It also
fails when it finds no source maps.

`sentry-cli` 3.x took `--org`/`--project` flags. `@sentry/cli@4` still installs
a `sentry-cli` command that translates most v3 syntax with a warning. For the
rest, see <https://cli.sentry.dev/migrating-from-v3/>.

### Automated with Wizard

```bash
npx @sentry/wizard@latest -i sourcemaps
```

### Environment Variables

```bash
# .env
SENTRY_DSN=https://xxx@xxx.ingest.sentry.io/xxx
SENTRY_ORG=your-org
SENTRY_PROJECT=your-project
SENTRY_AUTH_TOKEN=sntrys_xxx
```

## Integrations

### Bun Server (Automatic)

```typescript
Sentry.init({
  dsn: process.env.SENTRY_DSN,
  // bunServerIntegration() is on by default
});

// Errors in Bun.serve() automatically captured
Bun.serve({
  port: 3000,
  fetch(req) {
    // Errors here are automatically reported
    return new Response("OK");
  },
});
```

### HTTP Client

```typescript
Sentry.init({
  dsn: process.env.SENTRY_DSN,
  integrations: [
    Sentry.httpIntegration({
      breadcrumbs: true,
      ignoreOutgoingRequests: (url) => url.includes("/internal/metrics"),
    }),
  ],
});
```

### Database (Prisma Example)

```typescript
Sentry.init({
  dsn: process.env.SENTRY_DSN,
  integrations: [Sentry.prismaIntegration()],
  dataCollection: { databaseQueryData: false }, // keep bound parameters out
});
```

## Error Boundaries (React)

```tsx
import * as Sentry from "@sentry/react";

function App() {
  return (
    <Sentry.ErrorBoundary
      fallback={({ error, resetError }) => (
        <div>
          <p>Something went wrong</p>
          <button onClick={resetError}>Try again</button>
        </div>
      )}
      beforeCapture={(scope) => {
        scope.setTag("location", "app-root");
      }}
    >
      <MainContent />
    </Sentry.ErrorBoundary>
  );
}
```

## Next.js Setup

### File Structure

```
sentry.server.config.ts        # Node.js server runtime init
sentry.edge.config.ts          # Edge runtime init
src/
  instrumentation.ts            # Next.js register() hook — loads server/edge config
  instrumentation-client.ts     # Client-side Sentry init
  app/
    error.tsx                   # Route-level error boundary
    global-error.tsx            # Global error boundary
    layout.tsx                  # Include <SentryUserIdentity /> here
  lib/
    sentry/
      enrichment.ts             # Custom contexts, breadcrumbs, fingerprinting
      sentry-user-identity.tsx  # Syncs NextAuth session → Sentry user
```

### next.config.mjs Integration

```javascript
import { withSentryConfig } from "@sentry/nextjs/config"

const nextConfig = {
  serverExternalPackages: ["@sentry/profiling-node"],
}

const sentryOptions = {
  org: process.env.SENTRY_ORG,
  project: process.env.SENTRY_PROJECT,
  authToken: process.env.SENTRY_AUTH_TOKEN,
  silent: !process.env.CI,
  sourcemaps: { delete: true }, // delete client source maps after the upload
  release: { name: process.env.NEXT_PUBLIC_APP_VERSION },
}

// Skip during container builds to save ~1GB memory
const skip = process.env.NEXT_PUBLIC_SENTRY_SKIP_BUILD === "1"
export default skip ? nextConfig : withSentryConfig(nextConfig, sentryOptions)
```

To get past ad blockers, set `tunnel: true` in the browser `Sentry.init` and
add `Sentry.serveTunnelIntegration()` to the server and edge ones. That
replaces the deprecated `tunnelRoute` option. Every browser event then passes
through your server.

### Instrumentation Hook

```typescript
// src/instrumentation.ts
import * as Sentry from "@sentry/nextjs"

export async function register() {
  if (process.env.NEXT_RUNTIME === "nodejs") {
    await import("../sentry.server.config")
  }
  if (process.env.NEXT_RUNTIME === "edge") {
    await import("../sentry.edge.config")
  }
}

export const onRequestError = Sentry.captureRequestError
```

### Next.js Error Boundaries

```tsx
// src/app/error.tsx — route-level
"use client"
import * as Sentry from "@sentry/nextjs"
import { useEffect } from "react"

export default function Error({ error, reset }: { error: Error & { digest?: string }; reset: () => void }) {
  useEffect(() => {
    Sentry.captureException(error, {
      tags: { errorBoundary: "route" },
      extra: { digest: error.digest },
    })
  }, [error])
  return <div><h2>Something went wrong</h2><button onClick={reset}>Try again</button></div>
}
```

### Router Transition Instrumentation

```typescript
// src/instrumentation-client.ts (at the end)
export const onRouterTransitionStart = Sentry.captureRouterTransitionStart
```

## Structured Logging

`Sentry.logger` sends logs that link to the errors and traces around them. No
option turns it on. To forward `console.*` calls too, add
`Sentry.consoleLoggingIntegration()`.

```typescript
Sentry.logger.info("Order created", { orderId: order.id });
Sentry.logger.error("Payment failed", { orderId: order.id, reason });
```

```typescript
Sentry.init({
  dsn: process.env.SENTRY_DSN,

  // Filter logs before sending
  beforeSendLog(log) {
    const isProduction = process.env.NODE_ENV === "production"
    // Drop verbose logs in production
    if (isProduction && (log.level === "trace" || log.level === "debug")) {
      return null
    }
    // Strip sensitive attributes
    if (log.attributes) {
      for (const key of Object.keys(log.attributes)) {
        if (/password|token|secret|authorization|cookie/i.test(key)) {
          delete log.attributes[key]
        }
      }
    }
    return log
  },
})
```

## Profiling

### Node.js (Server-Side)

```typescript
import { nodeProfilingIntegration } from "@sentry/profiling-node"

Sentry.init({
  dsn: process.env.SENTRY_DSN,
  tracesSampleRate: 0.1,          // "trace" profiles only sampled traces
  profileSessionSampleRate: 1.0,  // Decided once per process start
  profileLifecycle: "trace",      // Profile while a sampled span is active
  integrations: [nodeProfilingIntegration()],
})
```

For Next.js, add `@sentry/profiling-node` to `serverExternalPackages` (native bindings).

### Browser (Client-Side)

```typescript
Sentry.init({
  dsn: process.env.NEXT_PUBLIC_SENTRY_DSN,
  tracesSampleRate: 0.1,
  profileSessionSampleRate: 1.0,
  profileLifecycle: "trace",
  integrations: [
    Sentry.browserTracingIntegration(),
    Sentry.browserProfilingIntegration(),
  ],
})
```

Uses the JS Self-Profiling API (Chromium-based browsers only). The page must be
served with the header `Document-Policy: js-profiling`, or nothing is recorded.

## Session Replay

```typescript
Sentry.init({
  replaysSessionSampleRate: 0.1, // 10% of sessions
  replaysOnErrorSampleRate: 1.0, // 100% when errors occur
  integrations: [
    Sentry.replayIntegration({
      maskAllText: true,   // Privacy: mask all text
      blockAllMedia: true, // Privacy: block media elements
    }),
  ],
})
```

## Feedback Widget

```typescript
Sentry.init({
  integrations: [
    Sentry.feedbackIntegration({
      colorScheme: "system",
      autoInject: true,
      enableScreenshot: true,
      showBranding: false,
      useSentryUser: { email: "email", name: "username" }, // Pre-fill from Sentry.setUser()
    }),
  ],
})
```

## Event Filtering

### Error Filtering (beforeSend)

```typescript
Sentry.init({
  // Ignore known noise patterns
  ignoreErrors: [
    /chrome-extension:\/\//,
    /moz-extension:\/\//,
    "Network request failed",
    "Failed to fetch",
    /^AbortError(:|$)/, // anchored: a bare "AbortError" string is a substring match
  ],

  // Strip sensitive data from events
  beforeSend(event, hint) {
    // Suppress an error *class* here, not in ignoreErrors
    if (hint.originalException instanceof KnownNoiseError) return null

    const headers = event.request?.headers
    if (headers) {
      delete headers.authorization
      delete headers.cookie
      delete headers["x-api-key"]
    }
    return event
  },
})
```

**`ignoreErrors` matches text, not types.** A string pattern matches as a
**substring** (`value.includes(pattern)`) against `event.message`, the last
exception's `value`, and `` `${type}: ${value}` ``. So `"AuthError"` also
silences `PodioAuthError` and any message containing the word. Use anchored
`RegExp`s for class names. To drop an error class, test
`hint.originalException instanceof X` in `beforeSend`. That field holds the
thrown object only on the exception path. After `captureMessage` it holds the
message string.

### `captureConsoleIntegration` — Two Event Shapes

`captureConsoleIntegration({ levels: ["error"] })` turns each `console.error`
into an event, and the call's arguments decide which kind:

| Arguments | Path | Event carries |
|-----------|------|---------------|
| No argument is an `Error` | `captureMessage` | `event.message` = the arguments joined with spaces |
| Any argument is an `Error` | `captureException` on the first one | no `event.message`; the `Error`'s value and stack, raw args in `extra.arguments` |

Consequences:

- On the message path, Sentry groups by message text. An interpolated id, date
  or response body therefore creates one issue per value. To keep them
  together, set a fingerprint from the static prefix in `beforeSend`.
- On the exception path, context you logged as a prefix (`"[Podio] fetch
  failed:", err`) survives only in `extra.arguments`. If `beforeSend` scrubs
  `extra`, copy the prefix to a tag first.

### Span Filtering (ignoreSpans, beforeSendSpan)

```typescript
Sentry.init({
  // Drop health checks and static assets. Matching the root span drops
  // everything under it.
  ignoreSpans: [
    { name: /^GET \/(api\/health|_next\/)/, op: "http.server" },
  ],
  // Rewrite what is sent. This callback cannot drop a span.
  beforeSendSpan(span) {
    if (span.is_segment) {
      span.name = span.name.replace(/\/[0-9a-f-]{36}/g, "/:id")
    }
    return span
  },
})
```

`is_segment` marks the root span, which replaced the transaction. A
`beforeSendTransaction` or `ignoreTransactions` left over from v10 is never
called: the SDK logs one warning at startup, and the health checks it dropped
are sent again. `traceLifecycle: "static"` brings transactions back until v12.

## Enrichment Helpers

### Custom Contexts

```typescript
// Domain-specific structured context
Sentry.setContext("ai_operation", {
  operation: "generate-description",
  model: modelId,
  entityType: "theme",
  entityId: "theme-123",
})

Sentry.setContext("sync_operation", {
  source: "external-api",
  operation: "import",
  entityCount: 42,
})
```

### Breadcrumb Categories

```typescript
const CATEGORIES = {
  EXTERNAL_API: "external-api",
  AI_OPERATION: "ai-operation",
  SYNC_OPERATION: "sync-operation",
  AUTH: "auth",
} as const

Sentry.addBreadcrumb({
  category: CATEGORIES.EXTERNAL_API,
  message: "GET https://api.example.com/themes",
  level: "info",
  data: { service: "theme-api", method: "GET", status: 200 },
})
```

### Custom Fingerprinting

Group related errors by service instead of stack trace:

```typescript
function captureUpstreamError(error: Error, service: string, extra?: Record<string, unknown>) {
  Sentry.captureException(error, {
    fingerprint: ["upstream-service", service],
    tags: { errorType: "upstream", service },
    extra,
  })
}
```

### User Identity Sync (React/Next.js)

```tsx
"use client"
import * as Sentry from "@sentry/nextjs"
import { useSession } from "next-auth/react"
import { useEffect } from "react"

export function SentryUserIdentity() {
  const { data: session } = useSession()
  useEffect(() => {
    if (session?.user) {
      Sentry.setUser({ id: session.user.id, email: session.user.email ?? undefined })
    } else {
      Sentry.setUser(null)
    }
  }, [session])
  return null
}
```

### Fire-and-Forget Operations

Track non-critical background operations without blocking requests:

```typescript
function recordFireAndForgetFailure(
  error: unknown,
  context: { operation: string; entityType?: string; entityId?: string },
) {
  const message = error instanceof Error ? error.message : String(error)
  console.error(`[fire-and-forget] ${context.operation} failed:`, message)
  Sentry.addBreadcrumb({
    category: "fire-and-forget",
    level: "error",
    message: `${context.operation} failed: ${message}`,
    data: context,
  })
}
```

## Troubleshooting

### Events Not Appearing

```typescript
// Verify DSN
console.log("Sentry DSN:", process.env.SENTRY_DSN);

// Force flush before exit
await Sentry.close(2000);
```

### Source Maps Not Working

1. Check that the deployed files are the ones the CLI injected: each ends with a
   `//# debugId=` comment
2. Check source maps uploaded: Project Settings > Source Maps
3. Check that the build writes `.map` files (`sourceMap: true` in tsconfig.json,
   or the bundler's own setting)
4. Only files uploaded with `--no-rewrite` and no debug ID are matched by
   `release`, which must then be the same in the SDK and the upload

### Performance Data Missing

- Set `tracesSampleRate` or `tracesSampler`. With neither, tracing is off
- `tracesSampleRate: 0` leaves tracing on and samples nothing. To turn it off,
  omit the option
- Library spans missing on Node.js: start with `--import ./instrument.js`
- Tags missing on spans: v11 does not copy scope tags to them. Use
  `Sentry.setAttribute()`
