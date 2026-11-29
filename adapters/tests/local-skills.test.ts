/**
 * Project-local skill indexing tests (#3908): covers `scanLocalSkills`,
 * `buildIndex({ projectRoot })`, and both runtime bindings (`pi/` and
 * `opencode/`).
 *
 * All temporary skill trees are created dynamically under `tmpdir()` and
 * removed in `afterAll` — no committed fixture path contains "/skills/".
 */

// biome-ignore-all lint/suspicious/noTemplateCurlyInString: tool-call fixtures are literal shell commands containing ${CLAUDE_SKILL_DIR}

import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import {
  cpSync,
  existsSync,
  mkdirSync,
  mkdtempSync,
  readdirSync,
  renameSync,
  rmSync,
  symlinkSync,
  writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import type { ExtensionAPI, ToolDefinition } from "@earendil-works/pi-coding-agent";
import type { Hooks, PluginInput, ToolContext } from "@opencode-ai/plugin";
import { cacheFilePath, loadCache } from "../core/cache.ts";
import {
  buildIndex,
  DEFAULT_LOCAL_SKILL_DIRS,
  PROJECT_SKILL_PLUGIN,
  scanLocalSkills,
} from "../core/index.ts";
import { SkillDiscoveryPlugin } from "../opencode/index.ts";
import { loadConfig } from "../pi/config.ts";
import skillDiscovery, { CWD_MARKER } from "../pi/index.ts";

const FIXTURE_SRC = join(import.meta.dir, "fixtures", "mini-marketplace-src");
/** Unbound port: fetch rejects fast → index degrades to bm25-only, no network. */
const DEAD_ENDPOINT = "http://127.0.0.1:1";

const tempDirs: string[] = [];

function makeTempDir(prefix: string): string {
  const dir = mkdtempSync(join(tmpdir(), prefix));
  tempDirs.push(dir);
  return dir;
}

function writeSkill(baseDir: string, relRoot: string, skillDir: string, content: string): string {
  const dir = join(baseDir, relRoot, skillDir);
  mkdirSync(dir, { recursive: true });
  const filePath = join(dir, "SKILL.md");
  writeFileSync(filePath, content, "utf8");
  return filePath;
}

function skillDoc(name: string | null, description: string, extra = ""): string {
  const lines = ["---"];
  if (name !== null) lines.push(`name: ${name}`);
  lines.push(`description: ${description}`);
  if (extra) lines.push(extra);
  lines.push("---", "", "# Body");
  return lines.join("\n");
}

let marketplaceRoot = "";

beforeAll(() => {
  marketplaceRoot = makeTempDir("local-skills-marketplace-");
  cpSync(FIXTURE_SRC, marketplaceRoot, { recursive: true });
  for (const entry of readdirSync(marketplaceRoot, { withFileTypes: true })) {
    if (!entry.isDirectory()) continue;
    const src = join(marketplaceRoot, entry.name, "skilldirs");
    if (existsSync(src)) renameSync(src, join(marketplaceRoot, entry.name, "skills"));
  }
});

afterAll(() => {
  for (const dir of tempDirs) {
    rmSync(dir, { recursive: true, force: true });
  }
});

// --- scanLocalSkills ------------------------------------------------------

describe("scanLocalSkills", () => {
  test("scans all four default local skill dirs with project metadata", () => {
    const project = makeTempDir("local-all-dirs-");
    const claudePath = writeSkill(
      project,
      ".claude/skills",
      "claude-one",
      skillDoc("claude-one", "Deploy Nintendo Switch firmware to microSD card."),
    );
    const piPath = writeSkill(
      project,
      ".pi/skills",
      "pi-one",
      skillDoc(null, "Inspect local pi extension diagnostics."),
    );
    const agentsPath = writeSkill(
      project,
      ".agents/skills",
      "agents-one",
      skillDoc("custom-agents-name", "Coordinate cross-agent release notes."),
    );
    const opencodePath = writeSkill(
      project,
      ".opencode/skills",
      "opencode-one",
      skillDoc("opencode-one", "Run OpenCode project-local linting workflow."),
    );

    const { entries, warnings } = scanLocalSkills(project);
    expect(warnings).toEqual([]);
    expect(entries.map((e) => e.id)).toEqual([
      "project:claude-one",
      "project:pi-one",
      "project:agents-one",
      "project:opencode-one",
    ]);

    const byId = new Map(entries.map((e) => [e.id, e]));
    expect(byId.get("project:claude-one")).toEqual({
      id: "project:claude-one",
      name: "claude-one",
      plugin: PROJECT_SKILL_PLUGIN,
      description: "Deploy Nintendo Switch firmware to microSD card.",
      path: claudePath,
      category: PROJECT_SKILL_PLUGIN,
      keywords: [],
    });
    // Fallback to directory basename when frontmatter omits `name`.
    expect(byId.get("project:pi-one")?.name).toBe("pi-one");
    expect(byId.get("project:pi-one")?.path).toBe(piPath);
    // Explicit frontmatter name is preserved while id uses skillDir.
    expect(byId.get("project:agents-one")?.name).toBe("custom-agents-name");
    expect(byId.get("project:agents-one")?.path).toBe(agentsPath);
    expect(byId.get("project:opencode-one")?.path).toBe(opencodePath);
  });

  test("returns empty results when no local skill dirs exist", () => {
    const empty = makeTempDir("local-empty-");
    expect(scanLocalSkills(empty)).toEqual({ entries: [], warnings: [] });
    expect(scanLocalSkills(join(empty, "does-not-exist"))).toEqual({ entries: [], warnings: [] });
  });

  test("applies frontmatter validation and compatibility filtering matching scanSkills", () => {
    const project = makeTempDir("local-frontmatter-");
    writeSkill(project, ".claude/skills", "valid", skillDoc("valid", "Valid local helper skill."));
    writeSkill(project, ".claude/skills", "no-fm", "# Just markdown, no frontmatter\n");
    writeSkill(
      project,
      ".claude/skills",
      "empty-desc",
      "---\nname: empty-desc\ndescription:   \n---\n",
    );
    writeSkill(
      project,
      ".claude/skills",
      "cc-only",
      skillDoc("cc-only", "Claude Code exclusive hook skill.", "compatibility: claude-code"),
    );

    const foreign = scanLocalSkills(project, "foreign");
    expect(foreign.entries.map((e) => e.id)).toEqual(["project:valid"]);
    expect(foreign.warnings.some((w) => w.startsWith("project:no-fm: no frontmatter"))).toBe(true);
    expect(
      foreign.warnings.some((w) => w.startsWith("project:empty-desc: missing description")),
    ).toBe(true);
    expect(foreign.warnings.some((w) => w.includes("cc-only"))).toBe(false);

    const claudeCode = scanLocalSkills(project, "claude-code");
    expect(claudeCode.entries.map((e) => e.id)).toEqual(["project:cc-only", "project:valid"]);
    expect(claudeCode.entries.find((e) => e.id === "project:cc-only")?.compatibility).toBe(
      "claude-code",
    );
  });

  test("follows symlinked skill directories and skips broken symlinks", () => {
    const project = makeTempDir("local-symlinks-");
    const external = makeTempDir("local-symlink-target-");
    const targetDir = join(external, "shared-skill");
    mkdirSync(targetDir, { recursive: true });
    writeFileSync(
      join(targetDir, "SKILL.md"),
      skillDoc("shared-skill", "Shared symlinked project workflow."),
      "utf8",
    );

    const skillsDir = join(project, ".claude", "skills");
    mkdirSync(skillsDir, { recursive: true });
    symlinkSync(targetDir, join(skillsDir, "linked-skill"));
    symlinkSync(join(external, "missing-target"), join(skillsDir, "broken-skill"));
    // Broken symlink as an entire skills root must also be skipped cleanly.
    mkdirSync(join(project, ".pi"), { recursive: true });
    symlinkSync(join(external, "missing-root"), join(project, ".pi", "skills"));

    const { entries, warnings } = scanLocalSkills(project);
    expect(warnings).toEqual([]);
    expect(entries.map((e) => e.id)).toEqual(["project:linked-skill"]);
    expect(entries[0]?.name).toBe("shared-skill");
  });

  test("deduplicates symlinked skill roots (.agents/skills -> ../.claude/skills) by realpath", () => {
    const project = makeTempDir("local-realpath-dedup-");
    writeSkill(project, ".claude/skills", "alpha", skillDoc("alpha", "Alpha local skill."));
    writeSkill(project, ".claude/skills", "bad-fm", "no frontmatter here");
    mkdirSync(join(project, ".agents"), { recursive: true });
    symlinkSync("../.claude/skills", join(project, ".agents", "skills"));

    const { entries, warnings } = scanLocalSkills(project);
    expect(entries.map((e) => e.id)).toEqual(["project:alpha"]);
    // Same physical SKILL.md via symlink must not emit duplicate warnings either.
    expect(warnings.filter((w) => w.startsWith("project:bad-fm:"))).toHaveLength(1);
  });

  test("same-name collision prefers earlier DEFAULT_LOCAL_SKILL_DIRS entry", () => {
    const project = makeTempDir("local-precedence-");
    const claudePath = writeSkill(
      project,
      ".claude/skills",
      "deploy",
      skillDoc("deploy", "Claude version of deploy."),
    );
    writeSkill(project, ".pi/skills", "deploy", skillDoc("deploy", "Pi version of deploy."));
    writeSkill(
      project,
      ".opencode/skills",
      "deploy",
      skillDoc("deploy", "OpenCode version of deploy."),
    );

    expect(DEFAULT_LOCAL_SKILL_DIRS).toEqual([
      ".claude/skills",
      ".pi/skills",
      ".agents/skills",
      ".opencode/skills",
    ]);
    const { entries } = scanLocalSkills(project);
    expect(entries).toHaveLength(1);
    expect(entries[0]?.path).toBe(claudePath);
    expect(entries[0]?.description).toBe("Claude version of deploy.");
  });

  test("walks upward to nearest .git directory, closest wins, stops at git root", () => {
    const outer = makeTempDir("local-git-walk-");
    // Unrelated skill above the git root must NOT be discovered.
    writeSkill(outer, ".claude/skills", "above-git", skillDoc("above-git", "Outside git root."));

    const repo = join(outer, "repo");
    const sub = join(repo, "packages", "app");
    mkdirSync(join(repo, ".git"), { recursive: true });
    mkdirSync(sub, { recursive: true });

    writeSkill(repo, ".claude/skills", "root-only", skillDoc("root-only", "Root-level skill."));
    writeSkill(repo, ".claude/skills", "shared", skillDoc("shared", "Root version of shared."));
    const subSharedPath = writeSkill(
      sub,
      ".pi/skills",
      "shared",
      skillDoc("shared", "Subpackage version of shared."),
    );
    writeSkill(sub, ".claude/skills", "sub-only", skillDoc("sub-only", "Subpackage-only skill."));

    const { entries } = scanLocalSkills(sub);
    expect(entries.map((e) => e.id)).toEqual([
      "project:sub-only",
      "project:shared",
      "project:root-only",
    ]);
    const shared = entries.find((e) => e.id === "project:shared");
    expect(shared?.path).toBe(subSharedPath);
    expect(shared?.description).toBe("Subpackage version of shared.");
  });

  test("walks upward to a worktree .git file and stops there", () => {
    const outer = makeTempDir("local-worktree-walk-");
    writeSkill(outer, ".claude/skills", "outside", skillDoc("outside", "Above worktree."));

    const worktree = join(outer, "wt");
    const nested = join(worktree, "src", "lib");
    mkdirSync(nested, { recursive: true });
    writeFileSync(join(worktree, ".git"), "gitdir: /somewhere/else/.git/worktrees/wt\n", "utf8");

    writeSkill(worktree, ".claude/skills", "wt-skill", skillDoc("wt-skill", "Worktree skill."));

    const { entries } = scanLocalSkills(nested);
    expect(entries.map((e) => e.id)).toEqual(["project:wt-skill"]);
  });

  test("non-git directory scans only itself and never parent directories", () => {
    const parent = makeTempDir("local-nongit-");
    const child = join(parent, "child");
    mkdirSync(child, { recursive: true });

    writeSkill(parent, ".claude/skills", "parent-skill", skillDoc("parent-skill", "Parent skill."));
    writeSkill(child, ".claude/skills", "child-skill", skillDoc("child-skill", "Child skill."));

    const { entries } = scanLocalSkills(child);
    expect(entries.map((e) => e.id)).toEqual(["project:child-skill"]);
  });
});

// --- buildIndex with projectRoot ------------------------------------------

describe("buildIndex with projectRoot", () => {
  test("indexes project-local skills alongside marketplace skills and returns them from search()", async () => {
    const project = makeTempDir("local-build-");
    const localPath = writeSkill(
      project,
      ".claude/skills",
      "vpad-dev-loop",
      skillDoc("vpad-dev-loop", "Build vpad sysmodule inside Docker and verify UDP telemetry."),
    );

    const index = await buildIndex({
      repoRoot: marketplaceRoot,
      projectRoot: project,
      embed: { disabled: true },
    });

    expect(index.entries.some((e) => e.id === "project:vpad-dev-loop")).toBe(true);
    expect(index.entries.some((e) => e.id === "alpha-plugin:normal-skill")).toBe(true);

    const results = await index.search("vpad sysmodule docker udp telemetry", 5);
    expect(results[0]?.id).toBe("project:vpad-dev-loop");
    expect(results[0]?.path).toBe(localPath);
  });

  test("keeps project-local skills even when plugins filters marketplace plugins", async () => {
    const project = makeTempDir("local-plugins-filter-");
    writeSkill(
      project,
      ".claude/skills",
      "switch-sd-ops",
      skillDoc("switch-sd-ops", "Stage and verify Nintendo Switch microSD card safely."),
    );

    const index = await buildIndex({
      repoRoot: marketplaceRoot,
      projectRoot: project,
      plugins: ["gamma-plugin"],
      embed: { disabled: true },
    });

    expect(index.entries.map((e) => e.id).sort()).toEqual([
      "gamma-plugin:folded-description",
      "gamma-plugin:quoted-description",
      "project:switch-sd-ops",
    ]);
  });

  test("deduplicates a local skill symlinked to a marketplace SKILL.md by canonical realpath", async () => {
    const project = makeTempDir("local-marketplace-dedup-");
    const skillsDir = join(project, ".claude", "skills");
    mkdirSync(skillsDir, { recursive: true });
    symlinkSync(
      join(marketplaceRoot, "alpha-plugin", "skills", "normal-skill"),
      join(skillsDir, "normal-skill-alias"),
    );
    writeSkill(
      project,
      ".claude/skills",
      "unique-local",
      skillDoc("unique-local", "Unique local."),
    );

    const index = await buildIndex({
      repoRoot: marketplaceRoot,
      projectRoot: project,
      embed: { disabled: true },
    });

    expect(index.entries.some((e) => e.id === "alpha-plugin:normal-skill")).toBe(true);
    expect(index.entries.some((e) => e.id === "project:normal-skill-alias")).toBe(false);
    expect(index.entries.some((e) => e.id === "project:unique-local")).toBe(true);
  });

  test("merges project-local vectors into the embedding cache without evicting prior marketplace vectors", async () => {
    const DIMS = 8;
    const receivedInputs: string[][] = [];
    const mockVector = (input: string): number[] => {
      let seed = input.length;
      for (let i = 0; i < input.length; i++) seed = (seed * 31 + input.charCodeAt(i)) >>> 0;
      return Array.from({ length: DIMS }, (_, j) => ((seed >> j) % 17) + 1);
    };
    const server = Bun.serve({
      port: 0,
      async fetch(req) {
        const body = (await req.json()) as { model: string; input: string[] };
        receivedInputs.push(body.input);
        return Response.json({ model: body.model, embeddings: body.input.map(mockVector) });
      },
    });
    const endpoint = `http://localhost:${server.port}`;

    try {
      const cacheDir = makeTempDir("local-embed-cache-");
      const project = makeTempDir("local-embed-project-");
      writeSkill(
        project,
        ".claude/skills",
        "local-vector-skill",
        skillDoc("local-vector-skill", "Custom local skill embedded alongside marketplace."),
      );
      const embed = { endpoint, model: "mock-embed", dimensions: DIMS };

      // 1. Populate cache with full marketplace (4 entries).
      await buildIndex({ repoRoot: marketplaceRoot, embed, cacheDir });
      const initialKeys = Object.keys(
        loadCache(cacheFilePath(marketplaceRoot, cacheDir))?.entries ?? {},
      ).sort();
      expect(initialKeys).toHaveLength(4);

      // 2. Build filtered marketplace + local skill: must embed only the local skill and preserve all 4 marketplace vectors.
      receivedInputs.length = 0;
      const withLocal = await buildIndex({
        repoRoot: marketplaceRoot,
        projectRoot: project,
        plugins: ["alpha-plugin"],
        embed,
        cacheDir,
      });
      expect(withLocal.mode).toBe("hybrid");
      const embeddedDocs = receivedInputs.flat().filter((t) => !t.endsWith("probe"));
      expect(embeddedDocs).toHaveLength(1);
      expect(embeddedDocs[0]).toContain("local-vector-skill");

      const afterLocalKeys = Object.keys(
        loadCache(cacheFilePath(marketplaceRoot, cacheDir))?.entries ?? {},
      ).sort();
      expect(afterLocalKeys).toHaveLength(5);
      for (const key of initialKeys) {
        expect(afterLocalKeys).toContain(key);
      }

      // 3. Subsequent full marketplace build hits cache for all 4 marketplace skills (zero re-embeds).
      receivedInputs.length = 0;
      const fullAgain = await buildIndex({ repoRoot: marketplaceRoot, embed, cacheDir });
      expect(fullAgain.mode).toBe("hybrid");
      expect(receivedInputs.flat().filter((t) => !t.endsWith("probe"))).toEqual([]);
    } finally {
      server.stop(true);
    }
  });
});

// --- pi binding -----------------------------------------------------------

describe("pi binding — project-local skills", () => {
  function createMockPi() {
    const tools: ToolDefinition[] = [];
    const handlers = new Map<string, Array<(event: unknown, ctx: unknown) => unknown>>();
    const mock = {
      registerTool(tool: ToolDefinition) {
        tools.push(tool);
      },
      on(event: string, handler: (event: unknown, ctx: unknown) => unknown) {
        const list = handlers.get(event) ?? [];
        list.push(handler);
        handlers.set(event, list);
      },
      async exec() {
        return { stdout: "", stderr: "", code: 0, killed: false };
      },
      sendMessage() {},
    };
    return { pi: mock as unknown as ExtensionAPI, tools, handlers };
  }

  async function emit(
    handlers: Map<string, Array<(event: unknown, ctx: unknown) => unknown>>,
    eventName: string,
    event: unknown,
    ctx: unknown,
  ): Promise<unknown> {
    let lastResult: unknown;
    for (const handler of handlers.get(eventName) ?? []) {
      const result = await handler(event, ctx);
      if (result !== undefined) lastResult = result;
    }
    return lastResult;
  }

  function makePiProject(pins: string[] = []): {
    project: string;
    skillDir: string;
    skillPath: string;
  } {
    const project = makeTempDir("pi-local-project-");
    mkdirSync(join(project, ".git"), { recursive: true });
    mkdirSync(join(project, ".pi"), { recursive: true });
    writeFileSync(
      join(project, ".pi", "skill-discovery.json"),
      JSON.stringify({
        repoRoot: marketplaceRoot,
        endpoint: DEAD_ENDPOINT,
        k: 5,
        pins,
        plugins: [],
        push: true,
        sessionNudges: false,
      }),
      "utf8",
    );
    const skillPath = writeSkill(
      project,
      ".claude/skills",
      "totk-bench-run",
      skillDoc("totk-bench-run", "Run repeatable Tears of the Kingdom benchmarks with telemetry."),
    );
    const skillDir = join(project, ".claude", "skills", "totk-bench-run");
    mkdirSync(join(skillDir, "scripts"), { recursive: true });
    writeFileSync(join(skillDir, "scripts", "run-bench.sh"), "#!/bin/sh\necho ok\n", "utf8");
    return { project, skillDir, skillPath };
  }

  const makeCtx = (cwd: string) => ({
    cwd,
    sessionManager: {
      getSessionId: () => "01a08aa2-cd0e-7a31-9f4c-1b2d3e4f5a6b",
      getSessionFile: () => "/sessions/local.jsonl",
      getEntries: () => [],
      getBranch: () => [],
    },
  });

  test("loadConfig reads <cwd>/.pi/skill-discovery.json when cwd is supplied", () => {
    const dir = makeTempDir("pi-config-cwd-");
    mkdirSync(join(dir, ".pi"), { recursive: true });
    writeFileSync(
      join(dir, ".pi", "skill-discovery.json"),
      JSON.stringify({ k: 9, pins: ["project:custom-skill"] }),
      "utf8",
    );
    const { config, warnings } = loadConfig({
      defaultRepoRoot: "/repo",
      cwd: dir,
      globalPath: join(dir, "absent-global.json"),
    });
    expect(warnings).toEqual([]);
    expect(config.k).toBe(9);
    expect(config.pins).toEqual(["project:custom-skill"]);
  });

  test("before_agent_start push injection, pins, and search_skills surface project-local skills", async () => {
    const { project, skillPath } = makePiProject(["project:totk-bench-run"]);
    const { pi, tools, handlers } = createMockPi();
    await skillDiscovery(pi);
    const ctx = makeCtx(project);

    await emit(handlers, "session_start", { type: "session_start", reason: "startup" }, ctx);

    // 1. Push injection with pinned project-local skill (even on an unrelated prompt).
    const before = (await emit(
      handlers,
      "before_agent_start",
      {
        type: "before_agent_start",
        prompt: "render architecture diagrams",
        systemPrompt: `You are pi.\n${CWD_MARKER} ${project}\n`,
      },
      ctx,
    )) as { systemPrompt: string } | undefined;
    expect(before?.systemPrompt).toContain("<name>project:totk-bench-run</name>");
    expect(before?.systemPrompt).toContain(`<location>${skillPath}</location>`);

    // 2. search_skills pull tool finds the project-local skill.
    const tool = tools.find((t) => t.name === "search_skills");
    expect(tool).toBeDefined();
    const searchResult = await (
      tool as unknown as {
        execute: (
          id: string,
          params: { query: string; k?: number },
          signal: undefined,
          onUpdate: undefined,
          c: typeof ctx,
        ) => Promise<{ content: Array<{ type: string; text: string }> }>;
      }
    ).execute(
      "call-1",
      { query: "Tears of the Kingdom benchmarks telemetry" },
      undefined,
      undefined,
      ctx,
    );
    expect(searchResult.content[0]?.text).toContain("project:totk-bench-run");
    expect(searchResult.content[0]?.text).toContain(`read: ${skillPath}`);
  });

  test("tool_call resolves ${CLAUDE_SKILL_DIR} via indexedDirs fallback for a project-local skill", async () => {
    const { project, skillDir } = makePiProject();
    const { pi, handlers } = createMockPi();
    await skillDiscovery(pi);
    const ctx = makeCtx(project);

    // No read of SKILL.md first — relies on indexedDirs fallback.
    const command = 'bash "${CLAUDE_SKILL_DIR}/scripts/run-bench.sh"';
    const bashEvent = { type: "tool_call", toolCallId: "t1", toolName: "bash", input: { command } };
    const result = await emit(handlers, "tool_call", bashEvent, ctx);
    expect(result).toBeUndefined();
    expect(bashEvent.input.command.split("\n")[0]).toContain(`CLAUDE_SKILL_DIR='${skillDir}'`);

    // Changing ctx.cwd refreshes indexedDirs cleanly for another project.
    const other = makeTempDir("pi-local-other-");
    writeSkill(
      other,
      ".claude/skills",
      "other-local",
      skillDoc("other-local", "Other local skill."),
    );
    const otherSkillDir = join(other, ".claude", "skills", "other-local");
    mkdirSync(join(otherSkillDir, "scripts"), { recursive: true });
    writeFileSync(join(otherSkillDir, "scripts", "other-only.sh"), "#!/bin/sh\n", "utf8");

    const otherCmd = 'bash "${CLAUDE_SKILL_DIR}/scripts/other-only.sh"';
    const otherBash = {
      type: "tool_call",
      toolCallId: "t2",
      toolName: "bash",
      input: { command: otherCmd },
    };
    const otherRes = await emit(handlers, "tool_call", otherBash, makeCtx(other));
    expect(otherRes).toBeUndefined();
    expect(otherBash.input.command.split("\n")[0]).toContain(`CLAUDE_SKILL_DIR='${otherSkillDir}'`);
  });
});

// --- opencode binding -----------------------------------------------------

describe("opencode binding — project-local skills", () => {
  type SystemTransformInput = Parameters<
    NonNullable<Hooks["experimental.chat.system.transform"]>
  >[0];
  type Model = SystemTransformInput["model"];
  type MessagesOutput = Parameters<NonNullable<Hooks["experimental.chat.messages.transform"]>>[1];
  type Part = MessagesOutput["messages"][number]["parts"][number];

  const STUB_MODEL = { modelID: "stub", providerID: "stub" } as unknown as Model;
  const STUB_TOOL_CONTEXT = {
    sessionID: "ses_local",
    messageID: "msg_local",
    agent: "stub",
  } as unknown as ToolContext;

  function makeOpencodeProject() {
    const project = makeTempDir("oc-local-project-");
    mkdirSync(join(project, ".git"), { recursive: true });
    const skillPath = writeSkill(
      project,
      ".claude/skills",
      "firmware-flash",
      skillDoc("firmware-flash", "Flash ESP32-S3 RCM injector firmware over USB serial."),
    );
    const skillDir = join(project, ".claude", "skills", "firmware-flash");
    mkdirSync(join(skillDir, "scripts"), { recursive: true });
    writeFileSync(join(skillDir, "scripts", "flash-dongle.sh"), "#!/bin/sh\n", "utf8");
    return { project, skillDir, skillPath };
  }

  function makeHooks(project: string, options?: Record<string, unknown>): Promise<Hooks> {
    const input = {
      serverUrl: new URL(DEAD_ENDPOINT),
      directory: project,
      worktree: project,
    } as unknown as PluginInput;
    return SkillDiscoveryPlugin(input, {
      repoRoot: marketplaceRoot,
      endpoint: DEAD_ENDPOINT,
      sessionNudges: false,
      ...options,
    });
  }

  test("search_skills returns project-local skills under input.directory", async () => {
    const { project, skillPath } = makeOpencodeProject();
    const hooks = await makeHooks(project);

    const result = await hooks.tool?.search_skills?.execute(
      { query: "flash ESP32-S3 RCM injector firmware" },
      STUB_TOOL_CONTEXT,
    );
    expect(result).toContain("project:firmware-flash");
    expect(result).toContain(`read: ${skillPath}`);
  });

  test("experimental.chat.system.transform injects ranked and pinned project-local skills", async () => {
    const { project, skillPath } = makeOpencodeProject();
    const hooks = await makeHooks(project, { pins: ["project:firmware-flash"] });

    await hooks["experimental.chat.messages.transform"]?.(
      {},
      {
        messages: [
          {
            info: { role: "user" },
            parts: [{ type: "text", text: "flash ESP32-S3 RCM injector" } as unknown as Part],
          },
        ] as MessagesOutput["messages"],
      },
    );

    const system = ["header"];
    await hooks["experimental.chat.system.transform"]?.({ model: STUB_MODEL }, { system });
    const block = system[system.length - 1] ?? "";
    expect(block).toContain("<name>project:firmware-flash</name>");
    expect(block).toContain(`<location>${skillPath}</location>`);
    // Pinned + top ranked hit must be deduped to a single entry.
    expect(block.split("<name>project:firmware-flash</name>")).toHaveLength(2);
  });

  test("tool.execute.before resolves ${CLAUDE_SKILL_DIR} via indexedDirs fallback for a project-local skill", async () => {
    const { project, skillDir } = makeOpencodeProject();
    const hooks = await makeHooks(project);

    const command = 'bash "${CLAUDE_SKILL_DIR}/scripts/flash-dongle.sh"';
    const args = { command };
    await hooks["tool.execute.before"]?.(
      { tool: "bash", sessionID: "ses_local_env", callID: "call_local" },
      { args },
    );
    expect(args.command.split("\n")[0]).toContain(`CLAUDE_SKILL_DIR='${resolve(skillDir)}'`);
  });
});
