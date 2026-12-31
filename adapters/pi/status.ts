/**
 * pi-adapter-status — report what the ADR-0022 skill-discovery adapter
 * resolves for one directory (issue: skill scoping is otherwise unverifiable).
 *
 * It mirrors `pi/index.ts`'s first `before_agent_start` exactly — `loadConfig`
 * then `buildIndex` with the same arguments — so the numbers printed are the
 * ones a real session in that directory would use. Read-only: one process, no
 * pi session, no model call, no writes beyond the shared embedding cache.
 *
 * Informational, like `pi-adapter-check`: a degraded (BM25-only) index is
 * reported rather than failed, so the recipe still exits 0 inside `setup-pi`
 * pipelines. Exit 2 only for a directory argument that does not exist.
 *
 * Usage:
 *   bun pi/status.ts [dir] [query] [--k <n>]
 *
 * Positional, not `--search`: `just` loses the internal spaces of a multi-word
 * value once it lands in a variadic parameter, so the recipe forwards two
 * positional arguments (`dir`, `query`) and the shell's own quoting survives.
 * `--k` stays a flag for direct use; the recipe always ranks at the config's k.
 *
 * `PI_SKILL_DISCOVERY` overrides the global config path, the same variable
 * `just setup-pi` uses to target a config file, so `pi-adapter-status` and the
 * setup agree on which file is in play.
 */

import { existsSync } from "node:fs";
import { homedir } from "node:os";
import { join, resolve } from "node:path";
import { buildIndex, type SkillEntry } from "../core/index.ts";
import { CONFIG_FILE_NAME, loadConfig, PI_CONFIG_DIR } from "./config.ts";

/** adapters/pi → the marketplace checkout (same derivation as pi/index.ts). */
const DEFAULT_REPO_ROOT = resolve(import.meta.dir, "..", "..");

interface Args {
  dir: string;
  query: string | null;
  k: number | null;
}

function parseArgs(argv: string[]): Args {
  const positional: string[] = [];
  let k: number | null = null;
  for (let i = 0; i < argv.length; i += 1) {
    const arg = argv[i] as string;
    if (arg === "--k") {
      const value = argv[i + 1];
      if (value === undefined) fail("--k needs a number");
      const parsed = Number.parseInt(value as string, 10);
      if (!Number.isInteger(parsed) || parsed < 1)
        fail(`--k expects an integer >= 1, got "${value}"`);
      k = parsed;
      i += 1;
    } else if (arg.startsWith("-") && arg !== "-") {
      fail(`unknown flag "${arg}"`);
    } else {
      positional.push(arg);
    }
  }
  if (positional.length > 2) {
    fail(
      `expected at most [dir] [query], got ${positional.length} arguments: ${positional.join(" ")}`,
    );
  }
  const [dir = ".", query] = positional;
  return { dir, query: query !== undefined && query.length > 0 ? query : null, k };
}

function fail(message: string): never {
  console.error(`pi-adapter-status: ${message}`);
  process.exit(2);
}

/** One `KEY=value` line — the machine-readable shape the other checks use. */
function line(key: string, value: string | number): void {
  console.log(`${key}=${value}`);
}

const args = parseArgs(process.argv.slice(2));
const projectRoot = resolve(args.dir);
if (!existsSync(projectRoot)) fail(`no such directory: ${projectRoot}`);

const globalPath =
  process.env.PI_SKILL_DISCOVERY ?? join(homedir(), PI_CONFIG_DIR, "agent", CONFIG_FILE_NAME);
const projectPath = join(projectRoot, PI_CONFIG_DIR, CONFIG_FILE_NAME);

const { config, warnings } = loadConfig({
  defaultRepoRoot: DEFAULT_REPO_ROOT,
  cwd: projectRoot,
  globalPath,
  projectPath,
});

console.log("=== PI ADAPTER STATUS ===");
line("DIR", projectRoot);
line("REPO_ROOT", config.repoRoot);
line("CONFIG_GLOBAL", `${globalPath} ${existsSync(globalPath) ? "present" : "missing"}`);
line("CONFIG_PROJECT", `${projectPath} ${existsSync(projectPath) ? "present" : "missing"}`);
line("SKILL_SCOPE", config.plugins.length > 0 ? "filtered" : "all");
line("PLUGINS", config.plugins.length > 0 ? config.plugins.join(",") : "all");
line("K", config.k);
line("PINS", config.pins.length > 0 ? config.pins.join(",") : "-");

const index = await buildIndex({
  repoRoot: config.repoRoot,
  projectRoot,
  plugins: config.plugins,
  embed: { endpoint: config.endpoint, model: config.model },
});

const entries: readonly SkillEntry[] = index.entries;
const projectSkills = entries.filter((entry) => entry.id.startsWith("project:"));

line("MODE", index.mode);
line("VECTORS", index.vectorSource ?? "-");
line("INDEXED", entries.length);
line("MARKETPLACE", entries.length - projectSkills.length);
line(
  "PROJECT_SKILLS",
  projectSkills.length > 0 ? projectSkills.map((entry) => entry.id).join(",") : "-",
);

// Config and scan warnings are the binding's stderr channel, prefixed the same
// way, so a typo'd key is visible here and not only inside a live session.
for (const warning of [...warnings, ...index.warnings])
  console.error(`skill-discovery: ${warning}`);
if (index.mode === "bm25-only") {
  console.error(`skill-discovery: ranking on BM25 only (no embeddings from ${config.endpoint})`);
}

if (args.query !== null) {
  const k = args.k ?? config.k;
  const hits = await index.search(args.query, k);
  console.log("=== SEARCH ===");
  line("QUERY", args.query);
  if (hits.length === 0) {
    line("HITS", 0);
  } else {
    hits.forEach((hit, i) => {
      console.log(`HIT[${i + 1}]=${hit.id} score=${hit.score.toFixed(4)} ${hit.path}`);
    });
  }
}

// A BM25-only index still answers questions, so the exit status stays 0 for
// every state the adapter itself tolerates.
