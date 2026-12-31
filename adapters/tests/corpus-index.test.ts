/**
 * Shared corpus index reader (#2529). The index under test is written by the
 * real Python writer (plugins/health-plugin/scripts/lib/corpus_index.py), so a
 * layout change on either side fails here.
 */

import { afterAll, beforeEach, describe, expect, test } from "bun:test";
import {
  appendFileSync,
  cpSync,
  existsSync,
  mkdirSync,
  mkdtempSync,
  readdirSync,
  readFileSync,
  renameSync,
  rmSync,
  writeFileSync,
} from "node:fs";
import { tmpdir } from "node:os";
import { join, resolve } from "node:path";
import { CORPUS_EMBED_TEXT, corpusIndexDir } from "../core/corpus-index.ts";
import { buildIndex } from "../core/search.ts";
import type { IndexOptions } from "../core/types.ts";

const REPO_ROOT = resolve(import.meta.dir, "..", "..");
const PY_SCRIPTS = join(REPO_ROOT, "plugins", "health-plugin", "scripts");
const DIMS = 384;

/** Every test gets its own marketplace copy, index and cache under here. */
const scratch = mkdtempSync(join(tmpdir(), "corpus-index-"));
let root = "";
let indexDir = "";
let cacheDir = "";
let batches: string[][] = [];

const server = Bun.serve({
  port: 0,
  async fetch(req) {
    const { input } = (await req.json()) as { input: string[] };
    batches.push(input);
    return Response.json({ embeddings: input.map(() => Array.from({ length: DIMS }, () => 1)) });
  },
});

afterAll(() => {
  server.stop(true);
  rmSync(scratch, { recursive: true, force: true });
});

/** One-hot row per document, so a misaligned read changes the ranking. */
const WRITER = `
import importlib.util, json, sys
from pathlib import Path
from lib import corpus_index
spec = importlib.util.spec_from_file_location("config_drift", sys.argv[1])
m = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = m
spec.loader.exec_module(m)
root = Path(sys.argv[2]).resolve()
corpus, *_ = m.collect(root)
docs = corpus["skill"]
vecs = [[1.0 if j == i else 0.0 for j in range(${DIMS})] for i in range(len(docs))]
corpus_index.write(Path(sys.argv[3]), root, docs, vecs, model=m.EMBED_MODEL,
                   prefix_scheme=m.EMBED_PREFIXES, embed_text=m.EMBED_TEXT)
print(json.dumps({"dir": str(corpus_index.default_dir(root)), "embed_text": m.EMBED_TEXT}))
`;

function writeIndex(): { dir: string; embed_text: string } {
  const proc = Bun.spawnSync(
    ["python3", "-c", WRITER, join(PY_SCRIPTS, "config-drift.py"), root, indexDir],
    { env: { ...process.env, PYTHONPATH: PY_SCRIPTS } },
  );
  if (!proc.success) throw new Error(proc.stderr.toString());
  return JSON.parse(proc.stdout.toString());
}

function build(extra: Partial<IndexOptions> = {}) {
  batches = [];
  return buildIndex({
    repoRoot: root,
    embed: { endpoint: `http://localhost:${server.port}` },
    cacheDir,
    corpusIndexDir: indexDir,
    ...extra,
  });
}

/** Batches that carried corpus text, i.e. everything but the build probe. */
const corpusBatches = () => batches.filter((b) => !b.every((t) => t === "probe"));

beforeEach(() => {
  const dir = mkdtempSync(join(scratch, "case-"));
  root = join(dir, "marketplace");
  indexDir = join(dir, "index");
  cacheDir = join(dir, "cache");
  cpSync(join(import.meta.dir, "fixtures", "mini-marketplace-src"), root, { recursive: true });
  for (const entry of readdirSync(root, { withFileTypes: true })) {
    const src = join(root, entry.name, "skilldirs");
    if (entry.isDirectory() && existsSync(src)) renameSync(src, join(root, entry.name, "skills"));
  }
});

describe("shared corpus index", () => {
  test("both languages agree on the default directory and the embedded text", () => {
    const python = writeIndex();
    expect(corpusIndexDir(root)).toBe(python.dir);
    expect(CORPUS_EMBED_TEXT).toBe(python.embed_text);
  });

  test("a fresh index supplies the vectors: ollama embeds no corpus text", async () => {
    writeIndex();
    const index = await build();
    expect(index.vectorSource).toBe("shared-index");
    expect(index.mode).toBe("hybrid");
    expect(corpusBatches()).toEqual([]);
    expect(index.warnings.some((w) => w.includes("STALE"))).toBe(false);
  });

  test("rows are matched by path, not by position", async () => {
    writeIndex();
    const index = await build();
    const rows = readFileSync(join(indexDir, "corpus.jsonl"), "utf8").trim().split("\n");
    const matrix = (index as unknown as { matrix: Float32Array }).matrix;
    index.entries.forEach((entry, i) => {
      const row = rows.findIndex((r) => entry.path.endsWith(`/${JSON.parse(r).path}`));
      expect(row).toBeGreaterThanOrEqual(0);
      expect(matrix[i * DIMS + row]).toBe(1);
    });
  });

  test("an edited skill makes the index STALE: warning, and our own vectors", async () => {
    writeIndex();
    const [first] = (await build({ embed: { disabled: true } })).entries;
    appendFileSync((first as { path: string }).path, "\nedited\n");
    const index = await build();
    expect(index.vectorSource).toBe("ollama");
    expect(index.warnings.filter((w) => w.includes("STALE"))).toHaveLength(1);
    expect(corpusBatches()[0]).toHaveLength(index.entries.length);
  });

  test("a torn rebuild (vectors not the ones meta.json names) is refused", async () => {
    writeIndex();
    const file = join(indexDir, "vectors.f32");
    const bytes = readFileSync(file);
    bytes.writeFloatLE(0.5, 0);
    writeFileSync(file, bytes);
    const index = await build();
    expect(index.vectorSource).toBe("ollama");
    expect(index.warnings.some((w) => w.includes("vectors_sha256"))).toBe(true);
  });

  test("an index built with another model is refused", async () => {
    writeIndex();
    const file = join(indexDir, "meta.json");
    const meta = JSON.parse(readFileSync(file, "utf8"));
    writeFileSync(file, JSON.stringify({ ...meta, model: "other-model" }));
    const index = await build();
    expect(index.vectorSource).toBe("ollama");
    expect(index.warnings.some((w) => w.includes("model is other-model"))).toBe(true);
  });

  // No index is ever built for such a model, so "rebuild it" would be wrong.
  test("a configured model with no builder skips the index without a warning", async () => {
    writeIndex();
    const index = await build({
      embed: { endpoint: `http://localhost:${server.port}`, model: "other-model" },
    });
    expect(index.vectorSource).toBe("ollama");
    expect(index.warnings.some((w) => w.includes("shared corpus index"))).toBe(false);
  });

  test("no index is normal (no warning), and null never reads one", async () => {
    const absent = await build();
    expect(absent.vectorSource).toBe("ollama");
    expect(absent.warnings.some((w) => w.includes("shared corpus index"))).toBe(false);
    writeIndex();
    expect((await build({ corpusIndexDir: null })).vectorSource).toBe("ollama");
  });

  test("a project-local skill is embedded from the index's text, and cached", async () => {
    writeIndex();
    const project = join(root, "..", "project");
    const skill = join(project, ".claude", "skills", "local-one");
    mkdirSync(skill, { recursive: true });
    const text =
      "---\nname: local-one\ndescription: Local thing. Use when testing.\n---\nBODY MARK\n";
    writeFileSync(join(skill, "SKILL.md"), text);
    const index = await build({ projectRoot: project });
    expect(index.vectorSource).toBe("shared-index");
    expect(corpusBatches()).toEqual([[`local-one\nLocal thing. Use when testing.\n${text}`]]);
    await build({ projectRoot: project });
    expect(corpusBatches()).toEqual([]);
  });
});
