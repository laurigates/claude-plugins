/**
 * Marketplace and project-local skill scanner (DESIGN §2.3).
 *
 * Marketplace-first, not a bare repo glob: `.claude-plugin/marketplace.json`
 * is the discovery root for marketplace skills, so a stray non-plugin skills
 * dir cannot leak in. Project-local skills are scanned separately from the
 * active project directory up to its nearest git root via `scanLocalSkills()`.
 */

import { type Dirent, existsSync, readdirSync, readFileSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { dirname, join, resolve } from "node:path";
import { realpathOrResolve } from "./claude-env.ts";
import { parseFrontmatter } from "./frontmatter.ts";
import type { SkillEntry } from "./types.ts";

/** Synthetic plugin/category name for project-local skills discovered outside the marketplace. */
export const PROJECT_SKILL_PLUGIN = "project";

/** Default project-relative skill roots scanned by `scanLocalSkills`, in precedence order. */
export const DEFAULT_LOCAL_SKILL_DIRS = [
  ".claude/skills",
  ".pi/skills",
  ".agents/skills",
  ".opencode/skills",
] as const;

interface MarketplacePlugin {
  name: string;
  source: string;
  description: string;
  version: string;
  keywords: string[];
  category: string;
}

interface Marketplace {
  plugins: MarketplacePlugin[];
}

/** Suffix of the warning an unknown `plugins` name produces (bindings surface these). */
export const UNKNOWN_PLUGIN_WARNING_SUFFIX = "is not in the marketplace — ignored";

/** True for the warnings a binding should show: a `plugins` name the marketplace lacks. */
export function isUnknownPluginWarning(warning: string): boolean {
  return warning.endsWith(UNKNOWN_PLUGIN_WARNING_SUFFIX);
}

export interface ScanResult {
  entries: SkillEntry[];
  warnings: string[];
}

/**
 * Scan the marketplace checkout into SkillEntry[].
 *
 * - `name` falls back to the skill directory basename (both harnesses' own
 *   fallback/keying rule).
 * - Entries with an absent/empty `description` are dropped with a warning
 *   (mirrors pi, which silently drops description-less skills, and OpenCode,
 *   which delists them).
 * - Compatibility filter: when target === "foreign" (default), drop entries
 *   whose `compatibility` contains "claude-code". Substring match, not
 *   equality — the observed corpus is uniformly the bare string, but a future
 *   list syntax must not silently defeat the filter. Neither harness enforces
 *   the field itself, so the core is the only place this judgment executes.
 * - Plugin filter: a non-empty `plugins` keeps only those marketplace
 *   plugins. A name the marketplace does not list warns and is ignored, so a
 *   typo in the config degrades to "that plugin is missing" rather than a
 *   crash.
 */
function parseSkillFile(
  skillPath: string,
  skillDir: string,
  plugin: string,
  category: string,
  keywords: string[],
  target: "foreign" | "claude-code",
  warnings: string[],
): SkillEntry | null {
  const id = `${plugin}:${skillDir}`;
  let content: string;
  try {
    content = readFileSync(skillPath, "utf8");
  } catch (err) {
    const message = err instanceof Error ? err.message : String(err);
    warnings.push(`${id}: unreadable SKILL.md — dropped (${message})`);
    return null;
  }
  const frontmatter = parseFrontmatter(content);
  if (frontmatter === null) {
    warnings.push(`${id}: no frontmatter — dropped (description required)`);
    return null;
  }
  const description = frontmatter.description ?? "";
  if (description.trim().length === 0) {
    warnings.push(`${id}: missing description — dropped`);
    return null;
  }
  const compatibility = frontmatter.compatibility;
  if (
    target === "foreign" &&
    compatibility !== undefined &&
    compatibility.includes("claude-code")
  ) {
    return null;
  }
  const name = (frontmatter.name ?? "").trim() || skillDir;
  const entry: SkillEntry = {
    id,
    name,
    plugin,
    description,
    path: skillPath,
    category,
    keywords,
  };
  if (compatibility !== undefined) entry.compatibility = compatibility;
  return entry;
}

/**
 * Walk upward from `resolve(projectRoot)` up to and including the nearest
 * ancestor containing `.git` (directory or worktree file). Stops before
 * `homedir()` when walking upward; if no `.git` is found before `$HOME` or
 * the filesystem root, scans only `[resolve(projectRoot)]`.
 */
function discoverProjectRoots(projectRoot: string): string[] {
  const start = resolve(projectRoot);
  const home = resolve(homedir());
  const chain: string[] = [];
  let dir = start;
  while (true) {
    chain.push(dir);
    if (existsSync(join(dir, ".git"))) {
      return chain;
    }
    const parent = dirname(dir);
    if (dir === home || parent === dir || parent === home) {
      return [start];
    }
    dir = parent;
  }
}

function readSkillDirNames(skillsDir: string): string[] {
  let dirEntries: Dirent[];
  try {
    dirEntries = readdirSync(skillsDir, { withFileTypes: true });
  } catch {
    return [];
  }
  const names: string[] = [];
  for (const dirent of dirEntries) {
    if (dirent.isDirectory()) {
      names.push(dirent.name);
    } else if (dirent.isSymbolicLink()) {
      try {
        if (statSync(join(skillsDir, dirent.name)).isDirectory()) {
          names.push(dirent.name);
        }
      } catch {
        // Broken symlink — skip silently.
      }
    }
  }
  return names.sort();
}

export function scanSkills(
  repoRoot: string,
  target: "foreign" | "claude-code" = "foreign",
  plugins?: string[],
): ScanResult {
  const marketplacePath = join(repoRoot, ".claude-plugin", "marketplace.json");
  const marketplace = JSON.parse(readFileSync(marketplacePath, "utf8")) as Marketplace;

  const entries: SkillEntry[] = [];
  const warnings: string[] = [];

  const selected = plugins && plugins.length > 0 ? new Set(plugins) : null;
  if (selected) {
    const known = new Set(marketplace.plugins.map((plugin) => plugin.name));
    for (const name of selected) {
      if (!known.has(name)) warnings.push(`plugin "${name}" ${UNKNOWN_PLUGIN_WARNING_SUFFIX}`);
    }
  }

  for (const plugin of marketplace.plugins) {
    if (selected && !selected.has(plugin.name)) continue;
    const skillsDir = join(repoRoot, plugin.source, "skills");
    if (!existsSync(skillsDir)) continue;
    const skillDirs = readdirSync(skillsDir, { withFileTypes: true })
      .filter((d) => d.isDirectory())
      .map((d) => d.name)
      .sort();
    for (const skillDir of skillDirs) {
      const skillPath = join(skillsDir, skillDir, "SKILL.md");
      if (!existsSync(skillPath)) continue;
      const entry = parseSkillFile(
        skillPath,
        skillDir,
        plugin.name,
        plugin.category,
        plugin.keywords,
        target,
        warnings,
      );
      if (entry !== null) entries.push(entry);
    }
  }
  return { entries, warnings };
}

/**
 * Scan project-local skill directories (`.claude/skills`, `.pi/skills`,
 * `.agents/skills`, `.opencode/skills` by default) from `projectRoot` up to
 * the nearest `.git` root. Closest directory and earliest `localSkillDirs`
 * entry win on `project:<skillDir>` collisions; symlinked directories and
 * symlinks pointing to the same physical `SKILL.md` are deduplicated via
 * canonical realpath.
 */
export function scanLocalSkills(
  projectRoot: string,
  target: "foreign" | "claude-code" = "foreign",
  localSkillDirs: readonly string[] = DEFAULT_LOCAL_SKILL_DIRS,
): ScanResult {
  const entries: SkillEntry[] = [];
  const warnings: string[] = [];
  const seenPaths = new Set<string>();
  const seenIds = new Set<string>();

  for (const root of discoverProjectRoots(projectRoot)) {
    for (const relDir of localSkillDirs) {
      const skillsDir = join(root, relDir);
      if (!existsSync(skillsDir)) continue;
      for (const skillDir of readSkillDirNames(skillsDir)) {
        const skillPath = join(skillsDir, skillDir, "SKILL.md");
        if (!existsSync(skillPath)) continue;
        const canonicalPath = realpathOrResolve(skillPath);
        if (seenPaths.has(canonicalPath)) continue;
        seenPaths.add(canonicalPath);

        const id = `${PROJECT_SKILL_PLUGIN}:${skillDir}`;
        if (seenIds.has(id)) continue;

        const entry = parseSkillFile(
          skillPath,
          skillDir,
          PROJECT_SKILL_PLUGIN,
          PROJECT_SKILL_PLUGIN,
          [],
          target,
          warnings,
        );
        if (entry === null) continue;
        seenIds.add(id);
        entries.push(entry);
      }
    }
  }
  return { entries, warnings };
}

/**
 * BM25/embedding document text per entry: name + description. Plugin
 * keywords/category stay out of the scored text (they exist as filters, and
 * stuffing them in would let category words outrank intent words in short
 * descriptions).
 */
export function documentText(entry: SkillEntry): string {
  return `${entry.name} ${entry.description}`;
}
