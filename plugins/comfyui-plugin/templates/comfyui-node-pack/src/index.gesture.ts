// {{ display_name }} — ComfyUI frontend extension (canvas-gesture pack).
//
// TypeScript source in `src/`, built to ESM via `bun build` and emitted to
// `web/dist/` (served at /extensions/{{ project-name }}/index.js — the pack directory
// name IS the URL segment). Do not rename the pack dir without syncing
// EXT_NAME below. See ADR-0001.
//
// Pattern ("the gesture vein"): instead of intercepting a single widget,
// this pack adds a CANVAS-LEVEL pointer layer. A *selected* node (single tap
// selects it) grows corner grab-handles; a drag that starts on one resizes
// the node. Additive + mobile-first: if app.canvas or the pointer model is
// absent it does nothing and native corner-handle resize still works.
// Resize writes node.pos/node.size (already serialized) so no workflow breaks.
//
// THE DESIGN CONSTRAINT: the gesture must be recognizable on the FIRST
// pointerdown. Anything that needs a second finger or a move stream to
// classify — a pinch, a swipe, a two-finger rotate — is unrecognizable until
// after the first pointerdown has already reached LiteGraph and opened a
// node-drag or canvas-pan transaction, leaving a half-open state that cannot
// be unwound cleanly. comfyui-touch-resize shipped a pinch, root-caused this,
// and replaced it with these grab-handles (touch-resize#58). A target
// hit-tested on the first pointerdown is suppressed BEFORE LiteGraph sees the
// event, so there is no transaction to recover from and none of the
// move-stream / wheel / touch-action hedges that recovery needs.
//
// This variant has NO @laurigates/comfy-modal-kit dependency — there is no widget to
// hook and no modal to open. Pure geometry helpers are exported and
// unit-tested (tests/js); the DOM/canvas wiring below is exercised in the
// manual browser matrix.
//
// ComfyUI serves its frontend API at runtime from `/scripts/app.js`. The
// emitted import string stays `/scripts/app.js` (bun's `--external '/scripts/*'`
// keeps it unbundled); the type is supplied via a `paths` mapping in
// tsconfig.json that points the import at `src/comfyui-shims.d.ts`. See ADR-0001.
import { app } from "/scripts/app.js";

const EXT_NAME = "{{ project-name }}";

// LiteGraph maps a canvas point p to screen space as (p + ds.offset) * ds.scale.
// LiteGraph.NODE_TITLE_HEIGHT = 30 (confirm against the frontend sourcemap).
const DEFAULT_TITLE_HEIGHT = 30;

// Tuning. Measure, do not guess: on touch-resize, handles placed at the BODY
// corners land ~17px from the first input/output slots, so a radius above that
// steals slot taps (link drags) on a selected node; tracing the full node
// outline instead puts them ~21px from the collapse toggle and ~45px from the
// slots. Re-measure for this pack's handle placement and keep the ceiling here
// rather than in the hit-test call site.
const CONFIG = {
  /** Screen-space grab radius around each corner handle, in px. */
  handleHitRadius: 18,
};

// ============================================================
// Types
// ============================================================

/** A screen-space rectangle. */
interface Rect {
  x: number;
  y: number;
  w: number;
  h: number;
}

/** A 2-tuple of [x, y] / [w, h] used throughout the geometry. */
type Vec2 = [number, number];

/** Which corner a grab-handle sits on. */
export type Corner = "nw" | "ne" | "sw" | "se";

/** The narrow node surface this pack reaches into. */
interface GestureNode {
  pos: Vec2;
  size: Vec2;
  computeSize?: () => Vec2;
  onResize?: (size: Vec2) => void;
}

// ============================================================
// Pure helpers (unit-tested in tests/js)
// ============================================================

/** Is screen point (x, y) inside rect {x, y, w, h}? */
export function pointInRect(x: number, y: number, rect: Rect): boolean {
  return x >= rect.x && y >= rect.y && x <= rect.x + rect.w && y <= rect.y + rect.h;
}

/** Node bounding rect (incl. title bar) in screen space. */
export function nodeScreenRect(
  node: GestureNode,
  scale: number,
  offset: Vec2,
  titleHeight = DEFAULT_TITLE_HEIGHT,
): Rect {
  const x = (node.pos[0] + offset[0]) * scale;
  const yBody = (node.pos[1] + offset[1]) * scale;
  return {
    x,
    y: yBody - titleHeight * scale,
    w: node.size[0] * scale,
    h: node.size[1] * scale + titleHeight * scale,
  };
}

/** The four corner grab-handle centres of a screen-space rect. */
export function cornerHandles(rect: Rect): { corner: Corner; x: number; y: number }[] {
  return [
    { corner: "nw", x: rect.x, y: rect.y },
    { corner: "ne", x: rect.x + rect.w, y: rect.y },
    { corner: "sw", x: rect.x, y: rect.y + rect.h },
    { corner: "se", x: rect.x + rect.w, y: rect.y + rect.h },
  ];
}

/**
 * Which corner handle of `rect` the screen point (x, y) grabs, or null.
 * This is the whole recognizer: it runs on the FIRST pointerdown, so the
 * gesture is classified before LiteGraph can open a competing transaction.
 * Nearest handle wins, so overlapping radii on a small node stay predictable.
 */
export function hitHandle(x: number, y: number, rect: Rect, radius: number): Corner | null {
  let best: Corner | null = null;
  let bestDist = radius;
  for (const h of cornerHandles(rect)) {
    const d = Math.hypot(x - h.x, y - h.y);
    if (d <= bestDist) {
      bestDist = d;
      best = h.corner;
    }
  }
  return best;
}

/**
 * New {pos, size} after dragging `corner` by (dx, dy) CANVAS units, clamped to
 * a minimum. Dragging a west/north corner moves the opposite edge, so `pos`
 * shifts by exactly the size delta — clamping both together keeps the anchored
 * corner still once the minimum is reached.
 */
export function resizedGeometry(
  startPos: Vec2,
  startSize: Vec2,
  corner: Corner,
  dx: number,
  dy: number,
  minSize: Vec2 = [0, 0],
): { pos: Vec2; size: Vec2 } {
  const west = corner === "nw" || corner === "sw";
  const north = corner === "nw" || corner === "ne";
  const w = Math.max(minSize[0], west ? startSize[0] - dx : startSize[0] + dx);
  const h = Math.max(minSize[1], north ? startSize[1] - dy : startSize[1] + dy);
  return {
    pos: [
      west ? startPos[0] + (startSize[0] - w) : startPos[0],
      north ? startPos[1] + (startSize[1] - h) : startPos[1],
    ],
    size: [w, h],
  };
}

/** Selected nodes as an array, defensively across LiteGraph variants. */
export function selectedNodes(canvas: unknown): GestureNode[] {
  if (!canvas || typeof canvas !== "object") return [];
  const c = canvas as {
    selected_nodes?: Record<string, GestureNode>;
    selectedItems?: Set<unknown>;
  };
  // `selected_nodes` is deprecated and logs a warning on every read, so it is
  // only the fallback. `selectedItems` also holds groups and reroutes; only a
  // node has `computeSize`.
  if (c.selectedItems instanceof Set) {
    return [...c.selectedItems].filter(
      (it): it is GestureNode => !!it && typeof it === "object" && "computeSize" in it,
    );
  }
  const sel = c.selected_nodes;
  return sel && typeof sel === "object" ? Object.values(sel) : [];
}

// ============================================================
// Wiring (DOM + canvas; browser-matrix tested)
// ============================================================

interface DragLock {
  pointerId: number;
  node: GestureNode;
  corner: Corner;
  startX: number;
  startY: number;
  startPos: Vec2;
  startSize: Vec2;
  minSize: Vec2;
  scale: number;
}

function installGestureLayer(): void {
  const canvas = (
    app as {
      canvas?: {
        canvas?: HTMLCanvasElement;
        ds?: { scale?: number; offset?: Vec2 };
        setDirty?: (a: boolean, b: boolean) => void;
      };
    }
  ).canvas;
  const el = canvas?.canvas; // the actual <canvas> element
  if (!el || !canvas) {
    console.warn(`[${EXT_NAME}] no canvas element — gesture layer not installed`);
    return;
  }

  let drag: DragLock | null = null;

  const localPoint = (e: PointerEvent): { x: number; y: number } => {
    const r = el.getBoundingClientRect();
    return { x: e.clientX - r.left, y: e.clientY - r.top };
  };

  // Listen at WINDOW CAPTURE, not on the canvas element. Capture descends from
  // the root, so this runs before ANY listener bound on the canvas whatever
  // order they registered in — a capture listener added to the canvas itself
  // during setup() would fire after LiteGraph's, far too late to suppress it.
  // Pointer events only: never set `touch-action`, and never swallow
  // touchstart/touchend. Comfy.SimpleTouchSupport keeps a module-global
  // touchCount (+= on touchstart, -= on touchend) and short-circuits
  // LGraphCanvas.processMouseDown while it is truthy; swallowing one side
  // drives it NEGATIVE — also truthy — and the canvas stops responding to taps
  // until resetTouchState fires on visibilitychange ("recovers only by
  // switching apps"). A pointer-only layer keeps it balanced by construction.
  window.addEventListener(
    "pointerdown",
    (e) => {
      if (drag || e.target !== el) return;
      const p = localPoint(e);
      const scale = canvas?.ds?.scale ?? 1;
      const offset = canvas?.ds?.offset ?? ([0, 0] as Vec2);
      for (const node of selectedNodes(canvas)) {
        const corner = hitHandle(
          p.x,
          p.y,
          nodeScreenRect(node, scale, offset),
          CONFIG.handleHitRadius,
        );
        if (!corner) continue;
        drag = {
          pointerId: e.pointerId,
          node,
          corner,
          startX: p.x,
          startY: p.y,
          startPos: [node.pos[0], node.pos[1]],
          startSize: [node.size[0], node.size[1]],
          minSize: typeof node.computeSize === "function" ? node.computeSize() : [0, 0],
          scale,
        };
        // Claimed here, on the first pointerdown, before the event reaches the
        // canvas — so LiteGraph never opens a node-drag or canvas-pan
        // transaction and there is nothing to unwind on pointerup.
        e.stopPropagation();
        e.preventDefault();
        return;
      }
    },
    true,
  );

  // No suppression on move/up: the pointerdown never reached LiteGraph, so it
  // has no transaction in flight and its own move handling is already inert.
  window.addEventListener(
    "pointermove",
    (e) => {
      if (!drag || e.pointerId !== drag.pointerId) return;
      const p = localPoint(e);
      const dx = (p.x - drag.startX) / (drag.scale || 1);
      const dy = (p.y - drag.startY) / (drag.scale || 1);
      const next = resizedGeometry(
        drag.startPos,
        drag.startSize,
        drag.corner,
        dx,
        dy,
        drag.minSize,
      );
      // ASSIGN, never mutate in place. `node.size[0] = w` bypasses LGraphNode's
      // pos/size setters and therefore the Vue layout store they feed
      // (useLayoutMutations.moveNode / .resizeNode), so the canvas and the
      // store silently disagree.
      drag.node.pos = next.pos;
      drag.node.size = next.size;
      drag.node.onResize?.(next.size);
      canvas?.setDirty?.(true, true);
    },
    true,
  );

  const endDrag = (e: PointerEvent): void => {
    if (drag && e.pointerId === drag.pointerId) drag = null;
  };
  window.addEventListener("pointerup", endDrag, true);
  window.addEventListener("pointercancel", endDrag, true);

  console.log(`[${EXT_NAME}] gesture layer installed — drag a selected node's corner to resize`);
}

app.registerExtension({
  name: "comfy.{{ short_name }}",
  async setup() {
    installGestureLayer();
    // TODO: measure this pack's handle placement against the node's real slot
    //   geometry and re-tune CONFIG.handleHitRadius (see the note above it).
    // TODO: groups — extend selectedNodes()/nodeScreenRect() to graph._groups
    //   (group.pos/group.size; no title bar) so a drag resizes groups too.
    // TODO: discoverability — draw the corner handles on selected nodes
    //   (canvas onDrawForeground) so the grab targets are visible, not guessed.
  },
});
