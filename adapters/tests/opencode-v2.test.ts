/**
 * The OpenCode 2 half of the binding (#4173): the default export's shape, and
 * `setup(ctx)` against a stub context that records registrations. Event and
 * message shapes were taken from live OpenCode 2.1.4 and 2.6.7 sessions.
 */

// biome-ignore-all lint/suspicious/noTemplateCurlyInString: the shell fixtures are literal commands containing ${CLAUDE_SKILL_DIR}

import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import {
  cpSync,
  existsSync,
  mkdtempSync,
  readdirSync,
  readFileSync,
  renameSync,
  rmSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { deriveSessionId } from "../core/claude-env.ts";
import { AVAILABLE_SKILLS_CLOSE, AVAILABLE_SKILLS_OPEN } from "../core/index.ts";
import type { NudgeExec } from "../core/session-nudges.ts";
import { DEFAULT_REPO_ROOT } from "../opencode/config.ts";
import plugin, { SkillDiscoveryPlugin } from "../opencode/index.ts";
import { END_NUDGE_TYPE, NUDGE_METADATA_KEY } from "../opencode/session-nudges.ts";
import {
  setup,
  type V2Context,
  type V2ContextEvent,
  type V2Message,
  type V2SessionInfo,
  type V2ToolBefore,
  type V2ToolDefinition,
} from "../opencode/v2.ts";

let fixtureRoot = "";
beforeAll(() => {
  fixtureRoot = mkdtempSync(join(tmpdir(), "oc-v2-"));
  cpSync(join(import.meta.dir, "fixtures", "mini-marketplace-src"), fixtureRoot, {
    recursive: true,
  });
  for (const entry of readdirSync(fixtureRoot, { withFileTypes: true })) {
    const src = join(fixtureRoot, entry.name, "skilldirs");
    if (existsSync(src)) renameSync(src, join(fixtureRoot, entry.name, "skills"));
  }
});
afterAll(() => rmSync(fixtureRoot, { recursive: true, force: true }));

interface StubOptions {
  options?: Record<string, unknown>;
  info?: V2SessionInfo;
  messages?: V2Message[];
  exec?: NudgeExec;
}

const quiet: NudgeExec = async () => ({ stdout: "", code: 0, killed: false });
/** What session-spinup-nudge.sh prints when it has something to say. */
const spinupSays =
  (calls: string[]): NudgeExec =>
  async (_command, args) => {
    calls.push(args[args.length - 1] as string);
    const hookSpecificOutput = { additionalContext: "SPINUP CONTEXT" };
    return { stdout: JSON.stringify({ hookSpecificOutput }), code: 0, killed: false };
  };

async function load(stub: StubOptions = {}) {
  const tools = new Map<string, V2ToolDefinition>();
  const sent: Array<Record<string, unknown>> = [];
  const events: Array<{ type: string; data?: unknown }> = [];
  let before: ((event: V2ToolBefore) => unknown) | undefined;
  let context: ((event: V2ContextEvent) => unknown) | undefined;
  let wake: (() => void) | undefined;
  let signal: AbortSignal | undefined;
  const ctx: V2Context = {
    options: { repoRoot: fixtureRoot, endpoint: "http://127.0.0.1:1", ...stub.options },
    location: { directory: fixtureRoot },
    tool: {
      transform: (edit) => edit({ add: (tool) => tools.set(tool.name, tool) }),
      hook: (_name, run) => {
        before = run;
      },
    },
    session: {
      hook: (_name, run) => {
        context = run;
      },
      get: async ({ sessionID }) => ({
        id: sessionID,
        location: { directory: "/work" },
        ...stub.info,
      }),
      context: async () => stub.messages ?? [],
      synthetic: async (input) => {
        sent.push(input);
      },
    },
    event: {
      async *subscribe(options) {
        signal = options?.signal;
        while (!signal?.aborted) {
          const event = events.shift();
          if (event) yield event;
          else {
            await new Promise<void>((resolve) => {
              wake = resolve;
            });
          }
        }
      },
    },
  };
  const stop = await setup(ctx, stub.exec ?? quiet);
  return {
    tools,
    sent,
    stop: () => {
      stop();
      wake?.();
      return signal?.aborted;
    },
    async emit(type: string, sessionID: string) {
      events.push({ type, data: { sessionID } });
      wake?.();
      await Bun.sleep(20);
    },
    async before(tool: string, input: Record<string, unknown>, sessionID = "ses_a") {
      const event = { tool, input, sessionID };
      await before?.(event);
      return event.input;
    },
    async context(event: Partial<V2ContextEvent>) {
      const full = { sessionID: "ses_a", system: [], messages: [user("hello")], ...event };
      const system = full.system;
      await context?.(full);
      expect(full.system).toBe(system); // mutated in place
      return system.map((part) => part.text ?? "");
    },
  };
}

const user = (text: string) => ({ role: "user", content: [{ type: "text", text }] });
const text = (value: string) => ({ type: "text", text: value });

describe("default export", () => {
  test("carries both majors: server for OpenCode 1, setup for OpenCode 2", () => {
    expect(plugin.server).toBe(SkillDiscoveryPlugin);
    expect(plugin.setup).toBe(setup);
    expect(plugin.id).toMatch(/^[a-z-]+\.[a-z-]+$/);
  });
});

describe("search_skills", () => {
  test("is listed directly and answers with SKILL.md paths", async () => {
    const tool = (await load()).tools.get("search_skills");
    expect(tool?.options).toEqual({ codemode: false });
    expect(tool?.input.required).toEqual(["query"]);
    const { content } =
      (await tool?.execute({ query: "render architecture diagrams", k: 1 })) ?? {};
    expect(content).toContain("1. gamma-plugin:folded-description");
    expect(content).toContain("/skills/folded-description/SKILL.md");
  });
});

describe("execute.before", () => {
  test("rewrites Claude Code variables in a shell call from the last SKILL.md read", async () => {
    const oc = await load();
    const dir = join(fixtureRoot, "alpha-plugin", "skills", "normal-skill");
    await oc.before("read", { path: join(dir, "SKILL.md") });
    const input = await oc.before("shell", { command: "cat ${CLAUDE_SKILL_DIR}/SKILL.md" });
    expect(input.command).toBe(
      `export CLAUDE_SKILL_DIR='${dir}' CLAUDE_SESSION_ID='${deriveSessionId("ses_a")}'\ncat \${CLAUDE_SKILL_DIR}/SKILL.md`,
    );
  });

  test("throws, which blocks the call, when the directory cannot be resolved", async () => {
    const oc = await load();
    const call = oc.before("shell", { command: "cat ${CLAUDE_SKILL_DIR}/nope" });
    await expect(call).rejects.toThrow(/could not be determined/);
  });

  test("leaves other calls alone", async () => {
    const oc = await load();
    expect(await oc.before("shell", { command: "ls" })).toEqual({ command: "ls" });
    expect(await oc.before("grep", { pattern: "x" })).toEqual({ pattern: "x" });
  });
});

describe("context hook", () => {
  test("strips the native listing and appends skills ranked for the latest message", async () => {
    const oc = await load();
    const native = `intro\n${AVAILABLE_SKILLS_OPEN}\n<skill>native</skill>\n${AVAILABLE_SKILLS_CLOSE}`;
    const system = await oc.context({
      system: [text("base"), text(native)],
      messages: [user("commit staged changes"), user("render architecture diagrams")],
    });
    expect(system.slice(0, 2)).toEqual(["base", "intro\n"]);
    expect(system).toHaveLength(3);
    expect(system[2]).toContain("<name>gamma-plugin:folded-description</name>");
  });

  test("accepts string message content and keeps parts that are not text", async () => {
    const oc = await load();
    const system = [{ type: "other" }];
    const out = await oc.context({
      system,
      messages: [{ role: "user", content: "render architecture diagrams" }],
    });
    expect(system[0]).toEqual({ type: "other" });
    expect(out[1]).toContain("gamma-plugin:folded-description");
  });
});

describe("spinup nudge", () => {
  const options = { repoRoot: DEFAULT_REPO_ROOT, plugins: ["session-plugin"] };

  test("runs once per new session and stays until the session settles", async () => {
    const calls: string[] = [];
    const oc = await load({ options, exec: spinupSays(calls) });
    expect(await oc.context({})).toContain("SPINUP CONTEXT");
    expect(await oc.context({})).toContain("SPINUP CONTEXT");
    await oc.emit("session.execution.succeeded", "ses_a");
    expect(await oc.context({})).not.toContain("SPINUP CONTEXT");
    // A background service sees many launches: the next session is one too.
    expect(await oc.context({ sessionID: "ses_b" })).toContain("SPINUP CONTEXT");
    const payloads = calls.map((call) => JSON.parse(call)).filter((p) => p.hook_event_name);
    expect(payloads.map((p) => [p.source, p.cwd])).toEqual([
      ["startup", "/work"],
      ["startup", "/work"],
    ]);
  });

  test("stays silent for a resumed session and for a subagent", async () => {
    const calls: string[] = [];
    const resumed = await load({ options, exec: spinupSays(calls) });
    await resumed.context({
      messages: [user("a"), { role: "assistant", content: [text("b")] }, user("c")],
    });
    const child = await load({
      options,
      exec: spinupSays(calls),
      info: { parentID: "ses_parent" },
    });
    await child.context({});
    expect(calls).toEqual([]);
  });

  test("sessionNudges: false turns it off", async () => {
    const calls: string[] = [];
    const oc = await load({
      options: { ...options, sessionNudges: false },
      exec: spinupSays(calls),
    });
    await oc.context({});
    expect(calls).toEqual([]);
  });
});

describe("end nudge", () => {
  const said = (value: string): V2Message => ({ type: "user", text: value });
  const reply: V2Message = { type: "assistant", content: [text("Done.")] };
  const windingDown = [
    ...["1", "2", "3", "4", "5"].flatMap((turn) => [said(turn), reply]),
    said("ok, wrap up"),
    reply,
    { type: "idle" },
  ];

  for (const outcome of ["succeeded", "failed", "interrupted"]) {
    test(`is sent once when an execution ${outcome}`, async () => {
      const oc = await load({ messages: windingDown });
      await oc.emit(`session.execution.${outcome}`, "ses_a");
      await oc.emit(`session.execution.${outcome}`, "ses_a");
      expect(oc.sent).toHaveLength(1);
      expect(oc.sent[0]).toMatchObject({
        sessionID: "ses_a",
        metadata: { [NUDGE_METADATA_KEY]: END_NUDGE_TYPE },
      });
      expect(oc.sent[0]?.text).toContain("session-plugin:session-end");
    });
  }

  test("is not sent again after a restart, nor once an end skill was read", async () => {
    const offer: V2Message = {
      type: "synthetic",
      text: "offer",
      metadata: { [NUDGE_METADATA_KEY]: END_NUDGE_TYPE },
    };
    const read: V2Message = {
      type: "assistant",
      content: [
        {
          type: "tool",
          name: "read",
          state: { status: "completed", input: { path: "/x/session-end/SKILL.md" } },
        },
      ],
    };
    for (const extra of [offer, read]) {
      const oc = await load({ messages: [extra, ...windingDown] });
      await oc.emit("session.execution.succeeded", "ses_a");
      expect(oc.sent).toEqual([]);
    }
  });

  test("other events are ignored, and the cleanup ends the subscription", async () => {
    const oc = await load({ messages: windingDown });
    await oc.emit("session.execution.started", "ses_a");
    expect(oc.sent).toEqual([]);
    expect(oc.stop()).toBe(true);
  });
});

// Reading the source rather than spawning `node` keeps this independent of the
// installed Node's TypeScript support; bun itself accepts every one of these.
test("the binding uses no Bun-only API, so it also loads on Node", () => {
  const bunOnly = /import\.meta\.(dir|file|path|main)\b|\bBun\.|from "bun(:|")/;
  for (const dir of ["opencode", "core"]) {
    const root = join(import.meta.dir, "..", dir);
    const files = readdirSync(root).filter((name) => name.endsWith(".ts"));
    expect(files.length).toBeGreaterThan(0);
    for (const name of files) {
      const code = readFileSync(join(root, name), "utf8")
        .split("\n")
        .filter((line) => !/^\s*(\/\/|\*|\/\*)/.test(line));
      expect({ name, lines: code.filter((line) => bunOnly.test(line)) }).toEqual({
        name,
        lines: [],
      });
    }
  }
});
