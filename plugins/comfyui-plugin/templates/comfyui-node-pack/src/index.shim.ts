// {{ display_name }} — ComfyUI frontend extension (CSS/shim pack).
//
// TypeScript source in `src/`, built to ESM via `bun build` and emitted to
// `web/dist/` (served at /extensions/{{ project-name }}/index.js — the pack directory
// name IS the URL segment). Do not rename the pack dir without syncing
// EXT_NAME below. See ADR-0001.
//
// Pattern ("the shim vein"): a home for SMALL, individually-toggleable stopgap
// fixes that paper over upstream ComfyUI-frontend bugs. Unlike the sibling
// packs there is NO modal and NO widget hook — each shim injects a scoped,
// managed `<style>` tag (driven by a boolean setting) and the pack registers
// commands. Every shim links the upstream issue it papers over (in `upstream`
// + the settings tooltip) and is deleted the release the upstream fix ships.
//
// CSS selectors should target stable `data-testid` hooks where the frontend
// provides them; anything keyed on compiled Tailwind class chains is brittle
// across frontend releases and is expected to rot — each shim must FAIL SOFT
// (a dead selector styles nothing, never throws).
//
// This variant has NO @laurigates/comfy-modal-kit dependency — there is no widget to
// hook and no modal to open. The CSS-shim lifecycle helpers are exported and
// unit-tested (tests/js); the registerExtension wiring below is exercised in
// the manual browser matrix.
//
// ComfyUI serves its frontend API at runtime from `/scripts/app.js`. The
// emitted import string stays `/scripts/app.js` (bun's `--external '/scripts/*'`
// keeps it unbundled); the type is supplied via a `paths` mapping in
// tsconfig.json that points the import at `src/comfyui-shims.d.ts`. See ADR-0001.
import type { ComfyApp } from "@comfyorg/comfyui-frontend-types";
import { app } from "/scripts/app.js";

const EXT_NAME = "{{ project-name }}";

// ============================================================
// Shim registry
// ============================================================

export interface CssShim {
  /** PascalCase suffix of the `{{ display_identifier }}.<Id>` boolean setting. */
  id: string;
  /** Settings-UI label. */
  name: string;
  /** Upstream issue this shim papers over. Delete the shim when it closes. */
  upstream: string;
  /** One-line settings tooltip (the upstream URL is appended). */
  tooltip: string;
  css: string;
}

// Placeholder shim — replace with a real stopgap. Every shim MUST link an
// upstream issue and carry non-empty css/tooltip (asserted in tests/js). The
// selector below is inert (nothing matches `[data-testid="{{ short_name }}-example"]`),
// so it fails soft until you point it at a real hook.
const exampleShim: CssShim = {
  id: "Example",
  name: "{{ display_name }} example shim",
  upstream: "https://github.com/Comfy-Org/ComfyUI_frontend/issues",
  tooltip: "Replace this placeholder with a real stopgap for an upstream frontend bug.",
  css: `
[data-testid="{{ short_name }}-example"] {
  outline: 1px solid transparent;
}
`,
};

export const SHIMS: CssShim[] = [exampleShim];

// ============================================================
// CSS shim lifecycle — one managed <style> per shim, idempotent
// ============================================================

export function styleElementId(shim: Pick<CssShim, "id">): string {
  return `${EXT_NAME}-${shim.id}`;
}

export function applyCssShim(shim: CssShim, doc: Document = document): void {
  if (doc.getElementById(styleElementId(shim))) return;
  const style = doc.createElement("style");
  style.id = styleElementId(shim);
  style.textContent = `/* ${EXT_NAME}: ${shim.name} — stopgap for ${shim.upstream} */${shim.css}`;
  doc.head.appendChild(style);
}

export function removeCssShim(shim: Pick<CssShim, "id">, doc: Document = document): void {
  doc.getElementById(styleElementId(shim))?.remove();
}

// ============================================================
// Wiring — a boolean setting per shim (apply/remove on change) + a command
// ============================================================

type ExtensionSettings = NonNullable<Parameters<ComfyApp["registerExtension"]>[0]["settings"]>;
// frontend-types 1.59+ types a setting `id` as `keyof Settings` (the core
// `Comfy.*` keys only), so a pack's own ids need this cast (issue #3705).
type SettingParam = ExtensionSettings[number];

function shimSettings(): ExtensionSettings {
  return SHIMS.map((shim) => ({
    id: `{{ display_identifier }}.${shim.id}` as SettingParam["id"],
    name: shim.name,
    type: "boolean",
    defaultValue: true,
    tooltip: `${shim.tooltip} Stopgap for ${shim.upstream}`,
    // Fires once at registration with the stored value, then on every toggle.
    onChange: (value: unknown) => {
      if (value) applyCssShim(shim);
      else removeCssShim(shim);
    },
  })) as ExtensionSettings;
}

app.registerExtension({
  name: "comfy.{{ short_name }}",
  settings: shimSettings(),
  commands: [
    {
      id: "{{ short_name }}.reapply-shims",
      label: "Re-apply {{ display_name }} CSS shims",
      // TODO: replace with a real command, or drop `commands`/`menuCommands`
      // entirely if this pack is settings-only.
      function: () => {
        for (const shim of SHIMS) applyCssShim(shim);
      },
    },
  ],
  menuCommands: [
    {
      path: ["Extensions", "{{ display_name }}"],
      commands: ["{{ short_name }}.reapply-shims"],
    },
  ],
});
