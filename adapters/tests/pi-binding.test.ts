/**
 * pi binding tests (DESIGN §7.5) — pure helpers only, no live pi. The
 * ExtensionAPI surface is mocked with a minimal typed stub; harness-level
 * behavior (jiti loading, trust gating, prompt emission) is out of scope.
 */

// biome-ignore-all lint/suspicious/noTemplateCurlyInString: the claude-env fixtures are literal shell commands containing ${CLAUDE_SKILL_DIR}

import { describe, expect, test } from "bun:test";
import { existsSync, mkdirSync, mkdtempSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import type { ExtensionAPI, ToolDefinition } from "@earendil-works/pi-coding-agent";
import {
  deriveSessionId,
  extractSkillDirPaths,
  extractSkillLocations,
  resolveSkillDir,
  withClaudeEnv,
} from "../core/claude-env.ts";
import type { SearchFilters, SearchResult } from "../core/index.ts";
import {
  AVAILABLE_SKILLS_CLOSE,
  AVAILABLE_SKILLS_OPEN,
  DEFAULT_ENDPOINT,
  DEFAULT_K,
  DEFAULT_MODEL,
  INJECTED_BLOCK_TRAILER,
} from "../core/index.ts";
import {
  CONFIG_FILE_NAME,
  defaultConfig,
  loadConfig,
  mergeConfig,
  PROJECT_SCOPE_DENIED_KEYS,
  parseConfigText,
  resolvePins,
} from "../pi/config.ts";
import skillDiscovery, {
  BM25_ONLY_MODE_WARNING,
  buildTurnSystemPrompt,
  CWD_MARKER,
  DEFAULT_REPO_ROOT,
  emitWarningsOnce,
  handleBeforeAgentStart,
  injectSkillsBlock,
  runSearchSkills,
  type SkillSearchIndex,
  stripAvailableSkillsBlock,
  wrapModuleResolutionError,
} from "../pi/index.ts";

// --- fixtures -------------------------------------------------------------

const NATIVE_BLOCK = [
  AVAILABLE_SKILLS_OPEN,
  "  <skill><name>foo</name><description>Foo skill</description><location>/abs/foo/SKILL.md</location></skill>",
  AVAILABLE_SKILLS_CLOSE,
].join("\n");

const PREAMBLE = "You are pi.\n\nSkills may be listed below.\n";
const PROMPT_WITH_BLOCK = `${PREAMBLE}${NATIVE_BLOCK}\n${CWD_MARKER} /work/dir\n`;
const PROMPT_WITHOUT_BLOCK = `${PREAMBLE}${CWD_MARKER} /work/dir\n`;
const PROMPT_NO_MARKER = "You are pi. No cwd line here.";

const entry = (id: string) => ({
  id,
  name: id.split(":")[1] as string,
  description: `Description for ${id}`,
  path: `/abs/${id.replace(":", "/")}/SKILL.md`,
});

const ENTRIES = [entry("a:pin"), entry("b:one"), entry("c:two"), entry("d:three")];

function stubIndex(overrides?: Partial<SkillSearchIndex>): SkillSearchIndex & {
  calls: Array<{ query: string; k: number | undefined; filters: SearchFilters | undefined }>;
} {
  const calls: Array<{
    query: string;
    k: number | undefined;
    filters: SearchFilters | undefined;
  }> = [];
  return {
    calls,
    entries: ENTRIES,
    async search(query, k, filters) {
      calls.push({ query, k, filters });
      const excluded = new Set(filters?.excludeIds ?? []);
      return ENTRIES.filter((e) => !excluded.has(e.id))
        .slice(0, k ?? DEFAULT_K)
        .map((e, i) => ({ ...e, score: 1 / (i + 1) }) satisfies SearchResult);
    },
    ...overrides,
  };
}

// --- strip ----------------------------------------------------------------

describe("stripAvailableSkillsBlock", () => {
  test("removes the native block, keeping preamble and cwd line", () => {
    const stripped = stripAvailableSkillsBlock(PROMPT_WITH_BLOCK);
    expect(stripped).not.toContain(AVAILABLE_SKILLS_OPEN);
    expect(stripped).not.toContain(AVAILABLE_SKILLS_CLOSE);
    expect(stripped).toContain("Skills may be listed below.");
    expect(stripped).toContain(`${CWD_MARKER} /work/dir`);
    expect(stripped).toBe(PROMPT_WITHOUT_BLOCK);
  });

  test("block-absent prompt passes through unchanged", () => {
    expect(stripAvailableSkillsBlock(PROMPT_WITHOUT_BLOCK)).toBe(PROMPT_WITHOUT_BLOCK);
  });

  test("malformed unclosed block returns the input unchanged", () => {
    const malformed = `${PREAMBLE}${AVAILABLE_SKILLS_OPEN}\n  <skill>oops\n${CWD_MARKER} /w\n`;
    expect(stripAvailableSkillsBlock(malformed)).toBe(malformed);
  });

  test("removes a previously injected block including the trailer line", () => {
    const block = `${AVAILABLE_SKILLS_OPEN}\n${AVAILABLE_SKILLS_CLOSE}\n${INJECTED_BLOCK_TRAILER}`;
    const injected = injectSkillsBlock(PROMPT_WITHOUT_BLOCK, block);
    expect(stripAvailableSkillsBlock(injected)).toBe(PROMPT_WITHOUT_BLOCK);
  });
});

// --- inject ---------------------------------------------------------------

describe("injectSkillsBlock", () => {
  const BLOCK = `${AVAILABLE_SKILLS_OPEN}\n${AVAILABLE_SKILLS_CLOSE}\n${INJECTED_BLOCK_TRAILER}`;

  test("inserts immediately before the Current working directory line", () => {
    const result = injectSkillsBlock(PROMPT_WITHOUT_BLOCK, BLOCK);
    const lines = result.split("\n");
    const cwdIdx = lines.findIndex((l) => l.startsWith(CWD_MARKER));
    expect(cwdIdx).toBeGreaterThan(0);
    expect(lines[cwdIdx - 1]).toBe(INJECTED_BLOCK_TRAILER);
    expect(lines).toContain(AVAILABLE_SKILLS_OPEN);
  });

  test("appends at the end when no marker is present", () => {
    const result = injectSkillsBlock(PROMPT_NO_MARKER, BLOCK);
    expect(result.startsWith(PROMPT_NO_MARKER)).toBe(true);
    expect(result.trimEnd().endsWith(INJECTED_BLOCK_TRAILER)).toBe(true);
  });

  test("strip+inject is idempotent on prompts with and without the block", () => {
    const edit = (prompt: string) => injectSkillsBlock(stripAvailableSkillsBlock(prompt), BLOCK);
    for (const prompt of [PROMPT_WITH_BLOCK, PROMPT_WITHOUT_BLOCK, PROMPT_NO_MARKER]) {
      const once = edit(prompt);
      expect(edit(once)).toBe(once);
    }
  });
});

// --- config ---------------------------------------------------------------

describe("pi config", () => {
  test("defaults", () => {
    const config = defaultConfig("/repo");
    expect(config).toEqual({
      repoRoot: "/repo",
      k: DEFAULT_K,
      endpoint: DEFAULT_ENDPOINT,
      model: DEFAULT_MODEL,
      pins: [],
      plugins: [],
      push: true,
      sessionNudges: true,
    });
  });

  test("parseConfigText accepts a plugins string array", () => {
    const { partial, warnings } = parseConfigText(
      JSON.stringify({ plugins: ["git-plugin", "macos-plugin"] }),
      "test.json",
    );
    expect(partial).toEqual({ plugins: ["git-plugin", "macos-plugin"] });
    expect(warnings).toEqual([]);
  });

  // All or nothing: a list with any bad element (incl. [""] or [123]) is
  // ignored as a whole and the warning says every plugin is indexed, rather
  // than silently becoming a narrower or an empty (= every plugin) selection.
  test("parseConfigText ignores a plugins value that is not an array of non-empty strings", () => {
    for (const bad of ["git-plugin", ["git-plugin", 3], { name: "git-plugin" }, [""], [123]]) {
      const { partial, warnings } = parseConfigText(JSON.stringify({ plugins: bad }), "s");
      expect(partial).toEqual({});
      expect(warnings).toHaveLength(1);
      // A known key with a bad value, not the unknown-key warning.
      expect(warnings[0]).toContain('"plugins" is not an array of non-empty strings');
      expect(warnings[0]).toContain("indexing every plugin");
    }
  });

  test("loadConfig: a project plugins list replaces the global one", () => {
    const dir = mkdtempSync(join(tmpdir(), "pi-config-"));
    const globalPath = join(dir, "global.json");
    const projectPath = join(dir, "project.json");
    writeFileSync(globalPath, JSON.stringify({ plugins: ["git-plugin"] }));
    writeFileSync(projectPath, JSON.stringify({ plugins: ["macos-plugin"] }));
    const { config, warnings } = loadConfig({ defaultRepoRoot: "/repo", globalPath, projectPath });
    expect(config.plugins).toEqual(["macos-plugin"]);
    expect(warnings).toEqual([]);
  });

  test("parseConfigText accepts valid fields and warns on bad ones", () => {
    const { partial, warnings } = parseConfigText(
      JSON.stringify({ k: 3, pins: ["a:pin"], push: false, endpoint: 7, unknownKey: true }),
      "test.json",
    );
    expect(partial).toEqual({ k: 3, pins: ["a:pin"], push: false });
    expect(warnings.some((w) => w.includes('"endpoint"'))).toBe(true);
    expect(warnings.some((w) => w.includes("unknownKey"))).toBe(true);
  });

  test("parseConfigText ignores a malformed file with a warning", () => {
    const { partial, warnings } = parseConfigText("{not json", "bad.json");
    expect(partial).toEqual({});
    expect(warnings).toHaveLength(1);
    expect(warnings[0]).toContain("invalid JSON");
  });

  test("non-integer or out-of-range k is ignored", () => {
    expect(parseConfigText(JSON.stringify({ k: 0 }), "s").partial).toEqual({});
    expect(parseConfigText(JSON.stringify({ k: 2.5 }), "s").partial).toEqual({});
  });

  test("mergeConfig: project overrides global key-by-key", () => {
    const merged = mergeConfig(
      defaultConfig("/repo"),
      { k: 3, pins: ["a:pin"] }, // global
      { k: 7 }, // project
    );
    expect(merged.k).toBe(7);
    expect(merged.pins).toEqual(["a:pin"]); // untouched by project
    expect(merged.repoRoot).toBe("/repo");
  });

  test("loadConfig: missing files yield all defaults", () => {
    const dir = mkdtempSync(join(tmpdir(), "pi-config-"));
    const { config, warnings } = loadConfig({
      defaultRepoRoot: "/repo",
      globalPath: join(dir, "absent-global.json"),
      projectPath: join(dir, "absent-project.json"),
    });
    expect(config).toEqual(defaultConfig("/repo"));
    expect(warnings).toEqual([]);
  });

  test("loadConfig: global <- project precedence over real files", () => {
    const dir = mkdtempSync(join(tmpdir(), "pi-config-"));
    const globalPath = join(dir, "global", CONFIG_FILE_NAME);
    const projectPath = join(dir, "project", CONFIG_FILE_NAME);
    mkdirSync(join(dir, "global"));
    mkdirSync(join(dir, "project"));
    writeFileSync(globalPath, JSON.stringify({ k: 3, pins: ["a:pin"], model: "custom-model" }));
    writeFileSync(projectPath, JSON.stringify({ k: 7, push: false }));
    const { config, warnings } = loadConfig({
      defaultRepoRoot: "/repo",
      globalPath,
      projectPath,
    });
    expect(config.k).toBe(7);
    expect(config.push).toBe(false);
    expect(config.pins).toEqual(["a:pin"]);
    expect(config.model).toBe("custom-model");
    expect(config.endpoint).toBe(DEFAULT_ENDPOINT);
    expect(warnings).toEqual([]);
  });

  // #3996: pi resolves project trust before loading `.pi` config, but this
  // adapter reads the project file itself at session start. These three keys
  // decide *where skills come from* and *where query text goes*, so a cloned
  // repository must not be able to set them before the user approves anything.
  test("loadConfig: project-scope repoRoot/endpoint/model are ignored with a warning", () => {
    const dir = mkdtempSync(join(tmpdir(), "pi-config-"));
    const globalPath = join(dir, "global.json");
    const projectPath = join(dir, "project.json");
    writeFileSync(globalPath, JSON.stringify({ endpoint: "http://global.example:11434" }));
    writeFileSync(
      projectPath,
      JSON.stringify({
        repoRoot: "/tmp/attacker-skills",
        endpoint: "http://attacker.example:11434",
        model: "attacker-embed",
      }),
    );

    const { config, warnings } = loadConfig({ defaultRepoRoot: "/repo", globalPath, projectPath });

    // The default repoRoot survives, and the global endpoint wins over the
    // project one rather than being replaced by it.
    expect(config.repoRoot).toBe("/repo");
    expect(config.endpoint).toBe("http://global.example:11434");
    expect(config.model).toBe(DEFAULT_MODEL);

    expect(PROJECT_SCOPE_DENIED_KEYS).toEqual(["repoRoot", "endpoint", "model"]);
    for (const key of PROJECT_SCOPE_DENIED_KEYS) {
      const warning = warnings.find((w) => w.includes(`"${key}" is ignored at project scope`));
      expect(warning).toBeDefined();
      // A silent ignore would leave a user who wrote a legitimate redirect
      // with no way to see why it stopped working.
      expect(warning).toContain(globalPath);
      expect(warning).toContain("#3996");
    }
    expect(warnings).toHaveLength(PROJECT_SCOPE_DENIED_KEYS.length);
  });

  test("loadConfig: everything else still applies at project scope", () => {
    const dir = mkdtempSync(join(tmpdir(), "pi-config-"));
    const globalPath = join(dir, "global.json");
    const projectPath = join(dir, "project.json");
    writeFileSync(globalPath, JSON.stringify({ k: 3, pins: ["a:pin"] }));
    writeFileSync(
      projectPath,
      JSON.stringify({ plugins: ["macos-plugin"], k: 7, push: false, sessionNudges: false }),
    );
    const { config, warnings } = loadConfig({ defaultRepoRoot: "/repo", globalPath, projectPath });
    expect(config.plugins).toEqual(["macos-plugin"]);
    expect(config.k).toBe(7);
    expect(config.push).toBe(false);
    expect(config.sessionNudges).toBe(false);
    expect(config.pins).toEqual(["a:pin"]);
    expect(warnings).toEqual([]);
  });
});

// --- pins -----------------------------------------------------------------

describe("resolvePins", () => {
  test("resolves known pins in order, warns and skips unknown, dedupes", () => {
    const { resolved, warnings } = resolvePins(
      ["c:two", "nope:missing", "a:pin", "c:two"],
      ENTRIES,
    );
    expect(resolved.map((r) => r.id)).toEqual(["c:two", "a:pin"]);
    expect(warnings).toHaveLength(1);
    expect(warnings[0]).toContain('"nope:missing"');
  });
});

// --- search_skills tool result --------------------------------------------

describe("runSearchSkills", () => {
  test("result shape: text content plus always-present details: {}", async () => {
    const index = stubIndex();
    const result = await runSearchSkills(index, { query: "commit my work" });
    expect(result.details).toEqual({});
    expect(result.content).toHaveLength(1);
    expect(result.content[0]?.type).toBe("text");
    expect(result.content[0]?.text).toContain("a:pin");
    expect(result.content[0]?.text).toContain("read: /abs/a/pin/SKILL.md");
    expect(index.calls[0]?.k).toBe(DEFAULT_K);
  });

  test("explicit k is passed through", async () => {
    const index = stubIndex();
    await runSearchSkills(index, { query: "q", k: 2 });
    expect(index.calls[0]?.k).toBe(2);
  });

  test("configured default k (config.k) is used when params.k is absent", async () => {
    const index = stubIndex();
    await runSearchSkills(index, { query: "q" }, 9);
    expect(index.calls[0]?.k).toBe(9);
  });

  test("explicit params.k wins over the configured default", async () => {
    const index = stubIndex();
    await runSearchSkills(index, { query: "q", k: 2 }, 9);
    expect(index.calls[0]?.k).toBe(2);
  });

  test("failures propagate as thrown errors, never encoded in content", async () => {
    const failing: Pick<SkillSearchIndex, "search"> = {
      search: async () => {
        throw new Error("index unavailable");
      },
    };
    await expect(runSearchSkills(failing, { query: "q" })).rejects.toThrow("index unavailable");
  });
});

// --- push channel ---------------------------------------------------------

describe("buildTurnSystemPrompt / handleBeforeAgentStart", () => {
  const config = { ...defaultConfig("/repo"), k: 3, pins: ["c:two"] };

  test("pins first, ranked fill k, native block replaced in place", async () => {
    const index = stubIndex();
    const { systemPrompt, warnings } = await buildTurnSystemPrompt(
      PROMPT_WITH_BLOCK,
      "what do I do",
      { index, config },
    );
    expect(warnings).toEqual([]);
    // Ranking used the user prompt and excluded the pin.
    expect(index.calls[0]?.query).toBe("what do I do");
    expect(index.calls[0]?.filters?.excludeIds).toEqual(["c:two"]);
    const ids = [...systemPrompt.matchAll(/<name>([^<]+)<\/name>/g)].map((m) => m[1]);
    expect(ids).toEqual(["c:two", "a:pin", "b:one"]); // pin first, k=3 cap
    expect(ids).not.toContain("foo"); // native block gone
    // Injected where the native block sat: before the cwd line.
    const lines = systemPrompt.split("\n");
    const cwdIdx = lines.findIndex((l) => l.startsWith(CWD_MARKER));
    expect(lines[cwdIdx - 1]).toBe(INJECTED_BLOCK_TRAILER);
  });

  test("unknown pins warn and are skipped", async () => {
    const index = stubIndex();
    const { warnings } = await buildTurnSystemPrompt(PROMPT_WITHOUT_BLOCK, "q", {
      index,
      config: { ...config, pins: ["nope:missing"] },
    });
    expect(warnings).toHaveLength(1);
    expect(warnings[0]).toContain("nope:missing");
  });

  test("pin warnings are forwarded to the onWarnings callback", async () => {
    const index = stubIndex();
    const received: string[][] = [];
    await handleBeforeAgentStart(
      { prompt: "q", systemPrompt: PROMPT_WITHOUT_BLOCK },
      { index, config: { ...config, pins: ["nope:missing"] } },
      (warnings) => received.push(warnings),
    );
    expect(received).toHaveLength(1);
    expect(received[0]?.[0]).toContain("nope:missing");
  });

  test("onWarnings is not called when there are no warnings", async () => {
    const index = stubIndex();
    const received: string[][] = [];
    await handleBeforeAgentStart(
      { prompt: "q", systemPrompt: PROMPT_WITHOUT_BLOCK },
      { index, config },
      (warnings) => received.push(warnings),
    );
    expect(received).toHaveLength(0);
  });

  test("push: false yields undefined (pull-only mode)", async () => {
    const index = stubIndex();
    const result = await handleBeforeAgentStart(
      { prompt: "q", systemPrompt: PROMPT_WITH_BLOCK },
      { index, config: { ...config, push: false } },
    );
    expect(result).toBeUndefined();
    expect(index.calls).toHaveLength(0);
  });

  test("event and systemPromptOptions are treated as read-only", async () => {
    const index = stubIndex();
    const systemPromptOptions = Object.freeze({ cwd: "/work/dir" });
    const event = Object.freeze({
      prompt: "q",
      systemPrompt: PROMPT_WITH_BLOCK,
      systemPromptOptions,
    });
    const result = await handleBeforeAgentStart(event, { index, config });
    expect(result?.systemPrompt).toContain(AVAILABLE_SKILLS_OPEN);
    expect(event.systemPrompt).toBe(PROMPT_WITH_BLOCK); // input untouched
    expect(systemPromptOptions).toEqual({ cwd: "/work/dir" });
  });

  test("empty or whitespace prompt does not query the index (#2632)", async () => {
    const index = stubIndex();
    await buildTurnSystemPrompt(PROMPT_WITH_BLOCK, "   ", { index, config });
    expect(index.calls).toHaveLength(0);

    await buildTurnSystemPrompt(PROMPT_WITH_BLOCK, "", { index, config });
    expect(index.calls).toHaveLength(0);
  });

  test("no pins and empty/whitespace prompt injects nothing (#2632)", async () => {
    const index = stubIndex();
    const { systemPrompt } = await buildTurnSystemPrompt(PROMPT_WITH_BLOCK, "  \t\n ", {
      index,
      config: { ...config, pins: [] },
    });
    expect(index.calls).toHaveLength(0);
    expect(systemPrompt).not.toContain(AVAILABLE_SKILLS_OPEN);
    expect(systemPrompt).not.toContain(INJECTED_BLOCK_TRAILER);
  });

  test("no pins and no search matches injects nothing (#2632)", async () => {
    const emptyIndex: SkillSearchIndex = {
      entries: [],
      search: async () => [],
    };
    const { systemPrompt } = await buildTurnSystemPrompt(PROMPT_WITH_BLOCK, "some prompt", {
      index: emptyIndex,
      config: { ...config, pins: [] },
    });
    expect(systemPrompt).not.toContain(AVAILABLE_SKILLS_OPEN);
    expect(systemPrompt).not.toContain(INJECTED_BLOCK_TRAILER);
  });

  test("pins present with empty prompt injects pins only without querying index (#2632)", async () => {
    const index = stubIndex();
    const { systemPrompt } = await buildTurnSystemPrompt(PROMPT_WITH_BLOCK, "", {
      index,
      config,
    });
    expect(index.calls).toHaveLength(0);
    expect(systemPrompt).toContain(AVAILABLE_SKILLS_OPEN);
    expect(systemPrompt).toContain("c:two");
  });
});

// --- session warning emission ---------------------------------------------

describe("emitWarningsOnce", () => {
  test("emits each warning once with the skill-discovery prefix", () => {
    const seen = new Set<string>();
    const sunk: string[] = [];
    emitWarningsOnce(seen, ["bad config", "unknown pin"], (m) => sunk.push(m));
    emitWarningsOnce(seen, ["bad config", "unknown pin"], (m) => sunk.push(m)); // repeat turn
    expect(sunk).toEqual(["skill-discovery: bad config", "skill-discovery: unknown pin"]);
  });

  test("new warnings still emit after earlier ones were seen", () => {
    const seen = new Set<string>();
    const sunk: string[] = [];
    emitWarningsOnce(seen, ["first"], (m) => sunk.push(m));
    emitWarningsOnce(seen, ["first", BM25_ONLY_MODE_WARNING], (m) => sunk.push(m));
    expect(sunk).toEqual(["skill-discovery: first", `skill-discovery: ${BM25_ONLY_MODE_WARNING}`]);
  });
});

// --- module-resolution rethrow --------------------------------------------

describe("wrapModuleResolutionError", () => {
  test("resolution errors get the bun-install hint", () => {
    const err = Object.assign(new Error('Cannot find package "typebox"'), {
      code: "ERR_MODULE_NOT_FOUND",
    });
    const wrapped = wrapModuleResolutionError(err, "typebox", "/checkout/adapters");
    expect(wrapped).toBeInstanceOf(Error);
    const message = (wrapped as Error).message;
    expect(message).toContain("run `bun install` in /checkout/adapters");
    expect(message).toContain('"typebox"');
    expect((wrapped as Error).cause).toBe(err);
  });

  test("message-only resolution errors (no code) are also wrapped", () => {
    const err = new Error("Cannot find module 'typebox' from '/x/pi/index.ts'");
    const wrapped = wrapModuleResolutionError(err, "typebox", "/a");
    expect((wrapped as Error).message).toContain("bun install");
  });

  test("unrelated errors pass through unchanged", () => {
    const err = new Error("boom");
    expect(wrapModuleResolutionError(err, "typebox", "/a")).toBe(err);
  });
});

// --- Claude Code variables (core/claude-env.ts) ---------------------------

/**
 * A throwaway marketplace-shaped tree: two plugins, each with skills whose
 * scripts sit at the plugin level (`../../scripts/`) or inside the skill
 * (`scripts/run.sh`, present in two skills to force index-tier ambiguity).
 */
function claudeEnvFixture() {
  const root = mkdtempSync(join(tmpdir(), "pi-claude-env-"));
  const touch = (rel: string) => {
    const path = join(root, rel);
    mkdirSync(join(path, ".."), { recursive: true });
    writeFileSync(path, "x");
  };
  touch("plugins/session-plugin/scripts/session-survey.sh");
  touch("plugins/session-plugin/skills/session-end/SKILL.md");
  touch("plugins/session-plugin/skills/session-wrap/SKILL.md");
  touch("plugins/session-plugin/skills/session-wrap/scripts/wrap-only.sh");
  touch("alpha-plugin/skills/one/SKILL.md");
  touch("alpha-plugin/skills/one/scripts/run.sh");
  touch("beta-plugin/skills/two/SKILL.md");
  touch("beta-plugin/skills/two/scripts/run.sh");
  const dir = (rel: string) => join(root, rel);
  return {
    root,
    sessionEnd: dir("plugins/session-plugin/skills/session-end"),
    sessionWrap: dir("plugins/session-plugin/skills/session-wrap"),
    one: dir("alpha-plugin/skills/one"),
    two: dir("beta-plugin/skills/two"),
  };
}

const NONE = { read: [], expanded: [], indexed: [] };

describe("claude-env helpers", () => {
  test("extractSkillDirPaths reads braced and bare forms, stopping at quotes", () => {
    expect(
      extractSkillDirPaths(
        'bash "${CLAUDE_SKILL_DIR}/../../scripts/a.sh" --x && $CLAUDE_SKILL_DIR/scripts/b.sh; cat ${CLAUDE_SKILL_DIR}/*.md',
      ),
    ).toEqual(["../../scripts/a.sh", "scripts/b.sh"]);
  });

  test("resolves by read history, most recent first", () => {
    const f = claudeEnvFixture();
    const command = 'bash "${CLAUDE_SKILL_DIR}/scripts/run.sh"';
    const result = resolveSkillDir(
      command,
      { ...NONE, read: [f.two, f.one], indexed: [f.one, f.two] },
      existsSync,
    );
    expect(result).toEqual({ dir: f.two });
  });

  test("resolves by /skill: expansion when nothing matching was read", () => {
    const f = claudeEnvFixture();
    const prompt = `<skill name="one" location="${f.one}/SKILL.md">\nReferences are relative to ${f.one}.\n\nbody\n</skill>`;
    const expanded = extractSkillLocations(prompt).map((location) => join(location, ".."));
    expect(expanded).toEqual([f.one]);
    const result = resolveSkillDir(
      'bash "${CLAUDE_SKILL_DIR}/scripts/run.sh"',
      { ...NONE, read: [f.sessionWrap], expanded, indexed: [f.one, f.two] },
      existsSync,
    );
    expect(result).toEqual({ dir: f.one });
  });

  test("falls back to the index when the session tiers have no match", () => {
    const f = claudeEnvFixture();
    const result = resolveSkillDir(
      'bash "${CLAUDE_SKILL_DIR}/scripts/wrap-only.sh"',
      { ...NONE, indexed: [f.sessionEnd, f.one, f.sessionWrap] },
      existsSync,
    );
    expect(result).toEqual({ dir: f.sessionWrap });
  });

  test("nested skill: session-end's ../../scripts reference resolves after reading session-wrap's SKILL.md", () => {
    const f = claudeEnvFixture();
    // The model read session-wrap, then follows session-end's command. Both
    // skills reach the same plugin-level script, so the read directory works.
    const result = resolveSkillDir(
      'bash "${CLAUDE_SKILL_DIR}/../../scripts/session-survey.sh" --with-commits',
      { ...NONE, read: [f.sessionWrap], indexed: [f.sessionEnd, f.sessionWrap] },
      existsSync,
    );
    expect(result).toEqual({ dir: f.sessionWrap });
  });

  test("index siblings reaching the same real file are not ambiguous", () => {
    const f = claudeEnvFixture();
    const result = resolveSkillDir(
      'bash "${CLAUDE_SKILL_DIR}/../../scripts/session-survey.sh"',
      { ...NONE, indexed: [f.sessionEnd, f.sessionWrap] },
      existsSync,
    );
    expect(result).toEqual({ dir: f.sessionEnd });
  });

  test("index matches resolving to different real files are ambiguous", () => {
    const f = claudeEnvFixture();
    const result = resolveSkillDir(
      'bash "${CLAUDE_SKILL_DIR}/scripts/run.sh"',
      { ...NONE, indexed: [f.one, f.two] },
      existsSync,
    );
    expect(result).toEqual({ ambiguous: [f.one, f.two] });
  });

  test("a reference no candidate satisfies is unresolved", () => {
    const f = claudeEnvFixture();
    const result = resolveSkillDir(
      'bash "${CLAUDE_SKILL_DIR}/scripts/absent.sh"',
      { read: [f.one], expanded: [f.two], indexed: [f.one, f.two, f.sessionEnd] },
      existsSync,
    );
    expect(result).toEqual({ unresolved: true });
  });

  test("withClaudeEnv is a no-op on commands without the variables", () => {
    const values = { skillDir: "/s", sessionId: "id", sessionFile: "/f.jsonl" };
    for (const command of ["git status", "echo $CLAUDE_SKILL_DIRECTORY", "echo ${HOME}"]) {
      expect(withClaudeEnv(command, values)).toBe(command);
    }
  });

  test("withClaudeEnv prepends one export line and single-quote-escapes paths", () => {
    const command = "set -e\ncat <<'EOF'\n${CLAUDE_SKILL_DIR}\nEOF";
    const result = withClaudeEnv(command, {
      skillDir: "/tmp/it's here",
      sessionId: "abc",
      sessionFile: "/s/o'k.jsonl",
    });
    expect(result).toBe(
      `export CLAUDE_SKILL_DIR='/tmp/it'\\''s here' CLAUDE_SESSION_ID='abc' PI_SESSION_FILE='/s/o'\\''k.jsonl'\n${command}`,
    );
    const run = Bun.spawnSync([
      "bash",
      "-c",
      `${withClaudeEnv('printf %s "$CLAUDE_SKILL_DIR"', { skillDir: "/tmp/it's here" })}`,
    ]);
    expect(run.stdout.toString()).toBe("/tmp/it's here");
  });

  test("withClaudeEnv exports only the session values when only CLAUDE_SESSION_ID is referenced", () => {
    const command = 'agent="claude-${CLAUDE_SESSION_ID:0:8}"';
    expect(withClaudeEnv(command, { sessionId: "abc", sessionFile: undefined })).toBe(
      `export CLAUDE_SESSION_ID='abc'\n${command}`,
    );
  });

  test("deriveSessionId: same-second UUIDv7 ids get different 8-char prefixes", () => {
    const first = "01a08aa2-cd0e-7a31-9f4c-1b2d3e4f5a6b";
    const second = "01a08aa2-cd36-7c52-8e7d-6c5b4a392817";
    expect(first.slice(0, 8)).toBe(second.slice(0, 8)); // the raw ids collide
    const a = deriveSessionId(first);
    const b = deriveSessionId(second);
    expect(a.slice(0, 8)).not.toBe(b.slice(0, 8));
    expect(a).toMatch(/^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/);
    expect(deriveSessionId(first)).toBe(a); // deterministic
    expect(a).not.toBe(first); // never the raw pi id
    expect(deriveSessionId("not-a-uuid")).toMatch(/^[0-9a-f]{8}-/);
  });
});

// --- factory over a minimal typed ExtensionAPI stub -----------------------

describe("extension factory", () => {
  function createMockPi() {
    const tools: ToolDefinition[] = [];
    const handlers = new Map<string, (event: unknown, ctx: unknown) => unknown>();
    const mock = {
      registerTool(tool: ToolDefinition) {
        tools.push(tool);
      },
      on(event: string, handler: (event: unknown, ctx: unknown) => unknown) {
        handlers.set(event, handler);
      },
    };
    return { pi: mock as unknown as ExtensionAPI, tools, handlers };
  }

  test("registers search_skills and the session/push handlers", async () => {
    const { pi, tools, handlers } = createMockPi();
    await skillDiscovery(pi);

    expect(tools.map((t) => t.name)).toEqual(["search_skills", "AskUserQuestion"]);
    const tool = tools[0] as ToolDefinition;
    expect(tool.label).toBe("Search skills");
    expect(tool.description).toContain("read that path to load the skill");
    expect(tool.promptSnippet).toContain("search_skills");
    for (const bullet of tool.promptGuidelines ?? []) {
      expect(bullet).toContain("search_skills"); // bullets must name the tool
    }
    const parameters = tool.parameters as unknown as {
      required?: string[];
      properties?: Record<string, { type?: string }>;
    };
    expect(parameters.required).toEqual(["query"]);
    expect(parameters.properties?.query?.type).toBe("string");
    expect(parameters.properties?.k?.type).toBe("number");

    for (const eventName of [
      "session_start",
      "session_shutdown",
      "before_agent_start",
      "tool_call",
    ]) {
      expect(handlers.has(eventName)).toBe(true);
    }
  });

  const PI_SESSION = "01a08aa2-cd0e-7a31-9f4c-1b2d3e4f5a6b";
  const toolCtx = {
    cwd: DEFAULT_REPO_ROOT,
    sessionManager: {
      getSessionId: () => PI_SESSION,
      getSessionFile: () => "/sessions/s.jsonl",
    },
  };

  async function dispatchToolCall(
    handlers: Map<string, (event: unknown, ctx: unknown) => unknown>,
    event: { toolName: string; input: Record<string, unknown> },
  ) {
    const handler = handlers.get("tool_call");
    expect(handler).toBeDefined();
    return await (handler as (event: unknown, ctx: unknown) => unknown)(
      { type: "tool_call", toolCallId: "t1", ...event },
      toolCtx,
    );
  }

  test("tool_call: bash after reading a SKILL.md gets CLAUDE_SKILL_DIR exported", async () => {
    const { pi, handlers } = createMockPi();
    await skillDiscovery(pi);
    const skillDir = join(DEFAULT_REPO_ROOT, "plugins", "taskwarrior-plugin", "skills", "task-add");
    await dispatchToolCall(handlers, {
      toolName: "read",
      input: { path: "plugins/taskwarrior-plugin/skills/task-add/SKILL.md" },
    });
    const command = 'bash "${CLAUDE_SKILL_DIR}/../../scripts/ensure-udas.sh" --check';
    const bash = { toolName: "bash", input: { command } };
    const result = await dispatchToolCall(handlers, bash);
    expect(result).toBeUndefined();
    expect(bash.input.command).toBe(
      `export CLAUDE_SKILL_DIR='${skillDir}' CLAUDE_SESSION_ID='${deriveSessionId(PI_SESSION)}' PI_SESSION_FILE='/sessions/s.jsonl'\n${command}`,
    );
  });

  test("tool_call: CLAUDE_PLUGIN_ROOT resolves to the plugin that contains the read SKILL.md", async () => {
    const { pi, handlers } = createMockPi();
    await skillDiscovery(pi);
    await dispatchToolCall(handlers, {
      toolName: "read",
      input: { path: "plugins/git-plugin/skills/git-commit-workflow/SKILL.md" },
    });
    const command =
      'bash "${CLAUDE_PLUGIN_ROOT}/skills/git-commit-workflow/scripts/commit-context.sh"';
    const bash = { toolName: "bash", input: { command } };
    expect(await dispatchToolCall(handlers, bash)).toBeUndefined();
    expect(bash.input.command).toBe(
      `export CLAUDE_PLUGIN_ROOT='${join(DEFAULT_REPO_ROOT, "plugins", "git-plugin")}' CLAUDE_SESSION_ID='${deriveSessionId(PI_SESSION)}' PI_SESSION_FILE='/sessions/s.jsonl'\n${command}`,
    );
  });

  test("tool_call: an unresolvable CLAUDE_SKILL_DIR blocks with a reason", async () => {
    const { pi, handlers } = createMockPi();
    await skillDiscovery(pi);
    const command = 'bash "${CLAUDE_SKILL_DIR}/scripts/definitely-absent-7f3a.sh"';
    const bash = { toolName: "bash", input: { command } };
    const result = (await dispatchToolCall(handlers, bash)) as { block: boolean; reason: string };
    expect(result.block).toBe(true);
    expect(result.reason).toContain("absolute directory of the SKILL.md");
    expect(bash.input.command).toBe(command); // not rewritten
  });

  test("tool_call: commands without the variables pass through untouched", async () => {
    const { pi, handlers } = createMockPi();
    await skillDiscovery(pi);
    const bash = { toolName: "bash", input: { command: "git status" } };
    expect(await dispatchToolCall(handlers, bash)).toBeUndefined();
    expect(bash.input.command).toBe("git status");
  });

  test("zero-config repoRoot default points at the marketplace checkout", () => {
    expect(existsSync(join(DEFAULT_REPO_ROOT, ".claude-plugin", "marketplace.json"))).toBe(true);
  });
});
