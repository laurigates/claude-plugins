/**
 * The OpenCode 2 half of the binding (#4173). OpenCode 2 replaced the hook
 * object of version 1 with a `setup(ctx)` that registers hooks on domains.
 * Behaviour matches index.ts; what differs is where each piece attaches:
 *
 * - `ctx.tool.transform` adds search_skills, with plain JSON Schema, so
 *   nothing is imported from OpenCode at run time and `bun install` in
 *   adapters/ is not needed.
 * - `ctx.tool.hook("execute.before")` carries the Claude Code variable
 *   rewrite. The shell tool is `shell` (was `bash`) and `read` takes `path`
 *   (was `filePath`); a throw still blocks the call and gives the model the
 *   message.
 * - `ctx.session.hook("context")` sees the messages and the system prompt of
 *   one request together, so the ranking never lags a turn behind.
 * - OPENCODE_SESSION_ID needs no hook: OpenCode 2 sets it on every shell call.
 * - The session nudges (session-nudges.ts) run on the same gates. A plugin
 *   loads lazily, after the first `session.created` event, so the spinup hook
 *   runs from the first request of a session instead.
 *
 * The types below are the slice of `@opencode/plugin` used here, checked
 * against live OpenCode 2.1.4 and 2.6.7.
 */

import { DEFAULT_K, SEARCH_SKILLS_TOOL_DESCRIPTION } from "../core/index.ts";
import type { NudgeExec } from "../core/session-nudges.ts";
import { resolveOptions } from "./config.ts";
import {
  createSessionNudges,
  type NudgeClient,
  nodeExec,
  type OcMessage,
} from "./session-nudges.ts";
import { createSkillSource, LOG_PREFIX, withoutNativeSkills } from "./shared.ts";

export interface V2ToolBefore {
  tool: string;
  sessionID: string;
  id?: string;
  input: Record<string, unknown>;
}

interface V2TextPart {
  type: string;
  text?: string;
  [key: string]: unknown;
}

export interface V2ContextEvent {
  sessionID: string;
  system: V2TextPart[];
  messages: Array<{ role: string; content: string | V2TextPart[] }>;
}

/** A message as `ctx.session.context` returns it: flat, tagged by `type`. */
export interface V2Message {
  id?: string;
  type: string;
  text?: string;
  metadata?: Record<string, unknown>;
  content?: Array<{
    type: string;
    text?: string;
    name?: string;
    state?: { status?: string; input?: Record<string, unknown> };
  }>;
}

export interface V2SessionInfo {
  id?: string;
  parentID?: string;
  location?: { directory?: string };
}

export interface V2ToolDefinition {
  name: string;
  description: string;
  input: Record<string, unknown>;
  /** `codemode: false` lists the tool directly, not only inside `execute`. */
  options?: { codemode?: boolean };
  execute(input: Record<string, unknown>): Promise<{ content: string }>;
}

type Registration = Promise<unknown> | unknown;

export interface V2Context {
  options?: Record<string, unknown>;
  location: { directory: string };
  tool: {
    transform(edit: (editor: { add(tool: V2ToolDefinition): void }) => void): Registration;
    hook(name: "execute.before", run: (event: V2ToolBefore) => Promise<void> | void): Registration;
  };
  session: {
    hook(name: "context", run: (event: V2ContextEvent) => Promise<void> | void): Registration;
    get(input: { sessionID: string }): Promise<V2SessionInfo | undefined>;
    context(input: { sessionID: string }): Promise<V2Message[] | undefined>;
    synthetic(input: {
      sessionID: string;
      text: string;
      description?: string;
      metadata?: Record<string, unknown>;
    }): Promise<unknown>;
  };
  event: {
    subscribe(options?: { signal?: AbortSignal }): AsyncIterable<{ type: string; data?: unknown }>;
  };
}

/** Every way an execution ends; OpenCode 1's `session.idle` covered them all. */
const SETTLED = /^session\.execution\.(succeeded|failed|interrupted)$/;

/** An OpenCode 2 message in the shape the nudge gates read. */
export function toOcMessage(message: V2Message): OcMessage {
  const text = { type: "text", text: message.text ?? "" };
  if (message.type === "user") return { info: { role: "user" }, parts: [text] };
  if (message.type === "synthetic") {
    const part = { ...text, synthetic: true, metadata: message.metadata };
    return { info: { role: "user" }, parts: [part] };
  }
  const parts = (message.content ?? []).map((part) => ({ ...part, tool: part.name }));
  return { info: { role: message.type }, parts };
}

/** The three client calls of session-nudges.ts, on OpenCode 2's session domain. */
export function nudgeClient(session: V2Context["session"]): NudgeClient {
  return {
    session: {
      async messages({ path }) {
        return { data: ((await session.context({ sessionID: path.id })) ?? []).map(toOcMessage) };
      },
      async get({ path }) {
        const info = await session.get({ sessionID: path.id });
        return {
          data: { id: info?.id, parentID: info?.parentID, directory: info?.location?.directory },
        };
      },
      // A synthetic message wakes the session with the agent and model it
      // already has, so the ones in `body` are not needed.
      async promptAsync({ path, body }) {
        const [part] = body.parts as OcMessage["parts"];
        return session.synthetic({
          sessionID: path.id,
          text: part?.text ?? "",
          description: "session-plugin end-of-session offer",
          metadata: part?.metadata,
        });
      },
    },
  };
}

function messageText(message: V2ContextEvent["messages"][number]): string {
  if (typeof message.content === "string") return message.content.trim();
  return message.content
    .flatMap((part) => (part.type === "text" && typeof part.text === "string" ? [part.text] : []))
    .join("\n")
    .trim();
}

export async function setup(ctx: V2Context, exec: NudgeExec = nodeExec): Promise<() => void> {
  const { config, warnings } = resolveOptions(ctx.options);
  for (const warning of warnings) console.warn(`${LOG_PREFIX} ${warning}`);

  const directory = ctx.location.directory;
  const skills = createSkillSource(config, directory);
  const nudges = createSessionNudges({
    client: nudgeClient(ctx.session),
    exec,
    repoRoot: () => config.repoRoot,
    enabled: () => config.sessionNudges,
    directory,
    // One background service outlives many launches, so a new session is the
    // closest thing to a launch that a plugin can see.
    everySessionStarts: true,
    warn: (message) => console.warn(`${LOG_PREFIX} ${message}`),
  });

  await ctx.tool.transform((editor) =>
    editor.add({
      name: "search_skills",
      description: SEARCH_SKILLS_TOOL_DESCRIPTION,
      input: {
        type: "object",
        properties: {
          query: { type: "string", description: "What you are trying to do, in plain words" },
          k: { type: "integer", minimum: 1, maximum: 20, description: `Default ${DEFAULT_K}` },
        },
        required: ["query"],
        additionalProperties: false,
      },
      options: { codemode: false },
      async execute(input) {
        const k = typeof input.k === "number" ? input.k : undefined;
        return { content: await skills.search(String(input.query), k) };
      },
    }),
  );

  await ctx.tool.hook("execute.before", (event) => {
    skills.rewriteToolCall(event, { args: event.input });
  });

  const seen = new Set<string>();
  /** Runs the spinup hook on a new root session's first request. */
  async function spinup(event: V2ContextEvent): Promise<void> {
    if (seen.has(event.sessionID)) return;
    seen.add(event.sessionID);
    // A resumed session has a history; Claude Code's hook is silent there too.
    if (event.messages.some((message) => message.role === "assistant")) return;
    const info = await ctx.session.get({ sessionID: event.sessionID });
    await nudges.event({
      event: {
        type: "session.created",
        properties: {
          info: {
            id: event.sessionID,
            parentID: info?.parentID,
            directory: info?.location?.directory,
          },
        },
      },
    });
  }

  await ctx.session.hook("context", async (event) => {
    // Defensive strip of the native listing, as in index.ts.
    const kept = event.system.flatMap((part) => {
      if (typeof part.text !== "string") return [part];
      const text = withoutNativeSkills(part.text);
      if (text === undefined) return [];
      return [text === part.text ? part : { ...part, text }];
    });
    try {
      await spinup(event);
    } catch (error) {
      console.warn(`${LOG_PREFIX} session-nudges: ${String(error)}`);
    }
    const added: string[] = [];
    nudges.injectSpinup(event.sessionID, added);

    const latest = event.messages.findLast(
      (message) => message.role === "user" && messageText(message).length > 0,
    );
    const block = await skills.injectedBlock(latest ? messageText(latest) : null);
    if (block !== undefined) added.push(block);
    event.system.splice(
      0,
      event.system.length,
      ...kept,
      ...added.map((text) => ({ type: "text", text })),
    );
  });

  const stop = new AbortController();
  void (async () => {
    for await (const event of ctx.event.subscribe({ signal: stop.signal })) {
      if (!SETTLED.test(event.type)) continue;
      const { sessionID } = (event.data ?? {}) as { sessionID?: string };
      // Not awaited: the gates read the session back, and the next event
      // must not wait for that.
      void nudges.event({ event: { type: "session.idle", properties: { sessionID } } });
    }
  })().catch((error) => {
    if (!stop.signal.aborted) console.warn(`${LOG_PREFIX} event stream ended: ${String(error)}`);
  });

  return () => stop.abort();
}
