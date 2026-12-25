/**
 * What both OpenCode bindings share (index.ts for OpenCode 1, v2.ts for
 * OpenCode 2): the lazily built skill index, the block pushed onto the system
 * prompt, and the Claude Code variable rewrite of a shell call.
 */

import { basename, dirname, isAbsolute, resolve } from "node:path";
import {
  type ClaudeEnvState,
  createClaudeEnvState,
  deriveSessionId,
  realpathOrResolve,
  recordSkillDir,
  rewriteClaudeEnvCommand,
} from "../core/claude-env.ts";
import {
  AVAILABLE_SKILLS_OPEN,
  buildIndex,
  DEFAULT_K,
  isUnknownPluginWarning,
  renderInjectedBlock,
  renderToolResult,
  type SkillEntry,
  type SkillIndex,
  scanLocalSkills,
  scanSkills,
  stripAvailableSkillsBlocks,
} from "../core/index.ts";
import type { OpencodeBindingConfig } from "./config.ts";

export const LOG_PREFIX = "[skill-discovery]";

/** Pins are ids ("plugin:skill") resolved against the index; unknown pins warn and skip (§3.4). */
export function resolvePins(
  ids: string[],
  entries: SkillEntry[],
): { pins: SkillEntry[]; unknown: string[] } {
  const byId = new Map(entries.map((e) => [e.id, e]));
  const pins: SkillEntry[] = [];
  const unknown: string[] = [];
  for (const id of ids) {
    const entry = byId.get(id);
    if (entry) pins.push(entry);
    else unknown.push(id);
  }
  return { pins, unknown };
}

interface PluginState {
  index: SkillIndex;
  pins: SkillEntry[];
}

/** The harness name the unresolved-directory reason gives the model. */
const HARNESS = "OpenCode";

/**
 * tool.execute.before body for the Claude Code variables (core/claude-env.ts).
 * A `read` of a SKILL.md records its directory (OpenCode's read tool takes
 * `filePath`, `path` in OpenCode 2, and resolves a relative one against the
 * instance directory). A `bash` call (`shell` in OpenCode 2) referencing a variable has `output.args.command` rewritten IN
 * PLACE: session/tools.ts (verified at v1.18.3) passes the same `args` object
 * to the trigger and then to `item.execute`, so reassigning `output.args` is
 * silently discarded. An unresolvable or ambiguous skill directory THROWS:
 * the trigger runs the hook inside `Effect.promise`, so the rejection fails
 * the tool call before it runs and the model receives the reason — the same
 * path OpenCode's documented env-protection example and the generated hook
 * plugins (scripts/generate-opencode-hook-plugins.py) use to block a call.
 *
 * Unlike pi, OpenCode keeps the mutated `args` as the tool part's input, so
 * the prepended `export` line is visible in the transcript. OpenCode's shell
 * permission scan collects only tree-sitter `command` nodes, and `export …`
 * parses as a `declaration_command`, so the line adds no permission pattern.
 */
export function handleClaudeEnvToolExecute(
  input: { tool: string; sessionID: string },
  output: { args: Record<string, unknown> },
  state: ClaudeEnvState,
  indexedDirs: () => readonly string[],
  directory: string,
  exists?: (path: string) => boolean,
  realpath: (path: string) => string = realpathOrResolve,
): void {
  const args = output.args;
  if (input.tool === "read") {
    const filePath = args?.filePath ?? args?.path;
    if (typeof filePath === "string" && basename(filePath) === "SKILL.md") {
      const absolute = isAbsolute(filePath) ? filePath : resolve(directory, filePath);
      recordSkillDir(state.readDirs, dirname(absolute));
    }
    return;
  }
  if (input.tool !== "bash" && input.tool !== "shell") return;
  const command = args?.command;
  if (typeof command !== "string") return;
  const rewrite = rewriteClaudeEnvCommand(
    command,
    state,
    indexedDirs,
    { sessionId: deriveSessionId(input.sessionID) },
    HARNESS,
    exists,
    realpath,
  );
  if (rewrite === undefined) return;
  if ("reason" in rewrite) throw new Error(rewrite.reason);
  args.command = rewrite.command;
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
 * Remove OpenCode's own <available_skills> span from one system prompt
 * element; `undefined` when nothing else was in it. By SUBSTRING: OpenCode 1
 * joins the entire system prompt into ONE element before its hook fires, so
 * dropping whole matching elements would delete the whole prompt.
 */
export function withoutNativeSkills(element: string): string | undefined {
  if (!element.includes(AVAILABLE_SKILLS_OPEN)) return element;
  const stripped = stripAvailableSkillsBlocks(element);
  return stripped.trim().length > 0 ? stripped : undefined;
}

/** The skill index of one plugin instance and everything answered from it. */
export function createSkillSource(config: OpencodeBindingConfig, directory: string) {
  // Heavy work (index build) is lazy and memoized: the factory returns
  // fast, and a build failure surfaces on first use, not at plugin load.
  let statePromise: Promise<PluginState> | null = null;
  const getState = (): Promise<PluginState> => {
    statePromise ??= (async () => {
      const index = await buildIndex({
        repoRoot: config.repoRoot,
        projectRoot: directory,
        plugins: config.plugins,
        embed: { endpoint: config.endpoint, model: config.model },
      });
      for (const warning of index.warnings.filter(isUnknownPluginWarning)) {
        console.warn(`${LOG_PREFIX} ${warning}`);
      }
      const { pins, unknown } = resolvePins(config.pins, index.entries);
      for (const id of unknown) console.warn(`${LOG_PREFIX} unknown pin "${id}" skipped`);
      return { index, pins };
    })();
    return statePromise;
  };

  // One plugin instance serves every session of an OpenCode instance, so the
  // read history behind ${CLAUDE_SKILL_DIR} is keyed by session. The indexed
  // skill directories (scan only, no embeddings) are built on first need.
  const claudeEnvBySession = new Map<string, ClaudeEnvState>();
  let indexedDirs: string[] | null = null;
  let pushFailureLogged = false;

  return {
    /** The search_skills tool's answer. */
    async search(query: string, k?: number): Promise<string> {
      const { index } = await getState();
      return renderToolResult(await index.search(query, k ?? DEFAULT_K));
    },

    /** The Claude Code variable rewrite, with this instance's session state. */
    rewriteToolCall(
      input: { tool: string; sessionID: string },
      output: { args: Record<string, unknown> },
    ): void {
      let state = claudeEnvBySession.get(input.sessionID);
      if (state === undefined) {
        state = createClaudeEnvState();
        claudeEnvBySession.set(input.sessionID, state);
      }
      const dirs = () => {
        indexedDirs ??= collectIndexedDirs(config.repoRoot, directory);
        return indexedDirs;
      };
      handleClaudeEnvToolExecute(input, output, state, dirs, directory);
    },

    /**
     * The block of pins and skills ranked against the latest user message.
     * Nothing selected (no pins, no captured message or no ranked hits):
     * `undefined`, because an empty <available_skills> block with the "listed
     * above" trailer would be self-contradictory, and search_skills remains
     * the routing surface. A failure is logged once and yields `undefined`:
     * push is best-effort by design.
     */
    async injectedBlock(latestUserMessage: string | null): Promise<string | undefined> {
      try {
        const { index, pins } = await getState();
        const ranked =
          latestUserMessage === null
            ? [] // first turn with no captured message: inject pins only
            : await index.search(latestUserMessage, config.k, {
                excludeIds: pins.map((pin) => pin.id),
              });
        if (pins.length + ranked.length === 0) return undefined;
        return renderInjectedBlock(pins, ranked, config.k);
      } catch (error) {
        if (!pushFailureLogged) {
          pushFailureLogged = true;
          console.warn(`${LOG_PREFIX} push injection failed: ${String(error)}`);
        }
        return undefined;
      }
    },
  };
}
