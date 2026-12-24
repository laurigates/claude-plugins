/**
 * pi extension binding (#2090, DESIGN §3) over the shared discovery core.
 *
 * Default-exports the pi extension factory. Registers the `search_skills`
 * pull tool and a `before_agent_start` push handler that replaces pi's
 * native uncapped `<available_skills>` listing with pins + ranked top-k,
 * rendered by the same core/render.ts template the eval token accounting
 * uses.
 *
 * Runtime import surface is deliberately restricted (DESIGN §1.2, enforced
 * by the static import check in tests/indexer.test.ts): `typebox` (pi's
 * extension loader aliases it to its bundled 1.1.x copy — the local install
 * serves only tsc/bun test), a dynamic `@earendil-works/pi-tui` (aliased the
 * same way, used by ask-user.ts), TYPE-ONLY imports from
 * `@earendil-works/pi-coding-agent` (erased at transpile time; the live API
 * object is the factory parameter), `node:*`, and relative paths into
 * ../core/. The binding never uses `resources_discover` — contributed paths
 * would feed the uncapped native listing this binding exists to replace.
 */

import { existsSync } from "node:fs";
import { homedir } from "node:os";
import { basename, dirname, isAbsolute, resolve } from "node:path";
import { fileURLToPath } from "node:url";
import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";
import {
  type ClaudeEnvState,
  createClaudeEnvState,
  deriveSessionId,
  extractSkillLocations,
  realpathOrResolve,
  recordSkillDir,
  rewriteClaudeEnvCommand,
} from "../core/claude-env.ts";
import {
  AVAILABLE_SKILLS_CLOSE,
  AVAILABLE_SKILLS_OPEN,
  buildIndex,
  DEFAULT_K,
  INJECTED_BLOCK_TRAILER,
  isUnknownPluginWarning,
  renderInjectedBlock,
  renderToolResult,
  SEARCH_SKILLS_TOOL_DESCRIPTION,
  type SearchFilters,
  type SearchResult,
  type SkillIndex,
  scanLocalSkills,
  scanSkills,
} from "../core/index.ts";
import { registerAskUser } from "./ask-user.ts";
import { loadConfig, resolvePins, type SkillDiscoveryConfig } from "./config.ts";
import { registerSessionNudges } from "./session-nudges.ts";

const PI_DIR = dirname(fileURLToPath(import.meta.url));
/** The bun package root — where `bun install` must have been run. */
export const ADAPTERS_DIR = resolve(PI_DIR, "..");
/**
 * repoRoot default: the extension lives inside the checkout it indexes
 * (adapters/pi/index.ts → two dirs up), so the common case is zero-config.
 */
export const DEFAULT_REPO_ROOT = resolve(ADAPTERS_DIR, "..");

/** The stable structural marker pi appends the skills block before. */
export const CWD_MARKER = "Current working directory:";

/**
 * Remove the `<available_skills>…</available_skills>` block from a system
 * prompt (indexOf/slice, not regex — no backtracking surface). The 4-line
 * native preamble is left in place: tag boundaries are stable structural
 * markers, prose isn't, and a preamble with no block after it is harmless.
 *
 * - No block present (the expected consumer state): no-op.
 * - Malformed (open tag without close): input returned unchanged.
 * - Our own previously injected block (close tag followed by the trailer
 *   line) is removed including the trailer, making strip+inject idempotent.
 */
export function stripAvailableSkillsBlock(systemPrompt: string): string {
  const open = systemPrompt.indexOf(AVAILABLE_SKILLS_OPEN);
  if (open === -1) return systemPrompt;
  const closeStart = systemPrompt.indexOf(AVAILABLE_SKILLS_CLOSE, open);
  if (closeStart === -1) return systemPrompt;
  let end = closeStart + AVAILABLE_SKILLS_CLOSE.length;
  if (systemPrompt[end] === "\n") end += 1;
  if (systemPrompt.startsWith(INJECTED_BLOCK_TRAILER, end)) {
    end += INJECTED_BLOCK_TRAILER.length;
    if (systemPrompt[end] === "\n") end += 1;
  }
  return systemPrompt.slice(0, open) + systemPrompt.slice(end);
}

/**
 * Insert the rendered block where the native listing sat: before the
 * trailing "Current working directory:" line when locatable, else appended
 * at the end (DESIGN §3.3).
 */
export function injectSkillsBlock(systemPrompt: string, block: string): string {
  const markerIdx = systemPrompt.lastIndexOf(CWD_MARKER);
  if (markerIdx === -1) {
    return systemPrompt.endsWith("\n")
      ? `${systemPrompt}${block}\n`
      : `${systemPrompt}\n${block}\n`;
  }
  const lineStart = systemPrompt.lastIndexOf("\n", markerIdx) + 1;
  return `${systemPrompt.slice(0, lineStart)}${block}\n${systemPrompt.slice(lineStart)}`;
}

/**
 * The minimal index surface the binding consumes — lets tests stub it with
 * a small typed object instead of building a real index or running pi.
 * The real SkillIndex satisfies it structurally.
 */
export interface SkillSearchIndex {
  entries: ReadonlyArray<{ id: string; name: string; description: string; path: string }>;
  search(query: string, k?: number, filters?: SearchFilters): Promise<SearchResult[]>;
}

export interface PushContext {
  index: SkillSearchIndex;
  config: SkillDiscoveryConfig;
}

/** Session warning emitted once when the index degraded to BM25-only (DESIGN §2.5). */
export const BM25_ONLY_MODE_WARNING =
  "embedding endpoint unreachable — degraded to BM25-only ranking for this session";

/**
 * Emit each not-yet-seen warning once, prefixed for attribution. pi exposes
 * no extension-facing logging API (pi-api.md), so the default sink is
 * `console.warn` — extension code runs in pi's process, where stderr reaches
 * the user. The `seen` set is session-scoped (cleared on session_shutdown)
 * so per-turn pin warnings do not repeat every turn.
 */
export function emitWarningsOnce(
  seen: Set<string>,
  warnings: readonly string[],
  sink: (message: string) => void = (message) => console.warn(message),
): void {
  for (const warning of warnings) {
    if (seen.has(warning)) continue;
    seen.add(warning);
    sink(`skill-discovery: ${warning}`);
  }
}

/**
 * Build the per-turn system prompt: strip the native listing, rank against
 * the user prompt, inject pins + ranked top-k (pins first, deduped via the
 * excludeIds filter, capped at k by the shared renderer).
 */
export async function buildTurnSystemPrompt(
  systemPrompt: string,
  userPrompt: string,
  ctx: PushContext,
): Promise<{ systemPrompt: string; warnings: string[] }> {
  const { resolved: pins, warnings } = resolvePins(ctx.config.pins, ctx.index.entries);
  const filters = pins.length > 0 ? { excludeIds: pins.map((pin) => pin.id) } : undefined;
  const ranked =
    userPrompt.trim().length === 0 ? [] : await ctx.index.search(userPrompt, ctx.config.k, filters);
  const stripped = stripAvailableSkillsBlock(systemPrompt);
  if (pins.length + ranked.length === 0) {
    return { systemPrompt: stripped, warnings };
  }
  const block = renderInjectedBlock(pins, ranked, ctx.config.k);
  return {
    systemPrompt: injectSkillsBlock(stripped, block),
    warnings,
  };
}

/**
 * The before_agent_start push handler body (DESIGN §3.3). Takes only the
 * event fields it needs; `event.systemPromptOptions` is deliberately not
 * accepted — treating it as read-only by construction (mutations can leak
 * into future prompt rebuilds).
 */
export async function handleBeforeAgentStart(
  event: { prompt: string; systemPrompt: string },
  ctx: PushContext,
  onWarnings?: (warnings: string[]) => void,
): Promise<{ systemPrompt: string } | undefined> {
  if (!ctx.config.push) return undefined;
  const { systemPrompt, warnings } = await buildTurnSystemPrompt(
    event.systemPrompt,
    event.prompt,
    ctx,
  );
  if (warnings.length > 0) onWarnings?.(warnings);
  return { systemPrompt };
}

/**
 * search_skills execute body: top-k results with the SKILL.md path to read.
 * `details: {}` is always present — the AgentToolResult type declares it
 * required while docs examples omit it, so the defensive choice is to always
 * supply it. Failures throw (pi's convention) rather than being encoded in
 * content. `defaultK` is the config-level default (config.k, which is also
 * the push top-k); an explicit `params.k` from the model always wins.
 */
export async function runSearchSkills(
  index: Pick<SkillSearchIndex, "search">,
  params: { query: string; k?: number },
  defaultK: number = DEFAULT_K,
): Promise<{ content: Array<{ type: "text"; text: string }>; details: Record<string, never> }> {
  const results = await index.search(params.query, params.k ?? defaultK);
  return { content: [{ type: "text", text: renderToolResult(results) }], details: {} };
}

/** Record the directory of every `/skill:` expansion in a before_agent_start prompt. */
export function recordExpandedSkills(state: ClaudeEnvState, prompt: string): void {
  for (const location of extractSkillLocations(prompt)) {
    recordSkillDir(state.expandedDirs, dirname(location));
  }
}

function resolveReadPath(path: string, cwd: string): string {
  const stripped = path.startsWith("@") ? path.slice(1) : path;
  if (stripped === "~") return homedir();
  if (stripped.startsWith("~/")) return resolve(homedir(), stripped.slice(2));
  return isAbsolute(stripped) ? stripped : resolve(cwd, stripped);
}

export interface ClaudeEnvToolCallContext {
  cwd: string;
  sessionManager: { getSessionId(): string; getSessionFile(): string | undefined };
}

/**
 * tool_call body for the Claude Code variables (see core/claude-env.ts). A
 * `read` of a SKILL.md records its directory. A `bash` call referencing
 * `CLAUDE_SKILL_DIR`, `CLAUDE_PLUGIN_ROOT` or `CLAUDE_SESSION_ID` has
 * `event.input.command` rewritten in place; an unresolvable or ambiguous skill
 * directory blocks the call with a reason naming the fix. `indexedDirs` is
 * consulted only when the session tiers find nothing. pi clones tool
 * arguments before `tool_call` runs, so the rewrite reaches execution but not
 * the transcript.
 */
export function handleClaudeEnvToolCall(
  event: { toolName: string; input: Record<string, unknown> },
  ctx: ClaudeEnvToolCallContext,
  state: ClaudeEnvState,
  indexedDirs: () => readonly string[],
  exists: (path: string) => boolean = existsSync,
  realpath: (path: string) => string = realpathOrResolve,
): { block: true; reason: string } | undefined {
  if (event.toolName === "read") {
    const path = event.input.path;
    if (typeof path === "string" && basename(path) === "SKILL.md") {
      recordSkillDir(state.readDirs, dirname(resolveReadPath(path, ctx.cwd)));
    }
    return undefined;
  }
  if (event.toolName !== "bash") return undefined;
  const command = event.input.command;
  if (typeof command !== "string") return undefined;
  const rewrite = rewriteClaudeEnvCommand(
    command,
    state,
    indexedDirs,
    {
      sessionId: deriveSessionId(ctx.sessionManager.getSessionId()),
      sessionFile: ctx.sessionManager.getSessionFile(),
    },
    "pi",
    exists,
    realpath,
  );
  if (rewrite === undefined) return undefined;
  if ("reason" in rewrite) return { block: true, reason: rewrite.reason };
  event.input.command = rewrite.command;
  return undefined;
}

const MODULE_RESOLUTION_CODES = new Set([
  "ERR_MODULE_NOT_FOUND",
  "MODULE_NOT_FOUND",
  "ERR_PACKAGE_PATH_NOT_EXPORTED",
]);

/**
 * Rethrow helper for the fresh-clone failure mode: a module-resolution error
 * gets an explicit "run `bun install` in <checkout>/adapters" message so the
 * consumer gets a diagnosable error instead of a bare resolution stack (and
 * pi's silent-skip in headless pre-trust modes doesn't compound an
 * undiagnosed one). Non-resolution errors pass through unchanged.
 */
export function wrapModuleResolutionError(
  err: unknown,
  specifier: string,
  adaptersDir: string = ADAPTERS_DIR,
): unknown {
  const code =
    typeof err === "object" && err !== null && "code" in err
      ? String((err as { code: unknown }).code)
      : "";
  const message = err instanceof Error ? err.message : String(err);
  const isResolution =
    MODULE_RESOLUTION_CODES.has(code) || /cannot (find|resolve) (module|package)/i.test(message);
  if (!isResolution) return err;
  return new Error(
    `skill-discovery: failed to resolve "${specifier}" — run \`bun install\` in ${adaptersDir} (original: ${message})`,
    { cause: err },
  );
}

/**
 * The binding's first import-dependent action (DESIGN §3.1). At pi runtime
 * the extension loader aliases/virtualizes "typebox" to pi's bundled copy,
 * so this never resolves from adapters/node_modules under pi; a dynamic
 * import keeps the failure catchable so the bun-install hint above can fire
 * where a static top-level import would abort module load first.
 */
async function importTypebox(): Promise<typeof import("typebox")> {
  try {
    return await import("typebox");
  } catch (err) {
    throw wrapModuleResolutionError(err, "typebox");
  }
}

function collectIndexedDirs(repoRoot: string, projectRoot: string): string[] {
  const dirs: string[] = [];
  const seen = new Set<string>();
  const add = (skillPath: string) => {
    const dir = dirname(skillPath);
    const key = realpathOrResolve(dir);
    if (seen.has(key)) return;
    seen.add(key);
    dirs.push(dir);
  };
  for (const entry of scanLocalSkills(projectRoot).entries) add(entry.path);
  for (const entry of scanSkills(repoRoot).entries) add(entry.path);
  return dirs;
}

/**
 * pi extension factory. Heavy work (index build) happens on session_start,
 * not here — factories run in invocations that never start a session;
 * teardown in session_shutdown. The index is built lazily and cached across
 * turns; config is read once per session.
 */
const skillDiscovery = async (pi: ExtensionAPI): Promise<void> => {
  const { Type } = await importTypebox();

  let sessionCwd: string | null = null;
  let loaded: { config: SkillDiscoveryConfig; warnings: string[] } | null = null;
  let indexPromise: Promise<SkillIndex> | null = null;
  /** Warnings already surfaced this session — emitted once, not per turn. */
  const warned = new Set<string>();
  /** Skill directories for ${CLAUDE_SKILL_DIR} resolution; reset on session_shutdown. */
  let claudeEnv = createClaudeEnvState();
  /** Indexed skill directories (scan only, no embeddings), built on first need. */
  let indexedDirs: string[] | null = null;
  let indexedDirsCwd: string | null = null;

  const getCwd = (): string => sessionCwd ?? process.cwd();
  const recordCwd = (cwd: string | undefined): void => {
    if (cwd && cwd.length > 0) sessionCwd = cwd;
  };

  const getConfig = (): SkillDiscoveryConfig => {
    loaded ??= loadConfig({ defaultRepoRoot: DEFAULT_REPO_ROOT, cwd: getCwd() });
    // Surface config-file warnings ("ignored with a warning" is the
    // documented fail-safe contract); the dedupe set makes this once per
    // session even though getConfig runs every turn.
    emitWarningsOnce(warned, loaded.warnings);
    return loaded.config;
  };

  const ensureIndex = (): Promise<SkillIndex> => {
    if (indexPromise === null) {
      const config = getConfig();
      const built = buildIndex({
        repoRoot: config.repoRoot,
        projectRoot: getCwd(),
        plugins: config.plugins,
        embed: { endpoint: config.endpoint, model: config.model },
      }).then((index) => {
        // A `plugins` name the marketplace lacks is a config typo the user
        // should see; the other scan warnings stay silent (DESIGN §2.5).
        emitWarningsOnce(warned, index.warnings.filter(isUnknownPluginWarning));
        // DESIGN §2.5: degradation is silent in the core; the binding logs
        // the resolved mode once.
        if (index.mode === "bm25-only") emitWarningsOnce(warned, [BM25_ONLY_MODE_WARNING]);
        return index;
      });
      // A rejected build must not poison the whole session: clear the cache
      // so the next call retries, while the current caller still sees the
      // original rejection. Identity-guarded so a newer retry isn't clobbered.
      built.catch(() => {
        if (indexPromise === built) indexPromise = null;
      });
      indexPromise = built;
    }
    return indexPromise;
  };

  pi.registerTool({
    name: "search_skills",
    label: "Search skills",
    description: SEARCH_SKILLS_TOOL_DESCRIPTION,
    parameters: Type.Object({
      query: Type.String({ description: "What you are trying to do, in plain words" }),
      k: Type.Optional(Type.Number({ minimum: 1, maximum: 20 })),
    }),
    promptSnippet: "search_skills: find task-specific skills by describing the task",
    // Bullets are appended flat with no tool-name prefix — each must name
    // the tool explicitly.
    promptGuidelines: [
      "Use search_skills when a task looks routine enough that a skill may exist for it.",
      "After search_skills returns, read the SKILL.md path of the best match before acting.",
      // biome-ignore lint/suspicious/noTemplateCurlyInString: names the literal shell variable a skill contains
      "Skills found with search_skills may use ${CLAUDE_SKILL_DIR}; read the skill's SKILL.md first so the adapter can resolve it, or substitute that SKILL.md's absolute directory yourself.",
    ],
    async execute(_toolCallId, params, _signal, _onUpdate, ctx) {
      recordCwd(ctx?.cwd);
      // config.k is the tool's default k too (config.ts / README contract);
      // an explicit params.k from the model wins.
      return runSearchSkills(await ensureIndex(), params, getConfig().k);
    },
  });

  registerAskUser(pi, Type);

  pi.on("session_start", async (_event, ctx) => {
    recordCwd(ctx?.cwd);
    await ensureIndex();
  });

  pi.on("session_shutdown", () => {
    sessionCwd = null;
    loaded = null;
    indexPromise = null;
    warned.clear();
    claudeEnv = createClaudeEnvState();
    indexedDirs = null;
    indexedDirsCwd = null;
  });

  pi.on("tool_call", (event, ctx) => {
    recordCwd(ctx?.cwd);
    return handleClaudeEnvToolCall(event, ctx, claudeEnv, () => {
      const cwd = ctx.cwd || getCwd();
      if (indexedDirs === null || indexedDirsCwd !== cwd) {
        indexedDirsCwd = cwd;
        indexedDirs = collectIndexedDirs(getConfig().repoRoot, cwd);
      }
      return indexedDirs;
    });
  });

  pi.on("before_agent_start", async (event, ctx) => {
    recordCwd(ctx?.cwd);
    recordExpandedSkills(claudeEnv, event.prompt);
    const config = getConfig();
    const index = await ensureIndex();
    return handleBeforeAgentStart(
      { prompt: event.prompt, systemPrompt: event.systemPrompt },
      { index, config },
      (warnings) => emitWarningsOnce(warned, warnings),
    );
  });

  // session-plugin's SessionStart/Stop nudges, which pi never runs from the
  // hook manifest (#2661).
  registerSessionNudges(pi, {
    repoRoot: () => getConfig().repoRoot,
    enabled: () => getConfig().sessionNudges,
  });
};

export default skillDiscovery;
