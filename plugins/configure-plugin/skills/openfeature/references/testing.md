# Testing with OpenFeature

Read when writing tests for flag-gated code. Prefer a real in-memory provider over mocking the SDK: it exercises the same evaluation path, defaults and error codes the app sees in production.

## In-Memory Provider

`InMemoryProvider` and `TypedInMemoryProvider` ship in `@openfeature/server-sdk` and `@openfeature/web-sdk` (React re-exports them), so tests need no extra package.

> The standalone `@openfeature/in-memory-provider` package was removed and its npm name now returns 404; an install of it is a dependency-confusion hazard.

```typescript
import { afterAll, beforeAll, describe, expect, it } from 'vitest';
import { OpenFeature, InMemoryProvider } from '@openfeature/server-sdk';

const provider = new InMemoryProvider({
  'new-feature': {
    variants: { on: true, off: false },
    defaultVariant: 'off',
    disabled: false,
  },
  'button-color': {
    variants: { blue: '#0066CC', green: '#00CC66' },
    defaultVariant: 'blue',
    disabled: false,
    // targeting in tests: pick a variant from the evaluation context
    contextEvaluator: (ctx) => (ctx?.targetingKey === 'beta-user' ? 'green' : 'blue'),
  },
});

describe('feature flags', () => {
  beforeAll(async () => {
    await OpenFeature.setProviderAndWait(provider);
  });

  afterAll(async () => {
    await OpenFeature.close();
  });

  it('serves the default variant', async () => {
    expect(await OpenFeature.getClient().getBooleanValue('new-feature', true)).toBe(false);
  });

  it('targets by context', async () => {
    const client = OpenFeature.getClient();
    expect(await client.getStringValue('button-color', '#000', { targetingKey: 'beta-user' })).toBe('#00CC66');
  });

  it('falls back to the default for an unknown flag', async () => {
    const details = await OpenFeature.getClient().getBooleanDetails('missing', true);
    expect(details.value).toBe(true);
    expect(details.errorCode).toBe('FLAG_NOT_FOUND');
  });
});
```

Change flags mid-test with `provider.putConfiguration({...})`; the provider emits `ConfigurationChanged`.

`TypedInMemoryProvider` takes the same shape declared `as const` and type-checks flag keys and value types at the call site.

## Mocking the Client

Mock only when the code under test receives a client by injection and the test asserts on the flag key it asked for. Mock the client object, not the module:

```typescript
import { vi } from 'vitest';
import type { Client } from '@openfeature/server-sdk';

const client = {
  getBooleanValue: vi.fn().mockResolvedValue(true),
  getStringValue: vi.fn().mockResolvedValue('green'),
} as unknown as Client;

await renderCheckout({ flags: client });
expect(client.getBooleanValue).toHaveBeenCalledWith('new-checkout', false, expect.anything());
```
