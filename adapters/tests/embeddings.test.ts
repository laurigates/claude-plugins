/**
 * Embeddings client + fallback tests (DESIGN §7.4): the full fallback matrix
 * (ECONNREFUSED, non-2xx, JSON error body, timeout) each degrading to
 * bm25-only with a functioning search(); prefix correctness asserted by a
 * mock /api/embed server; the hybrid happy path through the cache.
 */

import { afterAll, beforeAll, describe, expect, test } from "bun:test";
import { cpSync, existsSync, mkdtempSync, readdirSync, renameSync } from "node:fs";
import { tmpdir } from "node:os";
import { join } from "node:path";
import { CACHE_FILE_VERSION, cacheFilePath, loadCache, saveCache } from "../core/cache.ts";
import {
  DEFAULT_MODEL,
  EmbedUnavailableError,
  embedBatch,
  embedDocuments,
  embedQuery,
  modelDefaults,
  PROBE_TIMEOUT_MS,
  prefixSchemeString,
  probeEndpoint,
} from "../core/embeddings.ts";
import { buildIndex } from "../core/search.ts";

const FIXTURE_SRC = join(import.meta.dir, "fixtures", "mini-marketplace-src");
const DIMS = 8;

let fixtureRoot = "";
let cacheDir = "";

/** Deterministic per-input mock embedding: seeded by input length + char sum. */
function mockVector(input: string): number[] {
  let seed = input.length;
  for (let i = 0; i < input.length; i++) seed = (seed * 31 + input.charCodeAt(i)) >>> 0;
  return Array.from({ length: DIMS }, (_, j) => ((seed >> j) % 17) + 1);
}

interface MockState {
  receivedInputs: string[][];
  mode: "ok" | "http500" | "errorBody" | "stall";
  /** Runs once when the next non-probe batch arrives (simulates a concurrent writer). */
  onBatch?: (() => void) | undefined;
}

const state: MockState = { receivedInputs: [], mode: "ok" };
let server: ReturnType<typeof Bun.serve>;
let endpoint = "";

beforeAll(() => {
  fixtureRoot = mkdtempSync(join(tmpdir(), "mini-marketplace-embed-"));
  cpSync(FIXTURE_SRC, fixtureRoot, { recursive: true });
  for (const entry of readdirSync(fixtureRoot, { withFileTypes: true })) {
    if (!entry.isDirectory()) continue;
    const src = join(fixtureRoot, entry.name, "skilldirs");
    if (existsSync(src)) renameSync(src, join(fixtureRoot, entry.name, "skills"));
  }
  cacheDir = mkdtempSync(join(tmpdir(), "adapters-embed-cache-"));

  server = Bun.serve({
    port: 0,
    async fetch(req) {
      const url = new URL(req.url);
      if (url.pathname !== "/api/embed") return new Response("not found", { status: 404 });
      if (state.mode === "http500") return new Response("boom", { status: 500 });
      if (state.mode === "errorBody") {
        return Response.json({ error: "model not pulled" });
      }
      if (state.mode === "stall") {
        await new Promise((resolveSleep) => setTimeout(resolveSleep, 5_000));
      }
      const body = (await req.json()) as { model: string; input: string[] };
      state.receivedInputs.push(body.input);
      if (state.onBatch && !body.input.every((text) => text.endsWith("probe"))) {
        const hook = state.onBatch;
        state.onBatch = undefined;
        hook();
      }
      return Response.json({ model: body.model, embeddings: body.input.map(mockVector) });
    },
  });
  endpoint = `http://localhost:${server.port}`;
});

afterAll(() => {
  server?.stop(true);
});

const opts = () => ({ endpoint, model: "mock-embed", dimensions: DIMS });

describe("prefix correctness", () => {
  test("scheme `nomic` sends search_document: for documents and search_query: for queries", async () => {
    state.mode = "ok";
    state.receivedInputs = [];
    const nomic = { ...opts(), prefixScheme: "nomic" as const };
    await embedDocuments(["alpha skill", "beta skill"], nomic);
    await embedQuery("do the thing", nomic);
    expect(state.receivedInputs[0]).toEqual([
      "search_document: alpha skill",
      "search_document: beta skill",
    ]);
    expect(state.receivedInputs[1]).toEqual(["search_query: do the thing"]);
  });

  // #2529: bge-small-en-v1.5 takes no task prefixes, so measuring it with
  // nomic's `search_document: ` would compare a mis-fed model.
  test("the default sends raw text for documents, queries, and the probe", async () => {
    state.mode = "ok";
    state.receivedInputs = [];
    const raw = opts();
    await embedDocuments(["alpha skill", "beta skill"], raw);
    await embedQuery("do the thing", raw);
    expect(await probeEndpoint(raw)).toBe(true);
    expect(state.receivedInputs).toEqual([
      ["alpha skill", "beta skill"],
      ["do the thing"],
      ["probe"],
    ]);
  });

  test("scheme strings: the default is `none`, the form tasks.json froze", () => {
    expect(prefixSchemeString()).toBe("/");
    expect(prefixSchemeString("none")).toBe("/");
    expect(prefixSchemeString("nomic")).toBe("search_document: /search_query: ");
  });

  // A pi or OpenCode config can set `model` but not the width or the scheme,
  // so a config that still names nomic must get nomic's.
  test("modelDefaults: nomic keeps 768 and its prefixes, anything else gets the bge defaults", () => {
    const nomic = { dimensions: 768, prefixScheme: "nomic" as const };
    const bge = { dimensions: 384, prefixScheme: "none" as const };
    expect(modelDefaults("nomic-embed-text")).toEqual(nomic);
    expect(modelDefaults("nomic-embed-text:latest")).toEqual(nomic);
    expect(modelDefaults("library/nomic-embed-text:v1.5")).toEqual(nomic);
    expect(modelDefaults("nomic-embed-text-v2-moe")).toEqual(bge);
    expect(modelDefaults(DEFAULT_MODEL)).toEqual(bge);
  });
});

describe("fallback matrix", () => {
  test("ECONNREFUSED (unbound port) throws EmbedUnavailableError", async () => {
    const dead = { endpoint: "http://127.0.0.1:9", model: "mock-embed" };
    await expect(embedBatch(["x"], dead, 2_000)).rejects.toBeInstanceOf(EmbedUnavailableError);
    expect(await probeEndpoint(dead)).toBe(false);
  });

  test("non-2xx status throws EmbedUnavailableError", async () => {
    state.mode = "http500";
    await expect(embedBatch(["x"], opts())).rejects.toBeInstanceOf(EmbedUnavailableError);
    expect(await probeEndpoint(opts())).toBe(false);
  });

  test("JSON error body (model not pulled) throws EmbedUnavailableError", async () => {
    state.mode = "errorBody";
    await expect(embedBatch(["x"], opts())).rejects.toBeInstanceOf(EmbedUnavailableError);
    expect(await probeEndpoint(opts())).toBe(false);
  });

  test("timeout (stalled server) throws EmbedUnavailableError", async () => {
    state.mode = "stall";
    await expect(embedBatch(["x"], opts(), 300)).rejects.toBeInstanceOf(EmbedUnavailableError);
    state.mode = "ok";
  });

  test("each failure mode yields mode bm25-only with a functioning search()", async () => {
    for (const brokenEndpoint of ["http://127.0.0.1:9"]) {
      const index = await buildIndex({
        repoRoot: fixtureRoot,
        embed: { endpoint: brokenEndpoint, model: "mock-embed", dimensions: DIMS },
        cacheDir,
      });
      expect(index.mode).toBe("bm25-only");
      expect(index.embeddingRanker()).toBeNull();
      const results = await index.search("commit staged changes", 3);
      expect(results.length).toBeGreaterThan(0);
      expect(results[0]?.id).toBe("alpha-plugin:normal-skill");
    }
    for (const mode of ["http500", "errorBody"] as const) {
      state.mode = mode;
      const index = await buildIndex({
        repoRoot: fixtureRoot,
        embed: { endpoint, model: "mock-embed", dimensions: DIMS },
        cacheDir,
      });
      expect(index.mode).toBe("bm25-only");
      const results = await index.search("commit staged changes", 3);
      expect(results.length).toBeGreaterThan(0);
    }
    state.mode = "ok";
  });

  // The mock returns DIMS (8) values for a model whose expected width is 384.
  test("a model of another width is named in a warning, not dropped silently", async () => {
    const index = await buildIndex({
      repoRoot: fixtureRoot,
      embed: { endpoint, model: "mock-embed" },
      cacheDir,
      corpusIndexDir: null,
    });
    expect(index.mode).toBe("bm25-only");
    expect(index.warnings.some((w) => w.includes(`${DIMS} dimensions, expected 384`))).toBe(true);
  });

  test("embed.disabled forces bm25-only with zero network", async () => {
    state.receivedInputs = [];
    const index = await buildIndex({
      repoRoot: fixtureRoot,
      embed: { disabled: true },
      cacheDir,
    });
    expect(index.mode).toBe("bm25-only");
    expect(state.receivedInputs).toEqual([]);
  });

  test("PROBE_TIMEOUT_MS is 15_000 ms to accommodate cold Ollama model load (#2632)", () => {
    expect(PROBE_TIMEOUT_MS).toBe(15_000);
  });

  test("invalid or missing repoRoot yields bm25-only empty index without throwing ENOENT (#2632)", async () => {
    const index = await buildIndex({
      repoRoot: join(fixtureRoot, "nonexistent-dir-for-test"),
      embed: { endpoint, model: "mock-embed", dimensions: DIMS },
      cacheDir,
    });
    expect(index.mode).toBe("bm25-only");
    expect(index.entries).toEqual([]);
    expect(index.warnings).toHaveLength(1);
    expect(index.warnings[0]).toContain("scan failed");
    const results = await index.search("anything", 3);
    expect(results).toEqual([]);
  });
});

describe("hybrid happy path", () => {
  test("buildIndex probes, batch-embeds misses once, writes the cache, and fuses", async () => {
    state.mode = "ok";
    state.receivedInputs = [];
    const freshCache = mkdtempSync(join(tmpdir(), "adapters-embed-cache2-"));
    const index = await buildIndex({
      repoRoot: fixtureRoot,
      embed: { endpoint, model: "mock-embed", dimensions: DIMS },
      cacheDir: freshCache,
    });
    expect(index.mode).toBe("hybrid");
    expect(index.embeddingRanker()).not.toBeNull();
    // probe (1 input) + one batched corpus call (4 foreign entries)
    const batchCalls = state.receivedInputs.filter((batch) => batch.length > 1);
    expect(batchCalls).toHaveLength(1);
    expect(batchCalls[0]).toHaveLength(4);

    const results = await index.search("commit staged changes", 3);
    expect(results.length).toBeGreaterThan(0);
    // Hybrid mode returns RRF scores (rank-derived, bounded by lists/(k+1)).
    expect(results[0]?.score).toBeLessThan(1);

    // Second build: cache hit — no new multi-input batch call.
    const callsBefore = state.receivedInputs.length;
    const index2 = await buildIndex({
      repoRoot: fixtureRoot,
      embed: { endpoint, model: "mock-embed", dimensions: DIMS },
      cacheDir: freshCache,
    });
    expect(index2.mode).toBe("hybrid");
    const newBatches = state.receivedInputs.slice(callsBefore).filter((b) => b.length > 1);
    expect(newBatches).toEqual([]);
  });

  test("switching the prefix scheme is a cache miss that re-embeds the corpus", async () => {
    state.mode = "ok";
    const freshCache = mkdtempSync(join(tmpdir(), "adapters-embed-cache3-"));
    const embed = { endpoint, model: "mock-embed", dimensions: DIMS };
    await buildIndex({ repoRoot: fixtureRoot, embed, cacheDir: freshCache });

    state.receivedInputs = [];
    const index = await buildIndex({
      repoRoot: fixtureRoot,
      embed: { ...embed, prefixScheme: "nomic" },
      cacheDir: freshCache,
    });
    expect(index.mode).toBe("hybrid");
    expect(index.embeddingInfo()?.prefixScheme).toBe(prefixSchemeString("nomic"));
    const batches = state.receivedInputs.filter((batch) => batch.length > 1);
    expect(batches).toHaveLength(1);
    expect(batches[0]).toHaveLength(4);
    expect(batches[0]?.every((text) => text.startsWith("search_document: "))).toBe(true);

    state.receivedInputs = [];
    await index.search("commit staged changes", 3);
    expect(state.receivedInputs).toEqual([["search_query: commit staged changes"]]);
  });
});

describe("plugin-filtered builds and the cache", () => {
  const embed = () => ({ endpoint, model: "mock-embed", dimensions: DIMS });
  const cachedKeys = (dir: string): string[] =>
    Object.keys(loadCache(cacheFilePath(fixtureRoot, dir))?.entries ?? {}).sort();
  /** Every document text sent for embedding since the last reset, probes excluded. */
  const embeddedDocs = (): string[] =>
    state.receivedInputs
      .flat()
      .filter((text) => !text.endsWith("probe"))
      .sort();
  const GAMMA_DOCS = [
    "folded-description Render architecture diagrams from text sources. Use when documenting system topology.",
    "quoted-description Debug HTTP APIs: trace requests, inspect headers. Use when a request fails: check status first.",
  ];

  test("a filtered build indexes and embeds only the named plugins", async () => {
    state.mode = "ok";
    state.receivedInputs = [];
    const freshCache = mkdtempSync(join(tmpdir(), "adapters-embed-cache-filter-"));
    const index = await buildIndex({
      repoRoot: fixtureRoot,
      plugins: ["gamma-plugin"],
      embed: embed(),
      cacheDir: freshCache,
    });
    expect(index.mode).toBe("hybrid");
    expect(index.entries.map((e) => e.plugin)).toEqual(["gamma-plugin", "gamma-plugin"]);
    expect(embeddedDocs()).toEqual(GAMMA_DOCS);
  });

  test("a filtered build merges into the cache instead of evicting other plugins", async () => {
    state.mode = "ok";
    const freshCache = mkdtempSync(join(tmpdir(), "adapters-embed-cache-merge-"));
    await buildIndex({ repoRoot: fixtureRoot, embed: embed(), cacheDir: freshCache });
    const fullKeys = cachedKeys(freshCache);
    expect(fullKeys).toHaveLength(4);

    // alpha-plugin has ONE skill, so a re-embed of it is a one-document batch.
    state.receivedInputs = [];
    await buildIndex({
      repoRoot: fixtureRoot,
      plugins: ["alpha-plugin"],
      embed: embed(),
      cacheDir: freshCache,
    });
    expect(cachedKeys(freshCache)).toEqual(fullKeys);
    expect(embeddedDocs()).toEqual([]);

    // The next unfiltered session re-embeds nothing at all.
    state.receivedInputs = [];
    const full = await buildIndex({ repoRoot: fixtureRoot, embed: embed(), cacheDir: freshCache });
    expect(full.mode).toBe("hybrid");
    expect(embeddedDocs()).toEqual([]);
  });

  test("a filtered build keeps stale entries; an unfiltered build prunes them", async () => {
    state.mode = "ok";
    const freshCache = mkdtempSync(join(tmpdir(), "adapters-embed-cache-prune-"));
    await buildIndex({ repoRoot: fixtureRoot, embed: embed(), cacheDir: freshCache });
    const filePath = cacheFilePath(fixtureRoot, freshCache);
    const cache = loadCache(filePath);
    if (cache === null) throw new Error("cache not written");
    const stale = "stale-entry-key";
    saveCache(filePath, { ...cache, entries: { ...cache.entries, [stale]: mockVector("x") } });

    await buildIndex({
      repoRoot: fixtureRoot,
      plugins: ["alpha-plugin"],
      embed: embed(),
      cacheDir: freshCache,
    });
    expect(cachedKeys(freshCache)).toContain(stale);

    await buildIndex({ repoRoot: fixtureRoot, embed: embed(), cacheDir: freshCache });
    expect(cachedKeys(freshCache)).not.toContain(stale);
    expect(cachedKeys(freshCache)).toHaveLength(4);
  });

  test("a filtered build over a cache for another model does not keep its entries", async () => {
    state.mode = "ok";
    const freshCache = mkdtempSync(join(tmpdir(), "adapters-embed-cache-model-"));
    await buildIndex({ repoRoot: fixtureRoot, embed: embed(), cacheDir: freshCache });
    await buildIndex({
      repoRoot: fixtureRoot,
      plugins: ["gamma-plugin"],
      embed: { ...embed(), model: "other-embed" },
      cacheDir: freshCache,
    });
    expect(cachedKeys(freshCache)).toHaveLength(2);
    expect(loadCache(cacheFilePath(fixtureRoot, freshCache))?.model).toBe("other-embed");
  });

  test("a filtered build over a cache of another file version neither reuses nor keeps it", async () => {
    state.mode = "ok";
    const freshCache = mkdtempSync(join(tmpdir(), "adapters-embed-cache-version-"));
    await buildIndex({ repoRoot: fixtureRoot, embed: embed(), cacheDir: freshCache });
    const filePath = cacheFilePath(fixtureRoot, freshCache);
    const cache = loadCache(filePath);
    if (cache === null) throw new Error("cache not written");
    saveCache(filePath, { ...cache, version: CACHE_FILE_VERSION + 1 });

    state.receivedInputs = [];
    await buildIndex({
      repoRoot: fixtureRoot,
      plugins: ["gamma-plugin"],
      embed: embed(),
      cacheDir: freshCache,
    });
    expect(embeddedDocs()).toEqual(GAMMA_DOCS);
    expect(cachedKeys(freshCache)).toHaveLength(2);
    expect(loadCache(filePath)?.version).toBe(CACHE_FILE_VERSION);
  });

  // Session B saves the cache while session A (filtered) is embedding. A must
  // merge B's entries rather than overwrite them with what it loaded earlier.
  test("a filtered build merges entries another session saved while it was embedding", async () => {
    state.mode = "ok";
    const freshCache = mkdtempSync(join(tmpdir(), "adapters-embed-cache-race-"));
    const filePath = cacheFilePath(fixtureRoot, freshCache);
    const concurrent = "written-by-another-session";
    state.onBatch = () => {
      saveCache(filePath, {
        version: CACHE_FILE_VERSION,
        model: "mock-embed",
        dims: DIMS,
        entries: { [concurrent]: mockVector("y") },
      });
    };
    await buildIndex({
      repoRoot: fixtureRoot,
      plugins: ["gamma-plugin"],
      embed: embed(),
      cacheDir: freshCache,
    });
    state.onBatch = undefined;
    expect(cachedKeys(freshCache)).toContain(concurrent);
    expect(cachedKeys(freshCache)).toHaveLength(3);
  });
});
