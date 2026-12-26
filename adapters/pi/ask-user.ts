/**
 * `AskUserQuestion` under pi (#4006). pi has no question tool, so a skill that
 * gates on Claude Code's falls back to plain text, which ends the turn. This
 * registers a tool under the same name and input shape, so skills need no
 * rewording and the turn stays open while the user decides.
 *
 * Questions are asked one after another. A single-choice question uses pi's
 * own selector. A multi-select question uses the checklist below in the TUI,
 * and in RPC mode, which cannot show a custom component, a selector that
 * reopens after each toggle. Every question also takes a typed answer, as
 * Claude Code's "Other" does.
 *
 * Without a UI (`-p`, json) nothing can be asked: the result says so and
 * carries the questions, so the model can put them in its reply.
 *
 * `@earendil-works/pi-tui` is loaded with a dynamic import, like `typebox` in
 * index.ts: pi's extension loader aliases it to the bundled copy, and only the
 * checklist needs it.
 */

import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";

export const ASK_USER_TOOL_NAME = "AskUserQuestion";
export const OTHER_LABEL = "Other (type an answer)";
export const DONE_LABEL = "Done";

export interface AskOption {
  label: string;
  description?: string;
}

export interface AskQuestion {
  question: string;
  header?: string;
  options: AskOption[];
  multiSelect?: boolean;
}

export interface AskAnswer {
  question: string;
  /** Chosen labels and typed text, in option order; empty when nothing was ticked. */
  answers: string[];
}

export interface AskDetails {
  status: "answered" | "dismissed" | "no-ui";
  questions: AskQuestion[];
  answers: AskAnswer[];
}

export interface AskResult {
  content: Array<{ type: "text"; text: string }>;
  details: AskDetails;
}

/** The slice of pi's extension context the tool uses. */
export type AskContext = Pick<ExtensionContext, "hasUI" | "mode"> & {
  ui: Pick<ExtensionContext["ui"], "select" | "input" | "custom">;
};

type PiTui = Pick<
  typeof import("@earendil-works/pi-tui"),
  "matchesKey" | "visibleWidth" | "wrapTextWithAnsi"
>;

function optionText(option: AskOption): string {
  return option.description ? `${option.label}: ${option.description}` : option.label;
}

function titleOf(question: AskQuestion, index: number, total: number): string {
  const position = total > 1 ? `(${index + 1}/${total}) ` : "";
  const header = question.header ? `[${question.header}] ` : "";
  return `${position}${header}${question.question}`;
}

/** What the checklist needs from pi's theme and keybindings. */
export interface ChecklistDeps {
  tui: PiTui;
  accent: (text: string) => string;
  dim: (text: string) => string;
  /** pi's KeybindingsManager.matches, so remapped keys keep working. */
  matches: (
    data: string,
    binding: "tui.select.up" | "tui.select.down" | "tui.select.confirm" | "tui.select.cancel",
  ) => boolean;
  /** Terminal height; the list scrolls to fit it. */
  terminalRows: () => number;
  requestRender: () => void;
  /** Ticked row indexes in row order, or undefined when dismissed. */
  done: (picked: number[] | undefined) => void;
}

/** Screen lines left to pi's own footer and to the end of the conversation. */
const RESERVED_ROWS = 6;

/**
 * A multi-select list as a pi-tui component. pi cuts off what does not fit
 * below the screen, so the key hint stands above the list and the list shows a
 * window around the cursor.
 */
export function createChecklist(
  title: string,
  rows: readonly string[],
  deps: ChecklistDeps,
  initial: readonly number[] = [],
) {
  const { matchesKey, visibleWidth, wrapTextWithAnsi } = deps.tui;
  const ticked = new Set<number>(initial);
  let cursor = 0;

  // pi-tui rejects a line wider than the terminal, so everything is wrapped.
  const wrap = (prefix: string, text: string, width: number): string[] => {
    const plain = text.replaceAll("\t", "  ");
    const indent = visibleWidth(prefix);
    // Two columns is the widest character; with less room, drop the indent.
    if (width - indent < 2) return wrapTextWithAnsi(prefix + plain, width);
    return wrapTextWithAnsi(plain, width - indent).map((line, i) =>
      i === 0 ? prefix + line : " ".repeat(indent) + line,
    );
  };

  return {
    render(width: number): string[] {
      const columns = Math.max(1, width);
      const rule = deps.accent("─".repeat(columns));
      const top = [
        rule,
        ...wrap(" ", deps.accent(title), columns),
        ...wrap(
          " ",
          deps.dim(`↑↓ navigate  space toggle  enter submit (${ticked.size} ticked)  esc dismiss`),
          columns,
        ),
        "",
      ];
      const items = rows.map((row, i) => {
        const active = i === cursor;
        const prefix = `${active ? "→" : " "} [${ticked.has(i) ? "x" : " "}] `;
        return wrap(
          active ? deps.accent(prefix) : prefix,
          active ? deps.accent(row) : row,
          columns,
        );
      });
      const height = (i: number) => items[i]?.length ?? Number.POSITIVE_INFINITY;

      // Two more lines: the position counter and the closing rule.
      const budget = Math.max(1, deps.terminalRows() - RESERVED_ROWS - top.length - 2);
      let first = cursor;
      let last = cursor;
      let used = height(cursor);
      for (;;) {
        if (used + height(last + 1) <= budget) used += height(++last);
        else if (used + height(first - 1) <= budget) used += height(--first);
        else break;
      }
      const shown = items
        .slice(first, last + 1)
        .flat()
        .slice(0, budget);
      const partial = first > 0 || last < rows.length - 1;
      const counter = partial ? wrap(" ", deps.dim(`(${cursor + 1}/${rows.length})`), columns) : [];
      return [...top, ...shown, ...counter, rule];
    },
    invalidate(): void {},
    handleInput(data: string): void {
      if (deps.matches(data, "tui.select.cancel")) {
        deps.done(undefined);
        return;
      }
      if (deps.matches(data, "tui.select.confirm")) {
        deps.done([...ticked].sort((a, b) => a - b));
        return;
      }
      if (deps.matches(data, "tui.select.up")) cursor = Math.max(0, cursor - 1);
      else if (deps.matches(data, "tui.select.down"))
        cursor = Math.min(rows.length - 1, cursor + 1);
      else if (matchesKey(data, "space")) {
        if (!ticked.delete(cursor)) ticked.add(cursor);
      } else return;
      deps.requestRender();
    },
  };
}

async function pickManyInTui(
  title: string,
  rows: string[],
  ctx: AskContext,
  signal: AbortSignal | undefined,
  initial: readonly number[],
): Promise<number[] | undefined> {
  const tui = await import("@earendil-works/pi-tui");
  let onAbort: (() => void) | undefined;
  try {
    return await ctx.ui.custom<number[] | undefined>((host, theme, keybindings, done) => {
      onAbort = () => done(undefined);
      signal?.addEventListener("abort", onAbort, { once: true });
      if (signal?.aborted) queueMicrotask(onAbort);
      const deps: ChecklistDeps = {
        tui,
        accent: (text) => theme.fg("accent", text),
        dim: (text) => theme.fg("dim", text),
        matches: (data, binding) => keybindings.matches(data, binding),
        terminalRows: () => host.terminal.rows,
        requestRender: () => host.requestRender(),
        done,
      };
      return createChecklist(title, rows, deps, initial);
    });
  } finally {
    if (onAbort) signal?.removeEventListener("abort", onAbort);
  }
}

async function pickManyBySelector(
  title: string,
  rows: string[],
  ctx: AskContext,
  signal: AbortSignal | undefined,
  initial: readonly number[],
): Promise<number[] | undefined> {
  const ticked = new Set<number>(initial);
  for (;;) {
    const shown = rows.map((row, i) => `[${ticked.has(i) ? "x" : " "}] ${row}`);
    const choice = await ctx.ui.select(title, [...shown, DONE_LABEL], { signal });
    if (choice === undefined) return undefined;
    if (choice === DONE_LABEL) return [...ticked].sort((a, b) => a - b);
    const index = shown.indexOf(choice);
    if (index !== -1 && !ticked.delete(index)) ticked.add(index);
  }
}

/** One question's answers, or undefined when the user dismissed it. */
async function askOne(
  question: AskQuestion,
  title: string,
  ctx: AskContext,
  signal: AbortSignal | undefined,
): Promise<string[] | undefined> {
  const labels = question.options.map((option) => option.label);
  const rows = [...question.options.map(optionText), OTHER_LABEL];
  const typeAnswer = async () => (await ctx.ui.input(title, undefined, { signal }))?.trim();

  if (question.multiSelect) {
    const pickMany = ctx.mode === "tui" ? pickManyInTui : pickManyBySelector;
    let picked: number[] | undefined = [];
    for (;;) {
      picked = await pickMany(title, rows, ctx, signal, picked);
      if (picked === undefined) return undefined;
      const answers = picked.filter((i) => i < labels.length).map((i) => labels[i] as string);
      if (!picked.includes(labels.length)) return answers;
      const typed = await typeAnswer();
      if (typed) return [...answers, typed];
      // Backing out of the text field returns to the list with its ticks.
      if (signal?.aborted) return undefined;
    }
  }

  for (;;) {
    const choice = await ctx.ui.select(title, rows, { signal });
    if (choice === undefined) return undefined;
    const label = labels[rows.indexOf(choice)];
    if (label !== undefined) return [label];
    const typed = await typeAnswer();
    if (typed) return [typed];
    // Backing out of the text field returns to the options.
    if (signal?.aborted) return undefined;
  }
}

function renderAnswers(answers: readonly AskAnswer[]): string {
  return answers
    .map(({ question, answers: given }) => `- ${question}: ${given.join(", ") || "(none ticked)"}`)
    .join("\n");
}

/** The tool's execute body. */
export async function askUser(
  questions: AskQuestion[],
  ctx: AskContext,
  signal?: AbortSignal,
): Promise<AskResult> {
  const result = (status: AskDetails["status"], text: string, answers: AskAnswer[] = []) => ({
    content: [{ type: "text" as const, text }],
    details: { status, questions, answers },
  });

  if (!ctx.hasUI) {
    return result(
      "no-ui",
      `${JSON.stringify({ status: "no-ui", questions })}\nNobody can answer in this mode. Put the questions in your reply as plain text, change nothing that depends on the answers, and end the turn.`,
    );
  }

  const answers: AskAnswer[] = [];
  for (const [index, question] of questions.entries()) {
    const given = await askOne(question, titleOf(question, index, questions.length), ctx, signal);
    if (given === undefined) {
      const earlier =
        answers.length > 0 ? `\nAnswered before that:\n${renderAnswers(answers)}` : "";
      return result(
        "dismissed",
        `The user dismissed the question "${question.question}" without answering. Do not assume an answer: change nothing that depends on it.${earlier}`,
        answers,
      );
    }
    answers.push({ question: question.question, answers: given });
  }
  return result("answered", `The user answered:\n${renderAnswers(answers)}`, answers);
}

/** Register the tool. `Type` is pi's bundled typebox, resolved by the caller. */
export function registerAskUser(
  pi: Pick<ExtensionAPI, "registerTool">,
  Type: typeof import("typebox")["Type"],
): void {
  // pi runs one message's tool calls in parallel, and it can show one dialog at
  // a time. Queue here instead of marking the tool sequential, which would hold
  // up unrelated calls behind an open question.
  let previous: Promise<unknown> = Promise.resolve();

  pi.registerTool({
    name: ASK_USER_TOOL_NAME,
    label: "Ask user",
    description:
      "Ask the user one or more multiple-choice questions and wait for the answers. Use it when a skill says AskUserQuestion, or when you cannot go on without a decision. Put the recommended option first. The user can always type another answer, so do not add an Other option.",
    parameters: Type.Object({
      questions: Type.Array(
        Type.Object({
          question: Type.String({ description: "The full question" }),
          header: Type.Optional(Type.String({ description: "A label of one or two words" })),
          options: Type.Array(
            Type.Object({
              label: Type.String({ description: "The choice, in a few words" }),
              description: Type.Optional(Type.String({ description: "What choosing it does" })),
            }),
            { minItems: 1 },
          ),
          multiSelect: Type.Optional(
            Type.Boolean({ description: "true lets the user pick several options" }),
          ),
        }),
        { minItems: 1 },
      ),
    }),
    promptSnippet:
      "AskUserQuestion: ask the user to choose between options and wait for the answer",
    async execute(_toolCallId, params, signal, _onUpdate, ctx) {
      const turn = previous.then(() => askUser(params.questions, ctx, signal));
      previous = turn.catch(() => undefined);
      return turn;
    },
  });
}
