// @vitest-environment jsdom
import { describe, expect, it } from "vitest";
// Vitest transpiles TypeScript, so the test imports the `.ts` source directly
// (no build step). Importing the module also runs the registerExtension wiring
// against tests/js/__mocks__/app.js. There is no modal in this pack — the
// meaningful smoke is the CSS-shim lifecycle (inject / idempotent / remove),
// which is jsdom-checkable. The `@vitest-environment jsdom` docblock above
// gives this one file a DOM; the rest of the suite stays on the node
// environment.
import { applyCssShim, removeCssShim, SHIMS, styleElementId } from "../../src/index.ts";

describe("{{ project-name }} shim registry", () => {
  it("every shim links its upstream issue and carries non-empty CSS + tooltip", () => {
    for (const shim of SHIMS) {
      expect(shim.upstream).toMatch(/^https:\/\//);
      expect(shim.css.trim()).not.toBe("");
      expect(shim.tooltip.trim()).not.toBe("");
    }
  });

  it("shim ids are unique", () => {
    const ids = SHIMS.map((s) => s.id);
    expect(new Set(ids).size).toBe(ids.length);
  });
});

describe("{{ project-name }} CSS shim lifecycle", () => {
  const shim = SHIMS[0];

  it("apply injects one managed <style>, idempotently", () => {
    applyCssShim(shim);
    applyCssShim(shim);
    const styles = document.querySelectorAll(`#${styleElementId(shim)}`);
    expect(styles.length).toBe(1);
    expect(styles[0].textContent).toContain(shim.upstream);
  });

  it("remove deletes the managed <style> and tolerates absence", () => {
    removeCssShim(shim);
    expect(document.getElementById(styleElementId(shim))).toBeNull();
    removeCssShim(shim); // second remove is a no-op, not a throw
  });
});
