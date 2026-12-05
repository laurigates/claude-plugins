/**
 * `pi/status.ts` (the `pi-adapter-status` recipe): the per-directory answer to
 * "did my skill scoping actually land?".
 *
 * The script is spawned as its own process, exactly as the recipe runs it, so
 * the assertions cover argument parsing, the config precedence the binding
 * uses, and the printed contract. Every case points `PI_SKILL_DISCOVERY` at a
 * temp file and the config's `endpoint` at the module-wide unbound port, so no
 * case reads the developer's real config or touches the network.
 */

import { afterAll, describe, expect, test } from "bun:test";
import { mkdirSync, mkdtempSync, rmSync, writeFileSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";

const STATUS_SCRIPT = join(import.meta.dir, "..", "pi", "status.ts");
/** Unbound port: fetch rejects fast, so every case indexes BM25-only. */
const DEAD_ENDPOINT = "http://127.0.0.1:1";

const tempDirs: string[] = [];

function makeTempDir(prefix: string): string {
  const dir = mkdtempSync(join(tmpdir(), prefix));
  tempDirs.push(dir);
  return dir;
}

afterAll(() => {
  for (const dir of tempDirs) rmSync(dir, { recursive: true, force: true });
});

/**
 * A throwaway marketplace, so no case depends on the shipped fixture's layout
 * or on how many skills this repo has today: `plugins` maps a plugin name to
 * its `{skill-dir: description}` map.
 */
function makeMarketplace(plugins: Record<string, Record<string, string>>): string {
  const root = makeTempDir("pi-status-marketplace-");
  mkdirSync(join(root, ".claude-plugin"), { recursive: true });
  writeFileSync(
    join(root, ".claude-plugin", "marketplace.json"),
    JSON.stringify({
      name: "status-marketplace",
      plugins: Object.keys(plugins).map((name) => ({
        name,
        source: `./${name}`,
        description: `${name} test plugin`,
        version: "1.0.0",
      })),
    }),
    "utf8",
  );
  for (const [plugin, skills] of Object.entries(plugins)) {
    for (const [skillDir, description] of Object.entries(skills)) {
      const dir = join(root, plugin, "skills", skillDir);
      mkdirSync(dir, { recursive: true });
      writeFileSync(
        join(dir, "SKILL.md"),
        `---\nname: ${skillDir}\ndescription: ${description}\n---\n\n# ${skillDir}\n`,
        "utf8",
      );
    }
  }
  return root;
}

/** A project dir, optionally with its own `.pi/skill-discovery.json`. */
function makeProject(
  config?: Record<string, unknown>,
  skills: Record<string, string> = {},
): string {
  const dir = makeTempDir("pi-status-project-");
  if (config !== undefined) {
    mkdirSync(join(dir, ".pi"), { recursive: true });
    writeFileSync(join(dir, ".pi", "skill-discovery.json"), JSON.stringify(config), "utf8");
  }
  for (const [name, description] of Object.entries(skills)) {
    const skillDir = join(dir, ".claude", "skills", name);
    mkdirSync(skillDir, { recursive: true });
    writeFileSync(
      join(skillDir, "SKILL.md"),
      `---\nname: ${name}\ndescription: ${description}\n---\n\n# ${name}\n`,
      "utf8",
    );
  }
  return dir;
}

/** A global config file pointing at a marketplace root. */
function makeGlobalConfig(marketplace: string, config: Record<string, unknown>): string {
  const dir = makeTempDir("pi-status-global-");
  const path = join(dir, "skill-discovery.json");
  writeFileSync(
    path,
    JSON.stringify({ repoRoot: marketplace, endpoint: DEAD_ENDPOINT, ...config }),
    "utf8",
  );
  return path;
}

function run(
  dir: string,
  opts: { global: string; args?: string[] },
): { code: number; out: string; err: string } {
  const proc = Bun.spawnSync([process.execPath, STATUS_SCRIPT, dir, ...(opts.args ?? [])], {
    env: { ...process.env, PI_SKILL_DISCOVERY: opts.global },
    stdout: "pipe",
    stderr: "pipe",
  });
  return { code: proc.exitCode ?? -1, out: proc.stdout.toString(), err: proc.stderr.toString() };
}

/** `KEY=value` lookup over the machine-readable lines. */
function field(out: string, key: string): string | undefined {
  return out
    .split("\n")
    .find((line) => line.startsWith(`${key}=`))
    ?.slice(key.length + 1);
}

const TWO_PLUGINS = {
  "alpha-plugin": { "alpha-skill": "Commit staged changes with a conventional message." },
  "beta-plugin": { "beta-skill": "Inspect JSON payloads and extract nested fields." },
};

describe("pi-adapter-status", () => {
  test("filtered scope: reports the resolved plugins, mode and project-local skills", () => {
    const project = makeProject(undefined, {
      "totk-scan": "Scan a TotK main.elf for build-id offsets before patching.",
    });
    const global = makeGlobalConfig(makeMarketplace(TWO_PLUGINS), {
      plugins: ["alpha-plugin"],
    });
    const { code, out } = run(project, { global });

    expect(code).toBe(0);
    expect(field(out, "SKILL_SCOPE")).toBe("filtered");
    expect(field(out, "PLUGINS")).toBe("alpha-plugin");
    expect(field(out, "MODE")).toBe("bm25-only");
    expect(field(out, "MARKETPLACE")).toBe("1");
    expect(field(out, "INDEXED")).toBe("2");
    expect(field(out, "PROJECT_SKILLS")).toBe("project:totk-scan");
    expect(field(out, "CONFIG_PROJECT")).toContain("missing");
  });

  test("no scope set: SKILL_SCOPE=all and every marketplace plugin is indexed", () => {
    const marketplace = makeMarketplace(TWO_PLUGINS);
    const project = makeProject();
    const global = makeGlobalConfig(marketplace, {});
    const { code, out } = run(project, { global });

    expect(code).toBe(0);
    expect(field(out, "SKILL_SCOPE")).toBe("all");
    expect(field(out, "PLUGINS")).toBe("all");
    expect(field(out, "PROJECT_SKILLS")).toBe("-");
    expect(field(out, "MARKETPLACE")).toBe("2");
    expect(field(out, "REPO_ROOT")).toBe(marketplace);
  });

  test("a project config overrides the global one key by key", () => {
    const project = makeProject({ plugins: ["beta-plugin"] });
    const global = makeGlobalConfig(makeMarketplace(TWO_PLUGINS), {
      plugins: ["alpha-plugin"],
    });
    const { out } = run(project, { global });

    expect(field(out, "PLUGINS")).toBe("beta-plugin");
    expect(field(out, "CONFIG_PROJECT")).toContain("present");
    expect(field(out, "MARKETPLACE")).toBe("1");
  });

  test("--search ranks the project-local skill first for its own subject", () => {
    const project = makeProject(undefined, {
      "totk-scan": "Scan a TotK main.elf for build-id offsets before patching.",
    });
    const global = makeGlobalConfig(makeMarketplace(TWO_PLUGINS), {});
    // Two lexically distinct docs match, so --k is observable: the project
    // skill outranks the generic marketplace one, and the third entry (which
    // shares no term) is dropped by BM25's zero-score filter rather than ranked.
    // The query is positional (a space-containing single argument), which is the
    // shape the recipe forwards.
    const { out } = run(project, {
      global,
      args: ["scan main.elf build-id offsets, inspect JSON payloads", "--k", "2"],
    });

    expect(field(out, "QUERY")).toBe("scan main.elf build-id offsets, inspect JSON payloads");
    expect(out).toContain("HIT[1]=project:totk-scan ");
    expect(out).toContain("HIT[2]=beta-plugin:beta-skill ");
    expect(out).not.toContain("HIT[3]=");
  });

  test("a config typo is surfaced on stderr with the session's prefix", () => {
    const project = makeProject({ nonsense: true });
    const global = makeGlobalConfig(makeMarketplace(TWO_PLUGINS), {});
    const { code, err } = run(project, { global });

    expect(code).toBe(0); // fail-safe: a bad key never fails the check
    expect(err).toContain("skill-discovery: ");
    expect(err).toContain('unknown key "nonsense"');
  });

  test("a degraded index is reported, not failed", () => {
    const project = makeProject();
    const global = makeGlobalConfig(makeMarketplace(TWO_PLUGINS), {});
    const { code, err } = run(project, { global });

    expect(code).toBe(0);
    expect(err).toContain("ranking on BM25 only");
  });

  test("a missing directory exits 2 with the path in the message", () => {
    const missing = join(makeTempDir("pi-status-missing-"), "nope");
    const global = makeGlobalConfig(makeMarketplace(TWO_PLUGINS), {});
    const { code, err } = run(missing, { global });

    expect(code).toBe(2);
    expect(err).toContain("no such directory");
    expect(err).toContain("nope");
  });

  test("an unknown flag exits 2 instead of silently indexing the default dir", () => {
    const project = makeProject();
    const global = makeGlobalConfig(makeMarketplace(TWO_PLUGINS), {});
    const { code, err } = run(project, { global, args: ["--seach", "typo"] });

    expect(code).toBe(2);
    expect(err).toContain('unknown flag "--seach"');
  });

  test("more than [dir] [query] exits 2 instead of dropping arguments", () => {
    const project = makeProject();
    const global = makeGlobalConfig(makeMarketplace(TWO_PLUGINS), {});
    const { code, err } = run(project, { global, args: ["some", "extra", "words"] });

    expect(code).toBe(2);
    expect(err).toContain("expected at most [dir] [query]");
  });

  test("an empty query argument prints the report and no SEARCH section", () => {
    const project = makeProject();
    const global = makeGlobalConfig(makeMarketplace(TWO_PLUGINS), {});
    const { code, out } = run(project, { global, args: [""] });

    expect(code).toBe(0);
    expect(out).not.toContain("=== SEARCH ===");
  });
});
