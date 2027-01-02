// @vitest-environment jsdom
import { describe, expect, it } from "vitest";
// Vitest transpiles TypeScript, so the test imports the `.ts` source directly
// (no build step). Importing the module also runs the registerExtension wiring
// against tests/js/__mocks__/app.js. The standalone modal is launched from the
// app chrome, so the meaningful smoke test is a jsdom modal-MOUNT check:
// openShell() must populate modal.bodyEl. This is exactly the empty-modal gap
// (openModalShell returns an EMPTY bodyEl you fill after opening) that passes
// pure-helper unit tests but ships a blank dialog — so it is asserted here from
// the first commit. The `@vitest-environment jsdom` docblock above gives this
// one file a DOM; the rest of the suite stays on the node environment. Replace
// with assertions on the real modal body as it lands.
import { openShell } from "../../src/index.ts";

describe("{{ project-name }} standalone modal", () => {
  it("mounts a non-empty body into the modal shell", () => {
    const modal = openShell();
    expect(modal.bodyEl).toBeTruthy();
    expect(modal.bodyEl.querySelector(".{{ short_name }}-body")).not.toBeNull();
    expect(modal.bodyEl.textContent).toContain("{{ display_name }}");
    modal.close();
  });
});
