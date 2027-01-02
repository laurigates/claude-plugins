import { describe, expect, it } from "vitest";
// Vitest transpiles TypeScript, so the test imports the `.ts` source directly
// (no build step). Importing the module also confirms the registerExtension
// wiring loads cleanly against tests/js/__mocks__/app.js.
import { hitHandle, pointInRect, resizedGeometry } from "../../src/index.ts";

// Smoke tests so `bun run test` is green from the first commit. Exercise the
// pure gesture helpers — the recognizer (hitHandle) and the geometry it feeds.
// Add a jsdom test for installGestureLayer's pointerdown handling as the real
// gesture lands; the invariant worth asserting there is that a pointerdown
// which grabs a handle is suppressed before it can reach the canvas.
describe("{{ project-name }} gesture helpers", () => {
  const rect = { x: 10, y: 10, w: 100, h: 50 };

  it("hit-tests a screen point against a rect", () => {
    expect(pointInRect(50, 30, rect)).toBe(true);
    expect(pointInRect(5, 30, rect)).toBe(false);
  });

  it("recognises a corner grab on the first pointerdown", () => {
    expect(hitHandle(12, 12, rect, 18)).toBe("nw");
    expect(hitHandle(108, 58, rect, 18)).toBe("se");
    // A press in the node body is NOT a handle grab — it must fall through to
    // LiteGraph so tapping/dragging a selected node still works.
    expect(hitHandle(60, 35, rect, 18)).toBeNull();
  });

  it("resizes from a south-east drag without moving the anchor", () => {
    const { pos, size } = resizedGeometry([0, 0], [200, 100], "se", 40, 20);
    expect(pos).toEqual([0, 0]);
    expect(size).toEqual([240, 120]);
  });

  it("moves pos when a north-west corner is dragged, and clamps together", () => {
    expect(resizedGeometry([100, 100], [200, 100], "nw", 50, 25)).toEqual({
      pos: [150, 125],
      size: [150, 75],
    });
    // Past the minimum both stop: size clamps and pos stops following.
    expect(resizedGeometry([100, 100], [200, 100], "nw", 500, 500, [120, 60])).toEqual({
      pos: [180, 140],
      size: [120, 60],
    });
  });
});
