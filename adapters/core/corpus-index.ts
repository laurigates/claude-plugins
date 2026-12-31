/**
 * Reader for the shared corpus index (#2529).
 *
 * `config-drift.py --write-index` embeds every rule, skill, agent and
 * CLAUDE.md of a checkout into three files; the layout and the reasons for it
 * are in plugins/health-plugin/scripts/lib/corpus_index.py, which this file
 * mirrors. Reading it saves this package the corpus embedding: only the query
 * still needs ollama.
 *
 * Every skill is checked against its SKILL.md on disk. One changed or missing
 * skill rejects the whole index with a warning, and the caller embeds the
 * corpus itself. An absent index is normal and gives no warning.
 */

import { createHash } from "node:crypto";
import { existsSync, readFileSync } from "node:fs";
import { homedir } from "node:os";
import { basename, dirname, join, relative, sep } from "node:path";
import { realpathOrResolve } from "./claude-env.ts";
import { DEFAULT_MODEL } from "./embeddings.ts";
import type { SkillEntry } from "./types.ts";

export const CORPUS_INDEX_SCHEMA_VERSION = 1;
/** config-drift.py's EMBED_CHARS and EMBED_TEXT; vectors of another text are refused. */
const EMBED_CHARS = 2000;
export const CORPUS_EMBED_TEXT = `title\\ndescription\\nbody[:${EMBED_CHARS}]`;

/** The builder's name for a model, by the name ollama knows it under. */
const BUILDER_MODELS: Record<string, string> = {
  [DEFAULT_MODEL]: "BAAI/bge-small-en-v1.5",
};

interface CorpusMeta {
  schema_version: number;
  model: string;
  dimensions: number;
  prefix_scheme: string;
  embed_text: string;
  corpus_sha256: string;
  vectors_sha256: string;
}

export interface CorpusVectors {
  /** One vector per requested entry, in order; absent when unusable. */
  vectors?: number[][];
  /** Why the index was not used; a ready-made warning. */
  problem?: string;
}

function sha256(data: Buffer | string): string {
  return createHash("sha256").update(data).digest("hex");
}

export function corpusIndexDir(repoRoot: string): string {
  const xdg = process.env.XDG_CACHE_HOME;
  const base = xdg && xdg.length > 0 ? xdg : join(homedir(), ".cache");
  const digest = sha256(realpathOrResolve(repoRoot)).slice(0, 16);
  return join(base, "claude-plugins-corpus-index", digest);
}

/** The text the index's vectors are made from, for a skill that is not in it. */
export function corpusEmbedText(entry: SkillEntry): string {
  const body = readFileSync(entry.path, "utf8").replace(/\r\n?/g, "\n");
  const head = Array.from(body.slice(0, EMBED_CHARS * 2))
    .slice(0, EMBED_CHARS)
    .join("");
  return `${basename(dirname(entry.path))}\n${entry.description}\n${head}`;
}

/** Null when there is no index at `dir`, or none is ever built for this model. */
export function loadCorpusVectors(
  dir: string,
  repoRoot: string,
  entries: SkillEntry[],
  want: { model: string; dimensions: number; prefixScheme: string },
): CorpusVectors | null {
  const builderModel = BUILDER_MODELS[want.model];
  if (builderModel === undefined || !existsSync(join(dir, "meta.json"))) return null;
  const unusable = (reason: string): CorpusVectors => ({
    problem: `shared corpus index not used (STALE): ${reason}; rebuild it with \`just corpus-index\``,
  });
  try {
    const meta = JSON.parse(readFileSync(join(dir, "meta.json"), "utf8")) as CorpusMeta;
    const corpus = readFileSync(join(dir, "corpus.jsonl"));
    const packed = readFileSync(join(dir, "vectors.f32"));
    const expected: Array<[keyof CorpusMeta, string | number]> = [
      ["schema_version", CORPUS_INDEX_SCHEMA_VERSION],
      ["model", builderModel],
      ["dimensions", want.dimensions],
      ["prefix_scheme", want.prefixScheme],
      ["embed_text", CORPUS_EMBED_TEXT],
      ["corpus_sha256", sha256(corpus)],
      ["vectors_sha256", sha256(packed)],
    ];
    for (const [key, value] of expected) {
      if (meta[key] !== value) return unusable(`${key} is ${meta[key]}, expected ${value}`);
    }

    const lines = corpus.toString("utf8").split("\n").filter(Boolean);
    const dims = meta.dimensions;
    if (packed.length !== lines.length * dims * 4) {
      return unusable(`${lines.length} rows but ${packed.length} bytes of vectors`);
    }
    const byPath = new Map<string, { row: number; hash: string }>();
    lines.forEach((line, row) => {
      const doc = JSON.parse(line) as { path: string; sha256: string };
      byPath.set(doc.path, { row, hash: doc.sha256 });
    });

    const root = realpathOrResolve(repoRoot);
    const vectors: number[][] = [];
    for (const entry of entries) {
      const path = relative(root, realpathOrResolve(entry.path)).split(sep).join("/");
      const doc = byPath.get(path);
      if (doc === undefined) return unusable(`${path} is not in it`);
      if (doc.hash !== sha256(readFileSync(entry.path))) {
        return unusable(`${path} changed since it was built`);
      }
      const start = doc.row * dims * 4;
      vectors.push(Array.from({ length: dims }, (_, j) => packed.readFloatLE(start + j * 4)));
    }
    return { vectors };
  } catch (error) {
    return unusable(error instanceof Error ? error.message : String(error));
  }
}
