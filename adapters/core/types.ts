/**
 * Shared types for the skill-discovery core (ADR-0022, DESIGN §2.1).
 * Plain TS — no harness imports, no external dependencies (enforced by a
 * static import check in tests/indexer.test.ts).
 */

export interface SkillEntry {
  /** "<plugin>:<skill-dir>" — matches the repo's invocation naming. */
  id: string;
  /** Frontmatter name; fallback: skill directory basename. */
  name: string;
  /** Marketplace plugin name. */
  plugin: string;
  /** Frontmatter description (required; entry dropped if absent). */
  description: string;
  /** Absolute path to SKILL.md — the delivery handle (the model reads it). */
  path: string;
  /** Raw frontmatter value when present. */
  compatibility?: string;
  /** From the marketplace.json plugin entry. */
  category: string;
  /** From the marketplace.json plugin entry. */
  keywords: string[];
}

export interface SearchResult {
  id: string;
  name: string;
  description: string;
  path: string;
  score: number;
}

export interface SearchFilters {
  /** Restrict to these plugin names. */
  plugins?: string[];
  /** Restrict to one marketplace category. */
  category?: string;
  /** Drop specific skill ids (e.g. already-pinned ones). */
  excludeIds?: string[];
}

export type Ranker = (query: string, k: number) => Promise<Array<{ id: string; score: number }>>;

/**
 * Task-prefix scheme for the embedding model. "nomic" is nomic-embed-text's
 * mandatory `search_document: ` / `search_query: `; "none" sends raw text
 * (bge-small-en-v1.5 and other prefix-free models).
 */
export type PrefixSchemeName = "nomic" | "none";

export interface IndexOptions {
  /** Marketplace checkout root. */
  repoRoot: string;
  /**
   * Optional active project directory. When provided and non-empty,
   * project-local skills are scanned from this directory up to the nearest
   * `.git` root and always included alongside marketplace skills (even when
   * `plugins` filters marketplace plugins).
   */
  projectRoot?: string;
  /**
   * Override project-relative skill directories scanned under `projectRoot`
   * (defaults to `DEFAULT_LOCAL_SKILL_DIRS`).
   */
  localSkillDirs?: readonly string[];
  /** Default "foreign": skip `compatibility: claude-code` entries. */
  target?: "foreign" | "claude-code";
  /**
   * Index only these marketplace plugins (`git-plugin`). Absent or empty =
   * every plugin. A name not in marketplace.json warns and is ignored.
   */
  plugins?: string[];
  embed?: {
    /** Default "http://localhost:11434". */
    endpoint?: string;
    /** Default bge-small-en-v1.5, as `DEFAULT_MODEL` in core/embeddings.ts. */
    model?: string;
    /** Default from `modelDefaults(model)`: 384, or 768 for nomic-embed-text. */
    dimensions?: number;
    /** Default from `modelDefaults(model)`. Part of the cache key, so switching schemes re-embeds. */
    prefixScheme?: PrefixSchemeName;
    /** Force BM25-only (eval smoke mode). */
    disabled?: boolean;
  };
  /** Default: XDG recipe (core/cache.ts). */
  cacheDir?: string;
  /**
   * Shared corpus index written by config-drift.py (core/corpus-index.ts).
   * Default: this checkout's directory under $XDG_CACHE_HOME, used when it
   * exists; null = never read one.
   */
  corpusIndexDir?: string | null;
}

/**
 * Single source for the push top-k AND the eval hit@k; eval/tasks.json also
 * carries k and the runner asserts tasks.k === DEFAULT_K (DESIGN §5.1).
 */
export const DEFAULT_K = 5;
