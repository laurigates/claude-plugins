// {{ display_name }} — ComfyUI frontend extension (standalone-modal pack).
//
// TypeScript source in `src/`, built to ESM via `bun build` and emitted to
// `web/dist/` (served at /extensions/{{ project-name }}/index.js — the pack directory
// name IS the URL segment). Renaming the pack dir also changes any
// /{{ py_module }}/ fetch path you add below. See ADR-0001.
//
// Pattern ("the standalone-modal vein"): instead of intercepting a per-node
// widget, this pack opens a STANDALONE modal from the app chrome — a command
// (palette/hotkey-bindable), a menu entry under Extensions > Touch Tools, and a
// row in the shared Touch Tools chooser. There are NO target widgets to hook (a
// manager, dashboard, or gallery-actions panel), so there is no TARGET_WIDGETS /
// onPointerDown wrapping. Additive + mobile-first.
//
// The shared modal primitives come from @laurigates/comfy-modal-kit. They are NOT copied
// into this pack — `bun build` INLINES the imported code into web/dist. To add
// fuzzy search to the modal, import the matcher from the same package:
//   import { fuzzyRank, highlightMatches } from "@laurigates/comfy-modal-kit";
//   fuzzyRank(query, [primaryField, ...otherFields]) -> { score, primaryMatches } | null
import {
  installHubButton,
  makeHubEntry,
  openModalShell,
  registerHubEntry,
} from "@laurigates/comfy-modal-kit";
// ComfyUI serves its frontend API at runtime from `/scripts/app.js`. The
// emitted import string stays `/scripts/app.js` (bun's `--external '/scripts/*'`
// keeps it unbundled); the type is supplied via a `paths` mapping in
// tsconfig.json that points the import at `src/comfyui-shims.d.ts`. See ADR-0001.
import { app } from "/scripts/app.js";

// ============================================================
// Modal
// ============================================================

// CONTRACT: openModalShell has NO `body` option — it returns a controller
// ({ bodyEl, close, setBusy, setStatus, ... }) with an EMPTY bodyEl that you
// fill AFTER opening. Passing `body:` is silently ignored and the dialog
// renders empty (a bug that passes green unit tests — only a jsdom/browser
// check catches it). Always: open, then modal.bodyEl.appendChild(...).
//
// Exported so the jsdom mount smoke test (tests/js) can call it without the app
// chrome and assert the body is non-empty. Replace the placeholder body with the
// real manager/dashboard UI; use fuzzyRank for search and fetch
// /{{ py_module }}/… for any backend data.
export function openShell(): ReturnType<typeof openModalShell> {
  const modal = openModalShell({
    title: "{{ display_name }}",
    onClose: () => {},
  });

  // TODO: build the real modal body. This skeleton proves the modal-shell
  // wiring works end to end. Use fuzzyRank for search.
  const body = document.createElement("div");
  body.className = "{{ short_name }}-body";
  body.textContent = "{{ display_name }} — implement me.";
  modal.bodyEl.appendChild(body);

  return modal;
}

// ============================================================
// Wiring — launch the modal from the app chrome, not a node widget
// ============================================================

// The family's chrome entry point, built by the kit rather than hand-written.
// makeHubEntry bakes in the conventions ADR-0002 fixed after three packs each
// hand-rolled these fields three different ways: the shared submenu
// (Extensions > Touch Tools), kebab `<short-name>.<action>` command ids,
// PrimeIcons — the ONLY icon format guaranteed to render for a runtime-loaded
// extension — and one safe-open boundary so a throwing opener becomes a
// copyable error toast instead of an exception inside ComfyUI's dispatch.
//
// Pick an icon from https://primeng.org/icons (`pi pi-*`). Do NOT use an
// iconify/lucide class here: nothing in the family does, and it will not render.
const entry = makeHubEntry({
  id: "{{ short_name }}.open",
  label: "{{ display_name }}",
  icon: "pi pi-th-large",
  tooltip: "Open {{ display_name }}",
  description: "{{ description }}",
  failSummary: "{{ display_name }} failed to open",
  open: openShell,
});

app.registerExtension({
  name: "comfy.{{ short_name }}",
  // TWO SIBLING SPREADS, and their key-disjointness is the guarantee — do NOT
  // hand-merge the arrays. makeHubEntry returns only `commands` / `menuCommands`
  // (plus the inert `hubEntry` field); installHubButton returns only
  // `actionBarButtons`, or `{}` once another inlined kit copy has already
  // claimed the single family button. The family owns exactly ONE action-bar
  // button — the Touch Tools hub — so adding a per-pack button here would be a
  // second one competing for the same scarce corner on a phone.
  ...entry,
  ...installHubButton(),
  setup() {
    // Registered HERE, not at module evaluation. Every extension file is
    // imported regardless of the disable list (extensionService.ts:55-67) while
    // invokeExtensionsAsync only iterates `enabledExtensions` (:214) — so
    // registering at module scope would list this pack in the chooser even when
    // the user has disabled it.
    registerHubEntry(entry.hubEntry);
  },
});
