---
created: 2025-12-16
modified: 2026-12-23
reviewed: 2026-12-23
name: openfeature
description: "OpenFeature vendor-agnostic feature flag SDK: installation, evaluation, providers. Use when implementing feature flags, A/B testing, or progressive rollouts."
user-invocable: false
allowed-tools: Bash(npm install *), Bash(uv add *), Bash(go get *), Read, Write, Edit, Grep, Glob
---

# OpenFeature SDK Integration

## When to Use This Skill

| Use this skill when... | Use a sibling skill instead when... |
|---|---|
| You need the vendor-agnostic OpenFeature SDK API, hooks, events and evaluation patterns | You need GO Feature Flag (GOFF) backend specifics — flag files, relay, targeting — use `go-feature-flag` |
| You are wiring an OpenFeature client and provider into application code | You want to scaffold the full feature-flag stack (SDK + provider + infra) — use `configure-feature-flags` |
| Another skill needs the canonical reference for OpenFeature semantics or provider packages | You want an audit of an existing setup before changing it — use `configure-feature-flags` |

This skill owns SDK usage and provider packages in this plugin; `go-feature-flag` owns the GOFF flag format and relay.

### Activation triggers

- User mentions "feature flags", "feature toggles", OpenFeature, flagd, or OFREP
- Project depends on `@openfeature/*`, `openfeature-sdk`, `github.com/open-feature/go-sdk`, `dev.openfeature:sdk`, or the `open-feature` crate

## Core Concepts

| Concept | Role |
|---------|------|
| **Evaluation API** | `getBooleanValue` / `getStringValue` / `getNumberValue` / `getObjectValue`, and `*Details` variants returning value, variant, reason, error code |
| **Provider** | Backend adapter (GOFF, flagd, OFREP, LaunchDarkly, in-memory, …) registered with `setProvider` |
| **Evaluation context** | `targetingKey` plus attributes used by targeting rules; set globally, per client, or per call |
| **Hooks** | `before` / `after` / `error` / `finally` stages around each evaluation |
| **Events** | `Ready`, `Error`, `Stale`, `ConfigurationChanged`, observed with `addHandler` |
| **Domain** | Name binding a client to a specific provider when an app uses more than one |

**Evaluations never throw.** On any failure (provider not ready, flag missing, type mismatch) the SDK returns the default value and records an error code. Read `*Details` to see why.

Server SDKs (Node `@openfeature/server-sdk`, Python, Go, Java) take context per evaluation. Client SDKs (`@openfeature/web-sdk`, React, mobile) use a **static context**: set it with `OpenFeature.setContext()` and evaluations are synchronous.

## SDK Installation

Install the SDK for the runtime plus one provider package. Per-language commands and GOFF provider initialization (Node server, web/React, Python, Go, Java, Rust): [references/sdk-installation.md](references/sdk-installation.md).

## Server Usage (Node.js)

```typescript
import { OpenFeature, ProviderEvents } from '@openfeature/server-sdk';
import { GoFeatureFlagProvider, EvaluationType } from '@openfeature/go-feature-flag-provider';

const provider = new GoFeatureFlagProvider({
  endpoint: process.env.GOFF_RELAY_URL ?? 'http://localhost:1031',
  evaluationType: EvaluationType.InProcess, // the default; Remote sends every evaluation to the relay
});

OpenFeature.addHandler(ProviderEvents.Error, (details) => console.error('flag provider error', details));
await OpenFeature.setProviderAndWait(provider); // resolves when ready, rejects if init fails

const client = OpenFeature.getClient();
const context = { targetingKey: user.id, email: user.email, plan: user.plan };

const enabled = await client.getBooleanValue('new-feature', false, context);
const color = await client.getStringValue('button-color', '#000000', context);
const limit = await client.getNumberValue('max-items', 10, context);
const config = await client.getObjectValue('feature-config', {}, context);
```

### Inspecting failures

```typescript
const details = await client.getBooleanDetails('risky-feature', false, context);
if (details.errorCode) {
  logger.warn('flag fell back to default', { flag: details.flagKey, errorCode: details.errorCode, message: details.errorMessage });
}
// details.value, details.variant, details.reason ('TARGETING_MATCH' | 'SPLIT' | 'DEFAULT' | 'DISABLED' | 'ERROR' | …)
```

### Global context and hooks

```typescript
import type { Hook } from '@openfeature/server-sdk';

OpenFeature.setContext({ service: 'checkout-api', region: process.env.REGION ?? 'unknown' }); // merged into every evaluation

const loggingHook: Hook = {
  before: (hookContext) => { logger.debug('evaluating', hookContext.flagKey); },
  after: (hookContext, details) => { metrics.increment(`feature_flag.${hookContext.flagKey}.${details.variant ?? 'default'}`); },
  error: (hookContext, err) => { logger.error('flag evaluation error', { flag: hookContext.flagKey, err }); },
};

OpenFeature.addHooks(loggingHook); // global; client.addHooks() scopes to one client
```

## React

```tsx
import { OpenFeature, OpenFeatureProvider, useFlag, useBooleanFlagValue, useSuspenseFlag } from '@openfeature/react-sdk';
import { GoFeatureFlagWebProvider } from '@openfeature/go-feature-flag-web-provider';

await OpenFeature.setContext({ targetingKey: user.id, email: user.email });
OpenFeature.setProvider(new GoFeatureFlagWebProvider({ endpoint: import.meta.env.VITE_GOFF_RELAY_URL }));

export function App() {
  return (
    <OpenFeatureProvider>               {/* takes `domain` or `client`, not a provider */}
      <Suspense fallback={<Spinner />}> {/* only needed for hooks that opt into suspense */}
        <Checkout />
      </Suspense>
    </OpenFeatureProvider>
  );
}

function Checkout() {
  const showNew = useBooleanFlagValue('new-checkout', false);
  const { value: color } = useFlag('button-color', '#000'); // also variant, reason, flagMetadata
  const { value: banner } = useSuspenseFlag('promo-banner', false); // suspends until the provider is ready
  return showNew ? <NewCheckout color={color} showBanner={banner} /> : <OldCheckout />;
}
```

Hooks re-render on context and configuration changes. They do **not** suspend by default: before the provider is ready they return the default value. To show a `<Suspense>` fallback instead, use `useSuspenseFlag` (or pass `{ suspend: true }` to a hook), or set `suspendUntilReady` and `suspendWhileReconciling` on `OpenFeatureProvider` to apply it to every hook below it.

## Testing

Use `InMemoryProvider` from the SDK itself (`@openfeature/server-sdk` or `@openfeature/web-sdk`; the separate in-memory package was removed) for deterministic flags. Fixtures and mocking: [references/testing.md](references/testing.md).

## Best Practices

- **Register the provider before serving traffic.** `await setProviderAndWait()` in the bootstrap path; evaluations before readiness return defaults with `PROVIDER_NOT_READY`.
- **Choose defaults as the safe behaviour.** The default is what users get whenever the provider is down.
- **Namespace flag keys** (`checkout.new-payment-flow`), and give each flag an owner and a removal date.
- **Remove flags that always serve one variation** — a hook counting variants per flag finds them.
- **Close the SDK on shutdown** (`await OpenFeature.close()`) so providers flush exported events.

## Documentation

- Specification: https://openfeature.dev/specification
- Evaluation API: https://openfeature.dev/docs/reference/concepts/evaluation-api
- Hooks: https://openfeature.dev/docs/reference/concepts/hooks
- Events: https://openfeature.dev/docs/reference/concepts/events
- React SDK: https://openfeature.dev/docs/reference/technologies/client/web/react
- Ecosystem (providers): https://openfeature.dev/ecosystem

## Related

- `go-feature-flag` — GOFF flag format, relay proxy, CLI
- `/configure:feature-flags` — scaffold the stack in a project
