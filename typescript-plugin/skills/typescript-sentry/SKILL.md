---
name: typescript-sentry
description: Error monitoring and performance with Sentry SDK for Bun/Node.js/Next.js — error capture, breadcrumbs, spans, cron monitoring, source maps, structured logging, profiling. Use when adding Sentry, upgrading it to v11, instrumenting cron, or uploading sourcemaps.
user-invocable: false
allowed-tools: Bash(npx sentry sourcemap inject *), Bash(npx sentry sourcemap upload *), Bash(npm pkg get *), Bash(tr *), Read, Write, Edit, Grep, Glob, TodoWrite
created: 2026-01-22
modified: 2026-12-22
reviewed: 2026-12-22
---

# TypeScript Sentry

This skill covers the **SDK-side** work: capture, spans, cron monitors, source maps, profiling, filtering. For project-level Sentry compliance (DSN hygiene, sourcemap-upload wiring in CI) use `/configure:sentry`; for local step-through debugging use `typescript-debugging`.

Examples target SDK **v11** and Sentry CLI **v4**. Check the installed major
before copying: several v10 options are gone or silently do nothing.

## Upgrading to v11

| v10 | v11 |
|-----|-----|
| `sendDefaultPii` | Removed. `dataCollection` controls each category, and **unset collects more than v10 did**: user info, HTTP bodies, query data, GenAI inputs and outputs |
| `enableLogs: true` | Removed. Calling `Sentry.logger.*` or adding a logging integration sends logs |
| `beforeSendTransaction`, `ignoreTransactions` | **No-op** by default, because spans are streamed. Use `ignoreSpans` to drop and `beforeSendSpan` to modify, or set `traceLifecycle: "static"` |
| Scope tags and extra on spans | Not applied to streamed spans. Use `Sentry.setAttribute()` |
| `node --require ./instrument.js` | Not supported. Use `node --import ./instrument.js` |
| `setupExpressErrorHandler(app)` | Deprecated. `expressIntegration()` captures route errors itself |
| `withSentryConfig` from `@sentry/nextjs` | Import it from `@sentry/nextjs/config` |

## Core Expertise

Sentry provides error monitoring and performance tracking:
- Automatic error capture with stack traces
- Performance monitoring with distributed tracing
- Cron job monitoring for scheduled tasks
- Source map integration for readable TypeScript traces
- Rich context with tags, breadcrumbs, and user data
- Structured logging with `Sentry.logger`
- CPU/JS profiling (Node.js + browser)
- Session replay with privacy controls
- User feedback widget
- Enrichment helpers (custom contexts, breadcrumb categories, fingerprinting)

## Installation

### Bun

```bash
bun add @sentry/bun
```

### Node.js

```bash
bun add @sentry/node @sentry/profiling-node
```

### Next.js

```bash
bun add @sentry/nextjs @sentry/profiling-node
```

### React/Browser

```bash
bun add @sentry/react
# or
bun add @sentry/browser
```

## Error Capturing

### captureException

```typescript
try {
  await riskyOperation();
} catch (error) {
  Sentry.captureException(error);
  throw error; // Re-throw if needed
}
```

### With Context

```typescript
Sentry.captureException(error, {
  tags: {
    feature: "checkout",
    paymentProvider: "stripe",
  },
  extra: {
    orderId: order.id,
    userId: user.id,
    cartItems: cart.items.length,
  },
  level: "error", // fatal, error, warning, info, debug
});
```

### captureMessage

```typescript
// Simple message
Sentry.captureMessage("User completed onboarding");

// With level
Sentry.captureMessage("Rate limit approaching", "warning");

// With context
Sentry.captureMessage("Payment failed", {
  level: "error",
  tags: { gateway: "stripe" },
  extra: { errorCode: "card_declined" },
});
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Install Bun | `bun add @sentry/bun` |
| Install Node | `bun add @sentry/node` |
| Install Next.js | `bun add @sentry/nextjs @sentry/profiling-node` |
| Install React | `bun add @sentry/react` |
| Install CLI | `bun add -D sentry` |
| Upload maps | `npx sentry sourcemap upload my-org/my-project ./dist` (injects missing debug IDs itself) |
| Setup wizard | `npx @sentry/wizard@latest -i sourcemaps` |
| Test capture | `Sentry.captureMessage("Test from dev")` |

## Quick Reference

### Capture Methods

| Method | Purpose |
|--------|---------|
| `captureException(error)` | Capture error with stack trace |
| `captureMessage(msg)` | Capture text message |
| `captureCheckIn(opts)` | Cron job check-in |
| `addBreadcrumb(crumb)` | Add navigation/action trail |

### Context Methods

| Method | Purpose |
|--------|---------|
| `setTag(key, value)` | Add filterable tag |
| `setExtra(key, value)` | Add debug data |
| `setUser(user)` | Set user context |
| `withScope(callback)` | Scoped context |

### Performance Methods

| Method | Purpose |
|--------|---------|
| `startSpan(opts, callback)` | Create performance span |
| `withMonitor(slug, callback)` | Monitor cron job |

### Severity Levels

| Level | Use Case |
|-------|----------|
| `fatal` | App crash, unrecoverable |
| `error` | Error requiring attention |
| `warning` | Potential issue |
| `info` | Informational |
| `debug` | Debugging only |

### Configuration Options

| Option | Description |
|--------|-------------|
| `dsn` | Project data source name |
| `environment` | Environment name (production, staging) |
| `release` | Application version |
| `tracesSampleRate` | Trace sample rate (0.0-1.0) |
| `tracesSampler` | Dynamic sampling function |
| `dataCollection` | What to collect: `userInfo`, `cookies`, `httpHeaders`, `httpBodies`, `databaseQueryData`, `genAI`, … |
| `integrations` | SDK integrations array |
| `profileSessionSampleRate` | Profiling sample rate (0.0-1.0) |
| `profileLifecycle` | `"trace"` profiles every traced request |
| `replaysSessionSampleRate` | Session replay sample rate |
| `replaysOnErrorSampleRate` | Replay capture rate on errors |
| `ignoreErrors` | Error patterns to suppress; strings match as **substrings** (see REFERENCE.md) |
| `beforeSend` | Filter/modify events before sending |
| `ignoreSpans` | Drop spans by name, op or attributes; an ignored root span drops its whole trace segment |
| `beforeSendSpan` | Modify spans before sending; it cannot drop them |
| `beforeSendLog` | Filter structured logs before sending |

For detailed examples, advanced patterns, and best practices, see [REFERENCE.md](REFERENCE.md).
