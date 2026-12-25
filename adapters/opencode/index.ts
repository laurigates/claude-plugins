/**
 * OpenCode binding for the skill-discovery core (ADR-0022, DESIGN §4, #2091).
 * The default export serves both majors: this file is the OpenCode 1 half,
 * v2.ts the OpenCode 2 half (#4173), shared.ts what they have in common.
 *
 * Consumer wiring (adapters/README.md): under OpenCode 1, step 1 is always
 * `cd <checkout>/adapters && bun install` — this file resolves
 * @opencode-ai/plugin from adapters/node_modules (OpenCode's
 * background-install into config dirs does not cover a checkout-resident
 * plugin). Then, in opencode.json:
 *
 *   {
 *     "plugin": [["<path-to>/adapters/opencode", { "k": 5, "pins": [] }]],
 *     "permission": { "skill": "deny" }
 *   }
 *
 * OpenCode 2 accepts only a directory there, and still reads this OpenCode 1
 * shape of `plugin` and `permission`.
 *
 * Native-listing suppression (§4.3): the PRIMARY mechanism is the
 * consumer-side `"permission": { "skill": "deny" }` line above — a
 * "*"-pattern deny makes SystemPrompt.skills() omit the whole
 * <available_skills> block and hides the native `skill` tool, on a stable
 * (non-experimental) config surface. (`"tools": { "skill": false }` is the
 * deprecated-surface alias, normalized into permission upstream.) The
 * system.transform filter below is only the DEFENSIVE secondary for
 * consumers who forgot the config line.
 *
 * Claude Code variables (#2662): a `tool.execute.before` hook rewrites `bash`
 * calls that reference `${CLAUDE_SKILL_DIR}`, `${CLAUDE_PLUGIN_ROOT}` or
 * `${CLAUDE_SESSION_ID}`, using the resolver pi's binding shares
 * (core/claude-env.ts). A `shell.env` hook sets OPENCODE_SESSION_ID (the raw
 * `ses_…` id) on every bash call, the transcript hint session-distill's
 * collector reads through `opencode export` (#2725). The `event` hook and a
 * system.transform step run session-plugin's spinup and end nudges
 * (session-nudges.ts, #2802).
 */

import type { Hooks, Plugin, ToolDefinition } from "@opencode-ai/plugin";
import { SEARCH_SKILLS_TOOL_DESCRIPTION } from "../core/index.ts";
import { DEFAULT_REPO_ROOT, type OpencodeBindingConfig, resolveOptions } from "./config.ts";
import { createSessionNudges, type NudgeClient, nodeExec } from "./session-nudges.ts";
import {
  createSkillSource,
  handleClaudeEnvToolExecute,
  LOG_PREFIX,
  resolvePins,
  withoutNativeSkills,
} from "./shared.ts";
import { setup } from "./v2.ts";

/** OpenCode 2 lists and logs the plugin under this id. */
const PLUGIN_ID = "claude-plugins.skill-discovery";

/**
 * The one runtime dependency, needed under OpenCode 1 only. Type-only imports above are erased at
 * transpile time, so a missing adapters/node_modules surfaces exactly here —
 * rethrown with an explicit remedy instead of a bare resolution stack
 * (DESIGN §4.1).
 */
export async function loadToolApi(
  importer: () => Promise<typeof import("@opencode-ai/plugin")> = () =>
    import("@opencode-ai/plugin"),
): Promise<typeof import("@opencode-ai/plugin").tool> {
  try {
    return (await importer()).tool;
  } catch (cause) {
    throw new Error(
      `${LOG_PREFIX} could not resolve @opencode-ai/plugin — run \`bun install\` in ${DEFAULT_REPO_ROOT}/adapters (populates adapters/node_modules; see adapters/README.md)`,
      { cause },
    );
  }
}

/** The OpenCode 1 plugin (§4.1), the `server` half of the default export. */
export const SkillDiscoveryPlugin: Plugin = async (input, options) => {
  const { config, warnings } = resolveOptions(options);
  for (const warning of warnings) console.warn(`${LOG_PREFIX} ${warning}`);

  const tool = await loadToolApi();

  const skills = createSkillSource(config, input.directory);

  // §4.4 informational (non-gating) version probe: a user debugging
  // "why no injected block" gets an answer without us gating behavior on
  // semver — unknown hook keys are silently never called on older
  // OpenCode versions, so declaring them below is a harmless no-op there.
  void fetch(new URL("/global/health", input.serverUrl))
    .then(async (res) => {
      const body = (await res.json()) as { healthy?: boolean; version?: string };
      console.log(
        `${LOG_PREFIX} opencode ${body.version ?? "unknown version"} at ${input.serverUrl}; ` +
          "push injection rides experimental.chat.system.transform (a silent no-op on versions without the hook — the binding is pull-first)",
      );
    })
    .catch(() => {
      // Health endpoint unreachable: purely informational, never gate.
    });

  // Ranking input for the push channel (§4.4 recorded defensive choice):
  // system.transform receives only {sessionID?, model} — no user prompt —
  // so the latest user-message text is captured in messages.transform
  // (which sees the full message array) into this closure slot.
  let latestUserMessage: string | null = null;

  const sessionNudges = createSessionNudges({
    // The SDK client's methods are generic over request options; the nudges
    // call three of them with plain path/body objects.
    client: input.client as unknown as NudgeClient,
    exec: nodeExec,
    repoRoot: () => config.repoRoot,
    enabled: () => config.sessionNudges,
    directory: input.directory,
    warn: (message) => console.warn(`${LOG_PREFIX} ${message}`),
  });

  const hooks: Hooks = {
    // OpenCode does not await this hook (plugin/index.ts fires it with `void`).
    event: (eventInput) => sessionNudges.event(eventInput),

    tool: {
      search_skills: tool({
        description: SEARCH_SKILLS_TOOL_DESCRIPTION,
        args: {
          query: tool.schema.string().describe("What you are trying to do, in plain words"),
          k: tool.schema.number().int().min(1).max(20).optional(),
        },
        async execute(args, _ctx) {
          return skills.search(args.query, args.k);
        },
      }) satisfies ToolDefinition,
    },

    "tool.execute.before": async (toolInput, output) => {
      skills.rewriteToolCall(toolInput, output);
    },

    // Transcript hint for session-distill (#2725): distill-survey.sh reads the
    // session through `opencode export "$OPENCODE_SESSION_ID"`, so the RAW
    // `ses_…` id goes in, unlike the derived CLAUDE_SESSION_ID. The bash tool
    // (tool/shell.ts, verified at v1.18.3 and v1.19.5) merges output.env over
    // process.env for every call, so no command rewrite is needed. Mutated in
    // place: Plugin.trigger hands every plugin the same output object.
    "shell.env": async (shellInput, output) => {
      if (shellInput.sessionID) output.env.OPENCODE_SESSION_ID = shellInput.sessionID;
    },

    "experimental.chat.messages.transform": async (_input, output) => {
      // One-turn-stale caveat (§4.4): if, on some version, system.transform
      // for a request fires before this hook has seen that request's
      // message, the injection ranks against the PREVIOUS turn's message —
      // pins are unaffected and search_skills is the recourse. Accepted
      // over message-array injection, which would mutate persisted
      // conversation shape with an input that carries no sessionID.
      for (let i = output.messages.length - 1; i >= 0; i--) {
        const message = output.messages[i];
        if (message?.info.role !== "user") continue;
        // Skip both upstream part flags: `synthetic` (OpenCode-generated
        // text) and `ignored` (text OpenCode excludes from the request) —
        // neither should drive the push ranking.
        const text = message.parts
          .flatMap((part) =>
            part.type === "text" && !part.synthetic && !part.ignored ? [part.text] : [],
          )
          .join("\n")
          .trim();
        if (text.length > 0) latestUserMessage = text;
        break;
      }
    },

    // Declared unconditionally (§4.4): Plugin.trigger only calls hook names
    // it knows, so on older OpenCode versions this is silently never
    // invoked and the binding degrades to pull-only.
    "experimental.chat.system.transform": async (transformInput, output) => {
      // In-place mutation is the upstream contract: request.ts (verified at
      // v1.18.3 and dev) reads the SAME local `system` array after the
      // trigger — Plugin.trigger does no copy-back, so reassigning
      // `output.system` is silently discarded. Every change below mutates
      // the original array object (index writes / length=0 + push).
      //
      // Defensive strip (§4.3 secondary) of the native skill listing.
      const kept = output.system.flatMap((element) => withoutNativeSkills(element) ?? []);
      output.system.length = 0;
      output.system.push(...kept);

      // session-plugin's spinup context, until the session settles (#2802).
      sessionNudges.injectSpinup(transformInput.sessionID, output.system);

      const block = await skills.injectedBlock(latestUserMessage);
      if (block !== undefined) output.system.push(block);
    },
  };
  return hooks;
};

/**
 * One entry for both majors: OpenCode 1 (1.18.29 and later) calls
 * `server(input, options)`, OpenCode 2 calls `setup(ctx)`.
 */
export default { id: PLUGIN_ID, server: SkillDiscoveryPlugin, setup };

export { handleClaudeEnvToolExecute, type OpencodeBindingConfig, resolvePins };
