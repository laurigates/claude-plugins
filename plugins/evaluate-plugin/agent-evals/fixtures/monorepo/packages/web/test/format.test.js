import assert from "node:assert/strict";
import { test } from "node:test";
import { euros, plural } from "../src/format.js";

test("formats euros", () => assert.equal(euros(1250), "12.50 €"));
test("keeps the singular", () => assert.equal(plural(1, "order"), "1 order"));
test("adds a plural s", () => assert.equal(plural(3, "order"), "3 orders"));
