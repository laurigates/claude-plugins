# OpenFeature SDK Installation

Read when adding the OpenFeature SDK and a provider to a project. Package names were checked against npm, PyPI, crates.io, Maven Central and the provider READMEs; install without a version so the package manager resolves the current release.

GO Feature Flag providers in every language default to **in-process** evaluation (fetch the flag configuration from the relay, evaluate locally, poll for changes). Set the remote evaluation type to send each evaluation to the relay instead.

## Node.js (server)

```bash
npm install @openfeature/server-sdk
npm install @openfeature/go-feature-flag-provider   # GO Feature Flag
npm install @openfeature/flagd-provider             # flagd
npm install @openfeature/ofrep-provider             # any OFREP-compatible backend
```

Tests need no extra package: `InMemoryProvider` ships in `@openfeature/server-sdk`.

```typescript
import { OpenFeature } from '@openfeature/server-sdk';
import { GoFeatureFlagProvider, EvaluationType } from '@openfeature/go-feature-flag-provider';

await OpenFeature.setProviderAndWait(new GoFeatureFlagProvider({
  endpoint: process.env.GOFF_RELAY_URL ?? 'http://localhost:1031',
  evaluationType: EvaluationType.InProcess, // default; EvaluationType.Remote for relay-side evaluation
  apiKey: process.env.GOFF_API_KEY,         // sent as X-API-Key when the relay sets authorizedKeys
}));
```

## Browser and React

```bash
npm install @openfeature/web-sdk
npm install @openfeature/react-sdk                    # React bindings; re-exports the web SDK API
npm install @openfeature/go-feature-flag-web-provider
```

The web provider evaluates against a static context: call `await OpenFeature.setContext({...})` when the user changes. React wiring is in the [SKILL.md React section](../SKILL.md#react).

## Python

```bash
uv add openfeature-sdk
uv add gofeatureflag-python-provider   # GO Feature Flag
uv add openfeature-provider-flagd      # flagd
```

```python
import os

from gofeatureflag_python_provider.options import EvaluationType, GoFeatureFlagOptions
from gofeatureflag_python_provider.provider import GoFeatureFlagProvider
from openfeature import api
from openfeature.evaluation_context import EvaluationContext

api.set_provider_and_wait(GoFeatureFlagProvider(options=GoFeatureFlagOptions(
    endpoint=os.getenv("GOFF_RELAY_URL", "http://localhost:1031"),
    evaluation_type=EvaluationType.INPROCESS,  # default; EvaluationType.REMOTE for relay-side evaluation
)))

client = api.get_client()
enabled = client.get_boolean_value(
    "new-feature", False, EvaluationContext(targeting_key="user-123", attributes={"email": "a@company.com"})
)
```

## Go

```bash
go get github.com/open-feature/go-sdk
go get github.com/open-feature/go-sdk-contrib/providers/go-feature-flag
```

```go
import (
	"context"
	"os"

	gofeatureflag "github.com/open-feature/go-sdk-contrib/providers/go-feature-flag/pkg"
	"github.com/open-feature/go-sdk/openfeature"
)

func initFlags(ctx context.Context) error {
	provider, err := gofeatureflag.NewProviderWithContext(ctx, gofeatureflag.ProviderOptions{
		Endpoint: os.Getenv("GOFF_RELAY_URL"), // e.g. http://localhost:1031
		// EvaluationType: gofeatureflag.EvaluationTypeRemote, // in-process is the default
	})
	if err != nil {
		return err
	}
	return openfeature.SetProviderAndWait(provider)
}

// Evaluation:
//   client := openfeature.NewClient("my-app")
//   evalCtx := openfeature.NewEvaluationContext("user-123", map[string]any{"email": "a@company.com"})
//   enabled, _ := client.BooleanValue(ctx, "new-feature", false, evalCtx)
```

For a request-scoped context (e.g. set in HTTP middleware), embed it in the `context.Context` with `openfeature.ContextWithEvaluationContext(ctx, evalCtx)` and read it back with `openfeature.EvaluationContextFromContext(ctx)`; these replace the deprecated `WithTransactionContext` and `TransactionContext`.

## Java

Maven coordinates (take the current version from Maven Central):

| Artifact | Coordinates |
|----------|-------------|
| SDK | `dev.openfeature:sdk` |
| GO Feature Flag provider | `dev.openfeature.contrib.providers:go-feature-flag` |
| flagd provider | `dev.openfeature.contrib.providers:flagd` |

## Rust

```bash
cargo add open-feature
```

The Rust SDK is pre-1.0 (0.x); check its changelog before upgrading across minor versions.
