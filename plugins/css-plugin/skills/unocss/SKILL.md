---
name: UnoCSS
description: UnoCSS atomic CSS engine for on-demand utility classes. Use when setting up utility-first CSS, configuring presets (wind3/wind4, icons, typography), or integrating with Vite.
user-invocable: false
allowed-tools: Bash(npx unocss *), Read, Edit, Write, Grep, Glob, TodoWrite
created: 2026-02-13
modified: 2026-12-23
reviewed: 2026-12-23
---

# UnoCSS

UnoCSS is an on-demand atomic CSS engine. It extracts class-like tokens from your source with regular expressions, without parsing it into an AST, and generates only the CSS for the utilities it finds.

## When to Use This Skill

| Use this skill when... | Use something else when... |
|------------------------|---------------------------|
| Setting up utility-first CSS | Transpiling/minifying CSS (use Lightning CSS) |
| Configuring UnoCSS presets and rules | Linting CSS rules (use Stylelint) |
| Integrating with Vite/Nuxt/Astro | Need Tailwind-specific plugins ecosystem |
| Generating atomic CSS from class names | Writing traditional CSS architectures (BEM, etc.) |
| Using pure CSS icons via presets | Need CSS-in-JS runtime (use styled-components, etc.) |
| Replacing Tailwind CSS with faster alternative | |

## Core Expertise

- **On-demand generation**: Regex-based class extraction, no AST
- **Preset-driven**: All utilities come from presets, fully customizable
- **Framework-agnostic**: Vite, Webpack, PostCSS, Nuxt, Astro, Svelte, CLI
- **Extensible**: Custom rules, variants, shortcuts, extractors, transformers
- **Inspector**: Built-in dev tool for debugging generated utilities

## Installation

```bash
# Vite project (most common)
npm add -D unocss

# Bun
bun add -d unocss

# CLI only (the unocss package already includes it)
npm add -D @unocss/cli
```

The CLI is a project-local binary, so run it with `npx unocss` (or from a package.json script).

## Vite Integration

### Basic Setup

```typescript
// vite.config.ts
import UnoCSS from 'unocss/vite'
import { defineConfig } from 'vite'

export default defineConfig({
  plugins: [UnoCSS()]
})
```

```typescript
// main.ts - import the virtual stylesheet
import 'virtual:uno.css'
```

### Configuration File

```typescript
// uno.config.ts
import { defineConfig, presetWind3 } from 'unocss'

export default defineConfig({
  presets: [presetWind3()]
})
```

### With Lightning CSS (Recommended Combo)

```typescript
// vite.config.ts
import { defineConfig } from 'vite'
import UnoCSS from 'unocss/vite'
import browserslist from 'browserslist'
import { browserslistToTargets } from 'lightningcss'

export default defineConfig({
  plugins: [UnoCSS()],
  css: {
    transformer: 'lightningcss',
    lightningcss: {
      targets: browserslistToTargets(browserslist('>= 0.25%'))
    }
  },
  build: {
    cssMinify: 'lightningcss'
  }
})
```

### Plugin Modes

Set with `UnoCSS({ mode: '…' })`. Svelte-scoped output is a separate package, `@unocss/svelte-scoped`.

| Mode | Use Case | Setup |
|------|----------|-------|
| `global` (default) | Standard apps | `import 'virtual:uno.css'` in entry |
| `vue-scoped` | Vue component isolation | Injects into `<style scoped>` blocks |
| `shadow-dom` | Web Components | Add `@unocss-placeholder` in component styles and remove the `virtual:uno.css` import |
| `per-module` (experimental) | Module-scoped CSS | CSS sheet per module |
| `dist-chunk` (experimental) | Multi-page apps | CSS sheet per code chunk |

### Framework-Specific Plugin Order

| Framework | UnoCSS Plugin Position |
|-----------|----------------------|
| React | Before `@vitejs/plugin-react` when using the attributify preset or `babel-plugin-react-compiler` |
| Svelte/SvelteKit | Before the Svelte plugin; add `extractorSvelte` for `class:foo` syntax |
| Solid | Before `vite-plugin-solid` |
| Elm, Marko | After the framework plugin |

## CLI Usage

```bash
# Generate CSS from source files
npx unocss "src/**/*.{html,tsx,vue}" -o dist/uno.css

# Multiple glob patterns
npx unocss "src/**/*.tsx" "pages/**/*.vue" -o dist/uno.css

# Minified output
npx unocss "src/**/*.tsx" -o dist/uno.css --minify

# Output to stdout
npx unocss "src/**/*.tsx" --stdout

# Watch mode for development
npx unocss "src/**/*.tsx" -o dist/uno.css --watch

# With specific config file
npx unocss "src/**/*.tsx" -o dist/uno.css --config uno.config.ts

# Leave out preflights (included by default; presetWind4's theme variables are one of them)
npx unocss "src/**/*.tsx" -o dist/uno.css --preflights=false

# Pick the preset when there is no config file (default: wind4)
npx unocss "src/**/*.tsx" -o dist/uno.css --preset wind3
```

`--preset` is ignored when the project has a UnoCSS config. Without one, the CLI
prints `ERROR … Config file not found … loading default config` and still
generates the CSS.

## Configuration

### Presets

```typescript
// uno.config.ts
import {
  defineConfig,
  presetWind3,        // Tailwind CSS v3 compatible utilities
  presetIcons,        // Pure CSS icons from Iconify
  presetAttributify,  // Attributify mode (utilities as HTML attributes)
  presetTypography,   // Typography prose classes
  presetWebFonts,     // Web font loading
  presetMini,         // Minimal preset (subset of wind)
} from 'unocss'

export default defineConfig({
  presets: [
    presetWind3(),
    presetIcons({
      scale: 1.2,
      cdn: 'https://esm.sh/'
    }),
    presetAttributify(),
    presetTypography(),
    presetWebFonts({
      provider: 'google',
      fonts: { sans: 'Inter', mono: 'Fira Code' }
    })
  ]
})
```

### Wind3 vs Wind4

| Preset | Compatibility | Notes |
|--------|--------------|-------|
| `presetWind3()` | Tailwind CSS v3 | Stable, widely used |
| `presetWind4()` | Tailwind CSS v4 | Emits theme values as CSS variables; some theme keys differ |

Moving from `presetWind3` to `presetWind4`, check the theme keys: `presetWind4`
reads `theme.breakpoint` (singular) and silently ignores `theme.breakpoints`,
falling back to its default screen sizes. Colors stay under `theme.colors`.

### Custom Rules

```typescript
// uno.config.ts
export default defineConfig({
  rules: [
    // Static rule
    ['custom-padding', { padding: '1rem' }],
    // Dynamic rule
    [/^m-(\d+)$/, ([, d]) => ({ margin: `${Number(d) / 4}rem` })],
  ]
})
```

### Shortcuts

```typescript
// uno.config.ts
export default defineConfig({
  shortcuts: {
    'btn': 'py-2 px-4 font-semibold rounded-lg shadow-md',
    'btn-primary': 'btn bg-blue-500 text-white hover:bg-blue-700',
    'card': 'p-4 rounded-lg shadow bg-white dark:bg-gray-800',
  }
})
```

### Theme

```typescript
// uno.config.ts, for presetWind3; with presetWind4 the key is `breakpoint`
export default defineConfig({
  theme: {
    colors: {
      primary: '#3b82f6',
      secondary: '#64748b',
    },
    breakpoints: {
      sm: '640px',
      md: '768px',
      lg: '1024px',
    }
  }
})
```

### Safelist

```typescript
// uno.config.ts — pre-generate classes not found in source scanning
export default defineConfig({
  safelist: [
    'bg-red-500',
    'text-white',
    ...Array.from({ length: 5 }, (_, i) => `p-${i + 1}`)
  ]
})
```

### Layers

```typescript
// uno.config.ts — control CSS specificity ordering
export default defineConfig({
  layers: {
    components: -1,  // Before utilities
    default: 1,      // Utilities
    utilities: 2,    // Higher specificity utilities
  }
})
```

## Icons Preset

Pure CSS icons from any Iconify collection:

```bash
# Install icon collections
npm add -D @iconify-json/mdi @iconify-json/lucide
```

```typescript
// uno.config.ts
import { presetIcons } from 'unocss'

export default defineConfig({
  presets: [
    presetIcons({
      extraProperties: {
        'display': 'inline-block',
        'vertical-align': 'middle',
      }
    })
  ]
})
```

```html
<!-- Usage in templates -->
<div class="i-mdi-home text-2xl" />
<div class="i-lucide-settings w-6 h-6" />
```

## Inspector

The Vite plugin serves an inspector in development. Visit `/__unocss/` on the dev server to see:
- Generated CSS rules
- Matched classes per file
- Config overview

## DevTools Integration

```typescript
// main.ts — enable class editing in browser DevTools
import 'virtual:uno.css'
import 'virtual:unocss-devtools'
```

## Variant Groups

Shorthand for common prefixes:

```html
<!-- Without variant groups -->
<div class="hover:bg-blue-500 hover:text-white hover:font-bold" />

<!-- With variant groups -->
<div class="hover:(bg-blue-500 text-white font-bold)" />
```

Enable with transformer:

```typescript
import { transformerVariantGroup } from 'unocss'

export default defineConfig({
  transformers: [transformerVariantGroup()]
})
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Quick generate | `npx unocss "src/**/*.tsx" -o uno.css --minify` |
| Watch mode | `npx unocss "src/**/*.tsx" -o uno.css -w` |
| Check config | Read `uno.config.ts` for presets and rules |
| Check imports | Grep for `virtual:uno.css` in entry files |
| Inspect utilities | Visit `/__unocss/` in dev server |

## Quick Reference

| Flag | Alias | Description |
|------|-------|-------------|
| `--out-file <file>` | `-o` | Output filename (default: `uno.css`) |
| `--stdout` | | Write CSS to stdout |
| `--watch` | `-w` | Watch for file changes |
| `--minify` | `-m` | Minify generated CSS |
| `--config <file>` | `-c` | Config file path |
| `--preflights` | | Include preflight styles (default: true) |
| `--preset <name>` | | `wind3` or `wind4` (default) when no config file exists |
| `--debug` | | Enable debug mode |

## References

- Official docs: https://unocss.dev
- Interactive playground: https://unocss.dev/play
- Vite integration: https://unocss.dev/integrations/vite
- CLI reference: https://unocss.dev/integrations/cli
- Presets: https://unocss.dev/presets
