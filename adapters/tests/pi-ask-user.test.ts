/**
 * The pi `AskUserQuestion` tool (#4006). `ctx.ui` is a scripted stub; the
 * checklist renders through the real pi-tui, whose width rules it must obey.
 */

import { describe, expect, test } from "bun:test";
import type { ExtensionAPI, ToolDefinition } from "@earendil-works/pi-coding-agent";
import * as piTui from "@earendil-works/pi-tui";
import { Type } from "typebox";
import {
  ASK_USER_TOOL_NAME,
  type AskContext,
  type AskQuestion,
  askUser,
  createChecklist,
  DONE_LABEL,
  OTHER_LABEL,
  registerAskUser,
} from "../pi/ask-user.ts";

const SCOPE: AskQuestion = {
  question: "Which scope?",
  header: "Scope",
  options: [{ label: "Small", description: "one file" }, { label: "Large" }],
};
const EXTRAS: AskQuestion = {
  question: "Which extras?",
  options: [{ label: "Docs" }, { label: "Tests" }],
  multiSelect: true,
};

const KEYS = { up: "\x1b[A", down: "\x1b[B", enter: "\r", escape: "\x1b", space: " " };
const BINDINGS: Record<string, string> = {
  "tui.select.up": KEYS.up,
  "tui.select.down": KEYS.down,
  "tui.select.confirm": KEYS.enter,
  "tui.select.cancel": KEYS.escape,
};

/** `replies` answers select and input calls in order; `keys` drives a custom component. */
function stubContext(
  opts: {
    replies?: Array<string | undefined>;
    /** One list per time the checklist opens. */
    keySets?: string[][];
    keys?: string[];
    mode?: AskContext["mode"];
    hasUI?: boolean;
  } = {},
) {
  const replies = [...(opts.replies ?? [])];
  const keySets = [...(opts.keySets ?? [opts.keys ?? []])];
  const calls: Array<{ kind: "select" | "input"; title: string; options?: string[] }> = [];
  const next = () => {
    if (replies.length === 0) throw new Error("unexpected dialog");
    return replies.shift();
  };
  const ui = {
    async select(title: string, options: string[]) {
      calls.push({ kind: "select", title, options });
      return next();
    },
    async input(title: string) {
      calls.push({ kind: "input", title });
      return next();
    },
    custom(
      factory: (
        tui: unknown,
        theme: unknown,
        keybindings: unknown,
        done: (value: unknown) => void,
      ) => { handleInput(data: string): void },
    ) {
      return new Promise((resolve) => {
        const component = factory(
          { requestRender() {}, terminal: { rows: 24 } },
          { fg: (_color: string, text: string) => text },
          { matches: (data: string, binding: string) => BINDINGS[binding] === data },
          resolve,
        );
        for (const key of keySets.shift() ?? []) component.handleInput(key);
      });
    },
  };
  const ctx = { hasUI: opts.hasUI ?? true, mode: opts.mode ?? "tui", ui } as unknown as AskContext;
  return { ctx, calls };
}

const textOf = (result: { content: Array<{ text: string }> }) => result.content[0]?.text ?? "";

describe("askUser, single choice", () => {
  test("returns the label, not the shown description", async () => {
    const { ctx, calls } = stubContext({ replies: ["Small: one file"] });
    const result = await askUser([SCOPE], ctx);
    expect(calls).toEqual([
      {
        kind: "select",
        title: "[Scope] Which scope?",
        options: ["Small: one file", "Large", OTHER_LABEL],
      },
    ]);
    expect(result.details.status).toBe("answered");
    expect(result.details.answers).toEqual([{ question: "Which scope?", answers: ["Small"] }]);
    expect(textOf(result)).toContain("- Which scope?: Small");
  });

  test("Other asks for text", async () => {
    const { ctx } = stubContext({ replies: [OTHER_LABEL, "  medium "] });
    const result = await askUser([SCOPE], ctx);
    expect(result.details.answers[0]?.answers).toEqual(["medium"]);
  });

  test("backing out of the text field returns to the options", async () => {
    const { ctx, calls } = stubContext({ replies: [OTHER_LABEL, undefined, "Large"] });
    const result = await askUser([SCOPE], ctx);
    expect(calls.map((call) => call.kind)).toEqual(["select", "input", "select"]);
    expect(result.details.answers[0]?.answers).toEqual(["Large"]);
  });
});

describe("askUser, several questions", () => {
  test("asks in order and numbers them", async () => {
    const { ctx, calls } = stubContext({ replies: ["Large", "Small: one file"] });
    const result = await askUser([SCOPE, { ...SCOPE, question: "Again?" }], ctx);
    expect(calls.map((call) => call.title)).toEqual([
      "(1/2) [Scope] Which scope?",
      "(2/2) [Scope] Again?",
    ]);
    expect(result.details.answers.map((a) => a.answers)).toEqual([["Large"], ["Small"]]);
  });

  test("a dismissal stops the rest and keeps the earlier answers", async () => {
    const { ctx, calls } = stubContext({ replies: ["Large", undefined] });
    const result = await askUser([SCOPE, SCOPE, SCOPE], ctx);
    expect(calls).toHaveLength(2);
    expect(result.details.status).toBe("dismissed");
    expect(textOf(result)).toContain("Do not assume an answer");
    expect(textOf(result)).toContain("- Which scope?: Large");
  });
});

describe("askUser, multiSelect", () => {
  test("TUI: returns every ticked option in option order", async () => {
    const { ctx } = stubContext({
      keys: [KEYS.down, KEYS.space, KEYS.up, KEYS.space, KEYS.enter],
    });
    const result = await askUser([EXTRAS], ctx);
    expect(result.details.answers[0]?.answers).toEqual(["Docs", "Tests"]);
  });

  test("TUI: a second space unticks, and nothing ticked is an answer", async () => {
    const { ctx } = stubContext({ keys: [KEYS.space, KEYS.space, KEYS.enter] });
    const result = await askUser([EXTRAS], ctx);
    expect(result.details.status).toBe("answered");
    expect(textOf(result)).toContain("- Which extras?: (none ticked)");
  });

  test("TUI: escape dismisses even with options ticked", async () => {
    const { ctx } = stubContext({ keys: [KEYS.space, KEYS.escape] });
    expect((await askUser([EXTRAS], ctx)).details.status).toBe("dismissed");
  });

  test("TUI: a ticked Other adds typed text to the ticked options", async () => {
    const { ctx } = stubContext({
      keys: [KEYS.space, KEYS.down, KEYS.down, KEYS.space, KEYS.enter],
      replies: ["changelog"],
    });
    const result = await askUser([EXTRAS], ctx);
    expect(result.details.answers[0]?.answers).toEqual(["Docs", "changelog"]);
  });

  test.each([undefined, "", "  "])(
    "TUI: backing out of Other (%p) reopens the list with its ticks",
    async (reply) => {
      const { ctx } = stubContext({
        keySets: [
          [KEYS.space, KEYS.down, KEYS.down, KEYS.space, KEYS.enter],
          [KEYS.down, KEYS.down, KEYS.space, KEYS.enter],
        ],
        replies: [reply],
      });
      const result = await askUser([EXTRAS], ctx);
      expect(result.details.status).toBe("answered");
      expect(result.details.answers[0]?.answers).toEqual(["Docs"]);
    },
  );

  test("RPC: backing out of Other reopens the list with its ticks", async () => {
    const { ctx, calls } = stubContext({
      mode: "rpc",
      replies: ["[ ] Docs", `[ ] ${OTHER_LABEL}`, DONE_LABEL, undefined, DONE_LABEL, "changelog"],
    });
    const result = await askUser([EXTRAS], ctx);
    expect(calls[4]?.options).toEqual(["[x] Docs", "[ ] Tests", `[x] ${OTHER_LABEL}`, DONE_LABEL]);
    expect(result.details.answers[0]?.answers).toEqual(["Docs", "changelog"]);
  });

  test("TUI: an abort closes the checklist", async () => {
    const { ctx } = stubContext();
    const abort = new AbortController();
    const pending = askUser([EXTRAS], ctx, abort.signal);
    abort.abort();
    expect((await pending).details.status).toBe("dismissed");
  });

  test("RPC: the selector reopens after each toggle until Done", async () => {
    const { ctx, calls } = stubContext({
      mode: "rpc",
      replies: ["[ ] Docs", "[ ] Tests", "[x] Docs", DONE_LABEL],
    });
    const result = await askUser([EXTRAS], ctx);
    expect(calls[3]?.options).toEqual(["[ ] Docs", "[x] Tests", `[ ] ${OTHER_LABEL}`, DONE_LABEL]);
    expect(result.details.answers[0]?.answers).toEqual(["Tests"]);
  });
});

test("without a UI it returns the questions and opens nothing", async () => {
  const { ctx, calls } = stubContext({ hasUI: false, mode: "print" });
  const result = await askUser([SCOPE], ctx);
  expect(calls).toEqual([]);
  expect(result.details.status).toBe("no-ui");
  expect(JSON.parse(textOf(result).split("\n")[0] as string)).toEqual({
    status: "no-ui",
    questions: [SCOPE],
  });
});

test("no checklist line is wider than the terminal", () => {
  const checklist = createChecklist(
    "A question long enough to wrap,\twith a tab in it",
    ["A long option label: and a description that wraps too", "日本語の選択肢はここにあります"],
    {
      tui: piTui,
      accent: (text) => `\x1b[36m${text}\x1b[39m`,
      dim: (text) => `\x1b[2m${text}\x1b[22m`,
      matches: () => false,
      terminalRows: () => 24,
      requestRender() {},
      done() {},
    },
  );
  for (const width of [1, 4, 7, 20, 80]) {
    for (const line of checklist.render(width)) {
      // A wide character cannot fit in one column whatever the component does.
      if (width > 1) expect(piTui.visibleWidth(line)).toBeLessThanOrEqual(width);
    }
  }
});

describe("a checklist taller than the terminal", () => {
  const open = (rows: string[], terminalRows: number) =>
    createChecklist("Pick some", rows, {
      tui: piTui,
      accent: (text) => text,
      dim: (text) => text,
      matches: (data, binding) => BINDINGS[binding] === data,
      terminalRows: () => terminalRows,
      requestRender() {},
      done() {},
    });

  test("keeps the cursor and the key hint on screen at every position", () => {
    const rows = Array.from({ length: 30 }, (_, i) =>
      i % 3 === 0 ? `Option ${i}: ${"a long description ".repeat(8)}` : `Option ${i}`,
    );
    for (const terminalRows of [14, 20, 24]) {
      const checklist = open(rows, terminalRows);
      for (let i = 0; i < rows.length; i += 1) {
        const lines = checklist.render(60);
        expect(lines.length).toBeLessThan(terminalRows);
        expect(lines.join("\n")).toContain("space toggle");
        expect(lines.join("\n")).toContain(`(${i + 1}/30)`);
        expect(lines.filter((line) => line.startsWith("→"))).toHaveLength(1);
        expect(lines.find((line) => line.startsWith("→"))).toContain(`Option ${i}`);
        checklist.handleInput(KEYS.down);
      }
    }
  });

  test("shows every row and no counter when they fit", () => {
    const text = open(["One", "Two", "Three"], 24).render(60).join("\n");
    for (const row of ["One", "Two", "Three"]) expect(text).toContain(row);
    expect(text).not.toContain("/3)");
  });
});

test("the registered tool shows one dialog at a time and survives a failed one", async () => {
  const tools: ToolDefinition[] = [];
  registerAskUser(
    { registerTool: (tool: ToolDefinition) => tools.push(tool) } as unknown as ExtensionAPI,
    Type,
  );
  const tool = tools[0] as ToolDefinition;
  expect(tool.name).toBe(ASK_USER_TOOL_NAME);

  let open = 0;
  let most = 0;
  let calls = 0;
  const ui = {
    async select() {
      open += 1;
      most = Math.max(most, open);
      await Bun.sleep(5);
      open -= 1;
      calls += 1;
      if (calls === 1) throw new Error("dialog failed");
      return "Large";
    },
  };
  const ctx = { hasUI: true, mode: "tui", ui } as never;
  const run = () => tool.execute("id", { questions: [SCOPE] } as never, undefined, undefined, ctx);
  const results = await Promise.allSettled([run(), run(), run()]);
  expect(results.map((r) => r.status)).toEqual(["rejected", "fulfilled", "fulfilled"]);
  expect(most).toBe(1);
});
