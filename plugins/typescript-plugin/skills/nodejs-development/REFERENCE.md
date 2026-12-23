# Node.js Development Reference

Comprehensive reference for debugging patterns, Vue 3 component structure, Vite configuration, production debugging, and framework integration.

## Debugging Patterns

### Chrome DevTools

**Remote Debugging Setup**
```bash
# Start Node.js with inspector
node --inspect app.js
# Or break on first line
node --inspect-brk app.js

# Bun debugging
bun --inspect app.ts
```

For another port write `--inspect=127.0.0.1:9230`. Never bind the inspector to
`0.0.0.0`: whoever reaches the port can run code in the process. Reach a remote
host through an SSH tunnel to its local port instead.

**Chrome DevTools Access**:
1. Open `chrome://inspect` in Chrome
2. Click "Configure" and add `localhost:9229`
3. Click "inspect" on your Node process
4. Use Sources tab for breakpoints, Console for REPL

**Advanced Debugging Features**:
- **Breakpoints**: Click line number in Sources tab
- **Conditional breakpoints**: Right-click line, add condition
- **Logpoints**: Right-click line, add log message
- **Watch expressions**: Monitor variable values
- **Call stack**: Navigate execution flow
- **Scope inspection**: View local/closure/global variables

### Node.js Inspector

**Programmatic Debugging**
```javascript
// Add breakpoint in code
debugger;

// Conditional debugging
if (process.env.DEBUG) {
    debugger;
}

// Inspect object
console.dir(obj, { depth: null, colors: true });

// Trace function calls
console.trace('Call stack');
```

**REPL Debugging**
```bash
node inspect app.js

# REPL commands:
# cont, c - Continue execution
# next, n - Step to next line
# step, s - Step into function
# out, o  - Step out of function
# repl    - Enter REPL to inspect
# watch('expr') - Watch expression
# setBreakpoint(), sb() - Set breakpoint
```

### Heap Snapshots & Memory Analysis

**Generating Heap Snapshots**
```javascript
const v8 = require('v8');

// Writes the file itself and returns its name
v8.writeHeapSnapshot(`./heap-${Date.now()}.heapsnapshot`);
```

**Memory Leak Detection**
```javascript
// Track memory usage
const formatMemory = (bytes) => (bytes / 1024 / 1024).toFixed(2) + ' MB';

setInterval(() => {
    const usage = process.memoryUsage();
    console.log({
        heapUsed: formatMemory(usage.heapUsed),
        heapTotal: formatMemory(usage.heapTotal),
        external: formatMemory(usage.external),
        rss: formatMemory(usage.rss)
    });
}, 5000);
```

**Analyzing Heap Snapshots**:
1. Take snapshot at start: `v8.writeHeapSnapshot('before.heapsnapshot')`
2. Perform operation suspected of leaking
3. Take snapshot after: `v8.writeHeapSnapshot('after.heapsnapshot')`
4. Load both in Chrome DevTools → Memory tab
5. Compare snapshots to find retained objects

### Performance Profiling

**CPU Profiling**
```bash
# Writes CPU.<timestamp>.….cpuprofile on exit; open it in the Chrome DevTools
# Performance panel, or in VS Code
node --cpu-prof app.js

# Or profile a running process from DevTools
node --inspect app.js
```

**Programmatic Profiling**
```javascript
const { Session } = require('inspector');
const fs = require('fs');

const session = new Session();
session.connect();

session.post('Profiler.enable', () => {
    session.post('Profiler.start', () => {
        // Code to profile
        performanceHeavyOperation();

        session.post('Profiler.stop', (err, { profile }) => {
            fs.writeFileSync('./profile.cpuprofile', JSON.stringify(profile));
            session.disconnect();
        });
    });
});
```

**Flame Graphs**
```bash
# 0x drives node only; for Bun use bun --cpu-prof
npx 0x app.js
```

### Vue DevTools

**Browser Extension Setup**:
1. Install Vue DevTools extension for Chrome/Firefox
2. Development build of Vue required (automatic in dev mode)
3. Access DevTools panel in browser developer tools

**Features**:
- **Component Tree**: Inspect component hierarchy
- **Component State**: View props, data, computed
- **Events**: Monitor emitted events
- **Pinia**: State management inspection
- **Performance**: Component render performance
- **Routes**: Vue Router navigation tracking

**In a production build** (for a debug deployment, not for users) turn them on
with a compile-time flag. Vue 3 has no `app.config.devtools`:

```typescript
// vite.config.ts
export default defineConfig({
  define: { __VUE_PROD_DEVTOOLS__: true }
});
```

## Vue 3 Component Structure

### Composition API Patterns

**Basic Script Setup**
```vue
<script setup lang="ts">
import { ref, computed, watch, onMounted } from 'vue';

// Props
interface Props {
  title: string;
  count?: number;
}
const props = withDefaults(defineProps<Props>(), {
  count: 0
});

// Emits
const emit = defineEmits<{
  update: [value: number];
  delete: [];
}>();

// State
const localCount = ref(props.count);
const doubleCount = computed(() => localCount.value * 2);

// Watchers
watch(() => props.count, (newVal) => {
  localCount.value = newVal;
});

// Lifecycle
onMounted(() => {
  console.log('Component mounted');
});

// Methods
const increment = () => {
  localCount.value++;
  emit('update', localCount.value);
};
</script>

<template>
  <div class="counter">
    <h2>{{ title }}</h2>
    <p>Count: {{ localCount }} (double: {{ doubleCount }})</p>
    <button @click="increment">Increment</button>
  </div>
</template>

<style scoped>
.counter {
  padding: 1rem;
}
</style>
```

### Composables Pattern

**Creating Composables**
```typescript
// composables/useCounter.ts
import { ref, computed, readonly } from 'vue';

export function useCounter(initial = 0) {
  const count = ref(initial);
  const doubled = computed(() => count.value * 2);

  const increment = () => count.value++;
  const decrement = () => count.value--;
  const reset = () => { count.value = initial; };

  return { count: readonly(count), doubled, increment, decrement, reset };
}
```

```typescript
// composables/useFetch.ts
import { ref, shallowRef, toValue, watchEffect, onWatcherCleanup } from 'vue';
import type { MaybeRefOrGetter } from 'vue';

export function useFetch<T>(url: MaybeRefOrGetter<string>) {
  const data = shallowRef<T | null>(null);
  const error = ref<Error | null>(null);
  const loading = ref(false);

  watchEffect(async () => {
    const controller = new AbortController();
    onWatcherCleanup(() => controller.abort());
    loading.value = true;
    error.value = null;

    try {
      const response = await fetch(toValue(url), { signal: controller.signal });
      if (!response.ok) throw new Error(`HTTP ${response.status}`);
      data.value = await response.json();
    } catch (e) {
      if (!controller.signal.aborted) error.value = e as Error;
    } finally {
      if (!controller.signal.aborted) loading.value = false;
    }
  });

  return { data, error, loading };
}
```

**Using Composables**
```vue
<script setup lang="ts">
import { useCounter } from '@/composables/useCounter';
import { useFetch } from '@/composables/useFetch';

const { count, doubled, increment } = useCounter(10);

// A getter is tracked: a new count aborts the running request and refetches
const { data, error, loading } = useFetch<Item>(() => `/api/items/${count.value}`);
</script>
```

### Pinia Store Patterns

**Setup Store (Recommended)**
```typescript
// stores/user.ts
import { defineStore } from 'pinia';
import { ref, computed } from 'vue';

interface User { firstName: string; lastName: string }

export const useUserStore = defineStore('user', () => {
  // State
  const user = ref<User | null>(null);
  const token = ref<string | null>(null);

  // Getters
  const isAuthenticated = computed(() => !!user.value);
  const fullName = computed(() =>
    user.value ? `${user.value.firstName} ${user.value.lastName}` : ''
  );

  // Actions
  async function login(email: string, password: string) {
    const response = await fetch('/api/auth/login', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password })
    });
    if (!response.ok) throw new Error(`Login failed: HTTP ${response.status}`);

    const data = await response.json();
    user.value = data.user;
    token.value = data.token;
  }

  function logout() {
    user.value = null;
    token.value = null;
  }

  return { user, token, isAuthenticated, fullName, login, logout };
});
```

**Options Store**
```typescript
// stores/cart.ts
import { defineStore } from 'pinia';

interface CartItem { id: string; price: number; quantity: number }

export const useCartStore = defineStore('cart', {
  state: () => ({
    items: [] as CartItem[],
    discount: 0
  }),

  getters: {
    total: (state) =>
      state.items.reduce((sum, item) => sum + item.price * item.quantity, 0),

    totalWithDiscount(): number {
      return this.total * (1 - this.discount / 100);
    }
  },

  actions: {
    addItem(item: CartItem) {
      const existing = this.items.find(i => i.id === item.id);
      if (existing) {
        existing.quantity += item.quantity;
      } else {
        this.items.push(item);
      }
    },

    removeItem(id: string) {
      const index = this.items.findIndex(i => i.id === id);
      if (index > -1) {
        this.items.splice(index, 1);
      }
    }
  }
});
```

## Vite Configuration

### vite.config.ts

Checked with Vite 8, which bundles with Rolldown. The object form of
`rollupOptions.output.manualChunks` from Vite 7 and earlier fails the build
there; `codeSplitting.groups` replaces it. `minify: 'terser'` still works, but
only with `terser` installed.

```typescript
import { defineConfig } from 'vite';
import vue from '@vitejs/plugin-vue';
import { fileURLToPath } from 'node:url';

export default defineConfig({
  plugins: [
    vue({
      template: {
        compilerOptions: {
          // Leave these tags to the browser as custom elements
          isCustomElement: (tag) => tag.startsWith('ion-')
        }
      }
    })
  ],

  resolve: {
    alias: {
      '@': fileURLToPath(new URL('./src', import.meta.url))
    }
  },

  css: {
    preprocessorOptions: {
      scss: {
        additionalData: `@use "@/styles/variables.scss" as *;\n`
      }
    }
  },

  build: {
    // Write .map files without the sourceMappingURL comment
    sourcemap: 'hidden',

    rolldownOptions: {
      output: {
        codeSplitting: {
          groups: [
            { name: 'vue-vendor', test: /node_modules[\\/](vue|@vue|vue-router|pinia)[\\/]/ },
            { name: 'ui-vendor', test: /node_modules[\\/]vuetify[\\/]/ }
          ]
        },
        minify: { compress: { dropConsole: true } }
      }
    }
  },

  server: {
    port: 3000,
    proxy: {
      '/api': {
        target: 'http://localhost:8000',
        changeOrigin: true,
        rewrite: (path) => path.replace(/^\/api/, '')
      }
    }
  }
});
```

`dropConsole` removes every `console.*` call, `console.error` included. With
TypeScript, repeat the alias in the tsconfig that covers `src/` (in the Vite
template `tsconfig.app.json`): `"paths": { "@/*": ["./src/*"] }`.

### Environment-Specific Configuration

```typescript
import { defineConfig, loadEnv } from 'vite';

export default defineConfig(({ mode }) => {
  const env = loadEnv(mode, process.cwd(), '');

  return {
    define: {
      __APP_VERSION__: JSON.stringify(process.env.npm_package_version),
      __API_URL__: JSON.stringify(env.VITE_API_URL)
    },

    build: {
      // `vite build --mode staging`: readable output with source maps
      minify: mode === 'production',
      sourcemap: mode !== 'production'
    }
  };
});
```

## Production Debugging

### Source Maps in Production

**Generate Source Maps**
```typescript
// vite.config.ts
export default defineConfig({
  build: {
    sourcemap: 'hidden'  // or true, or 'inline'
  }
});
```

**Upload to Error Tracking**
```bash
# Upload sourcemaps to Sentry
npx sentry sourcemap upload my-org/my-project ./dist

# Or store separately and load on-demand
```

### Error Tracking Integration

**Sentry Setup**
```typescript
// main.ts
import * as Sentry from '@sentry/vue';
import { createPinia } from 'pinia';
import { createApp } from 'vue';
import App from './App.vue';
import router from './router';

const app = createApp(App);

Sentry.init({
  app,
  dsn: import.meta.env.VITE_SENTRY_DSN,
  environment: import.meta.env.MODE,
  integrations: [
    Sentry.browserTracingIntegration({ router }),
    Sentry.replayIntegration()
  ],
  tracesSampleRate: 0.1,
  replaysSessionSampleRate: 0.1,
  replaysOnErrorSampleRate: 1.0
});

app.use(createPinia()).use(router).mount('#app');
```

Options, privacy settings and other SDKs: `typescript-sentry`.

### Performance Monitoring

**Web Vitals**
```typescript
import { onCLS, onFCP, onINP, onLCP, onTTFB } from 'web-vitals';
import type { Metric } from 'web-vitals';

function sendToAnalytics({ name, value, rating }: Metric) {
  navigator.sendBeacon('/analytics', JSON.stringify({ name, value, rating }));
}

onCLS(sendToAnalytics);
onFCP(sendToAnalytics);
onINP(sendToAnalytics); // replaced FID
onLCP(sendToAnalytics);
onTTFB(sendToAnalytics);
```

**Vue Performance Tracking**
```typescript
// Development builds only
app.config.performance = true;
```

Record in the browser's Performance panel: each component shows up under
Timings as `<Name> render`, `<Name> patch` and so on. Vue clears the entries
right after measuring, so `performance.getEntriesByType('measure')` does not
return them.

## Framework Integration

### Vue Router Setup

**Router Configuration**
```typescript
// router/index.ts
import { createRouter, createWebHistory } from 'vue-router';
import type { RouteRecordRaw } from 'vue-router';
import { useUserStore } from '@/stores/user';

const routes: RouteRecordRaw[] = [
  {
    path: '/',
    component: () => import('@/layouts/DefaultLayout.vue'),
    children: [
      { path: '', name: 'home', component: () => import('@/views/Home.vue') },
      {
        path: 'about',
        name: 'about',
        component: () => import('@/views/About.vue'),
        meta: { requiresAuth: true }
      }
    ]
  },
  { path: '/login', name: 'login', component: () => import('@/views/Login.vue') }
];

const router = createRouter({
  history: createWebHistory(import.meta.env.BASE_URL),
  routes,
  scrollBehavior: (_to, _from, savedPosition) => savedPosition ?? { top: 0 }
});

// Return a location to redirect; return nothing to continue
router.beforeEach((to) => {
  const user = useUserStore();
  if (to.meta.requiresAuth && !user.isAuthenticated) {
    return { name: 'login', query: { redirect: to.fullPath } };
  }
});

export default router;
```

### Testing Setup

**Vitest Configuration**
```typescript
// vitest.config.ts
import { defineConfig, mergeConfig } from 'vitest/config';
import viteConfig from './vite.config.ts';

// Merging keeps the '@' alias and the Vue plugin; a separate config replaces
// vite.config.ts instead of extending it
export default mergeConfig(viteConfig, defineConfig({
  test: {
    environment: 'jsdom',
    coverage: {
      provider: 'v8',
      reporter: ['text', 'json', 'html']
    }
  }
}));
```

**Component Testing** (the `Counter.vue` from [Composition API Patterns](#composition-api-patterns)):
```typescript
import { describe, it, expect } from 'vitest';
import { mount } from '@vue/test-utils';
import Counter from '@/components/Counter.vue';

describe('Counter.vue', () => {
  it('renders the initial count', () => {
    const wrapper = mount(Counter, { props: { title: 'Items', count: 5 } });
    expect(wrapper.text()).toContain('Count: 5');
  });

  it('increments and emits on click', async () => {
    const wrapper = mount(Counter, { props: { title: 'Items' } });
    await wrapper.find('button').trigger('click');
    expect(wrapper.text()).toContain('Count: 1');
    expect(wrapper.emitted('update')).toEqual([[1]]);
  });
});
```
