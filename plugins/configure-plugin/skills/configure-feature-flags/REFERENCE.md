# configure-feature-flags Reference

App-side templates this skill scaffolds: a flag client module, an evaluation-context helper, and HTTP middleware. Everything else has one home in a sibling skill; take it from there rather than copying it into this file.

| Need | Source |
|------|--------|
| SDK and provider install commands, provider initialization per language | `openfeature` → [references/sdk-installation.md](../openfeature/references/sdk-installation.md) |
| React wiring | `openfeature` → [SKILL.md, React section](../openfeature/SKILL.md#react) |
| In-memory provider test file | `openfeature` → [references/testing.md](../openfeature/references/testing.md) |
| `flags.goff.yaml` shapes, targeting queries, rollouts | `go-feature-flag` SKILL.md and [REFERENCE.md](../go-feature-flag/REFERENCE.md) |
| `goff-proxy.yaml`, Docker Compose, Kubernetes, exporters, notifiers | `go-feature-flag` → [references/relay-proxy.md](../go-feature-flag/references/relay-proxy.md) |
| CI lint step, evaluating against a relay | `go-feature-flag` → [references/cli-and-troubleshooting.md](../go-feature-flag/references/cli-and-troubleshooting.md) |

## Node.js / TypeScript

### Flag client module (`src/featureFlags.ts`)

```typescript
import { OpenFeature, type EvaluationContext } from '@openfeature/server-sdk';
import { GoFeatureFlagProvider } from '@openfeature/go-feature-flag-provider';

export async function initializeFeatureFlags(): Promise<void> {
  await OpenFeature.setProviderAndWait(new GoFeatureFlagProvider({
    endpoint: process.env.GOFF_RELAY_URL ?? 'http://localhost:1031',
    apiKey: process.env.GOFF_API_KEY,
  }));
}

export const featureFlags = () => OpenFeature.getClient();

export function createEvaluationContext(user?: {
  id: string;
  email?: string;
  groups?: string[];
  attributes?: Record<string, string | number | boolean>;
}): EvaluationContext {
  if (!user) return { targetingKey: 'anonymous', anonymous: true };
  return {
    targetingKey: user.id,
    ...(user.email && { email: user.email }),
    ...(user.groups && { groups: user.groups }),
    ...user.attributes,
  };
}

export async function shutdownFeatureFlags(): Promise<void> {
  await OpenFeature.close(); // flushes exported evaluation events
}
```

Call `initializeFeatureFlags()` before the server starts listening and `shutdownFeatureFlags()` on SIGTERM.

`setProviderAndWait` rejects when the relay is unreachable (Python's
`set_provider_and_wait` raises, Go's `SetProviderAndWait` returns the error).
Catch and log it at the call site unless the app must not start without flags:
evaluations then return the default value passed in code.

### Express middleware (`src/middleware/featureFlags.ts`)

```typescript
import type { NextFunction, Request, Response } from 'express';
import type { Client, EvaluationContext } from '@openfeature/server-sdk';
import { createEvaluationContext, featureFlags } from '../featureFlags';

declare global {
  namespace Express {
    interface Request {
      flags: Client;
      flagContext: EvaluationContext;
      // Set by your auth middleware. Drop this line if its types declare `user`.
      user?: { id: string; email?: string; roles?: string[] };
    }
  }
}

export function featureFlagMiddleware() {
  return (req: Request, _res: Response, next: NextFunction) => {
    req.flags = featureFlags();
    req.flagContext = createEvaluationContext(
      req.user ? { id: req.user.id, email: req.user.email, groups: req.user.roles } : undefined,
    );
    next();
  };
}

// In a handler:
//   if (await req.flags.getBooleanValue('checkout.new-flow', false, req.flagContext)) { ... }
```

## Python

### Flag client module (`src/feature_flags.py`)

```python
import os

from gofeatureflag_python_provider.options import GoFeatureFlagOptions
from gofeatureflag_python_provider.provider import GoFeatureFlagProvider
from openfeature import api
from openfeature.client import OpenFeatureClient
from openfeature.evaluation_context import EvaluationContext


def initialize_feature_flags() -> None:
    api.set_provider_and_wait(GoFeatureFlagProvider(options=GoFeatureFlagOptions(
        endpoint=os.getenv("GOFF_RELAY_URL", "http://localhost:1031"),
        api_key=os.getenv("GOFF_API_KEY"),
    )))


def feature_flags() -> OpenFeatureClient:
    return api.get_client()


def create_evaluation_context(user_id: str | None = None, **attributes: str | int | bool) -> EvaluationContext:
    return EvaluationContext(targeting_key=user_id or "anonymous", attributes=attributes)


def shutdown_feature_flags() -> None:
    api.shutdown()
```

## Go

### Flag client package (`pkg/featureflags/featureflags.go`)

```go
package featureflags

import (
	"context"
	"os"

	gofeatureflag "github.com/open-feature/go-sdk-contrib/providers/go-feature-flag/pkg"
	"github.com/open-feature/go-sdk/openfeature"
)

func Initialize(ctx context.Context) error {
	endpoint := os.Getenv("GOFF_RELAY_URL")
	if endpoint == "" {
		endpoint = "http://localhost:1031"
	}
	provider, err := gofeatureflag.NewProviderWithContext(ctx, gofeatureflag.ProviderOptions{
		Endpoint: endpoint,
		APIKey:   os.Getenv("GOFF_API_KEY"),
	})
	if err != nil {
		return err
	}
	return openfeature.SetProviderAndWait(provider)
}

func Client() *openfeature.Client {
	return openfeature.NewClient("app")
}

func Context(userID string, attrs map[string]any) openfeature.EvaluationContext {
	if userID == "" {
		userID = "anonymous"
	}
	return openfeature.NewEvaluationContext(userID, attrs)
}

func Shutdown() {
	openfeature.Shutdown()
}
```

## CI Environment

```yaml
env:
  GOFF_RELAY_URL: ${{ vars.GOFF_RELAY_URL }}
  GOFF_API_KEY: ${{ secrets.GOFF_API_KEY }}
```

The relay URL is configuration, not a secret; only the API key belongs in `secrets`.
