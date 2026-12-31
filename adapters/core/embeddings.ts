/**
 * Ollama /api/embed client (DESIGN §2.5; retrieval-design-inputs §1).
 *
 * - POST {endpoint}/api/embed with {"model", "input": string[]} — batch is
 *   native; response `embeddings: number[][]` in input order (always
 *   array-of-arrays). Never the legacy /api/embeddings (superseded).
 * - Task prefixes: the default bge-small-en-v1.5 takes raw text (scheme
 *   "none"). nomic-embed-text needs `search_document: <text>` for the corpus
 *   and `search_query: <text>` for queries (scheme "nomic"). The prefix scheme
 *   string is part of the cache key so a prefix change invalidates.
 * - `modelDefaults` supplies the width and scheme a model needs, so a config
 *   that names only `model` still gets matching vectors.
 * - Fallback contract: fetch rejection (ECONNREFUSED etc.), non-2xx status,
 *   JSON `error` body (e.g. model not pulled), or AbortSignal.timeout expiry
 *   all signal "embeddings unavailable" — the index degrades to BM25-only.
 */

import type { PrefixSchemeName } from "./types.ts";

export const DEFAULT_ENDPOINT = "http://localhost:11434";
/** The model config-drift.py runs through fastembed, as a GGUF ollama can pull (#2529). */
export const DEFAULT_MODEL = "hf.co/CompendiumLabs/bge-small-en-v1.5-gguf:F16";
export const DEFAULT_DIMENSIONS = 384;

export const DOCUMENT_PREFIX = "search_document: ";
export const QUERY_PREFIX = "search_query: ";

export const DEFAULT_PREFIX_SCHEME: PrefixSchemeName = "none";

/**
 * Width and prefix scheme for a model name; the tag is ignored. Any model
 * other than nomic-embed-text gets the defaults, and a different real width
 * then degrades the index to BM25-only, with a warning, unless `dimensions` is set.
 */
export function modelDefaults(model: string): {
  dimensions: number;
  prefixScheme: PrefixSchemeName;
} {
  return /(^|\/)nomic-embed-text(:|$)/.test(model)
    ? { dimensions: 768, prefixScheme: "nomic" }
    : { dimensions: DEFAULT_DIMENSIONS, prefixScheme: DEFAULT_PREFIX_SCHEME };
}

const PREFIXES: Record<PrefixSchemeName, { document: string; query: string }> = {
  nomic: { document: DOCUMENT_PREFIX, query: QUERY_PREFIX },
  none: { document: "", query: "" },
};

/**
 * The scheme as recorded in the cache key and in eval provenance; derived
 * from the actual prefixes so any prefix edit auto-invalidates cached vectors
 * (one source of truth). "none" yields "/", the string tasks.json froze.
 */
export function prefixSchemeString(scheme: PrefixSchemeName = DEFAULT_PREFIX_SCHEME): string {
  const { document, query } = PREFIXES[scheme];
  return `${document}/${query}`;
}

/** 15 s on the initial probe (embed one short string at build; handles Ollama cold-load). */
export const PROBE_TIMEOUT_MS = 15_000;
/** 30 s on the batch call. */
export const BATCH_TIMEOUT_MS = 30_000;

export interface EmbedOptions {
  endpoint: string;
  model: string;
  dimensions?: number;
  /** Default: what `modelDefaults(model)` says. */
  prefixScheme?: PrefixSchemeName;
}

function prefixesFor(opts: EmbedOptions): { document: string; query: string } {
  return PREFIXES[opts.prefixScheme ?? modelDefaults(opts.model).prefixScheme];
}

/** Thrown on any unavailability condition; callers degrade to BM25-only. */
export class EmbedUnavailableError extends Error {
  constructor(reason: string, cause?: unknown) {
    super(`embedding endpoint unavailable: ${reason}`);
    this.name = "EmbedUnavailableError";
    this.cause = cause;
  }
}

/**
 * Embed a batch of already-prefixed inputs. Throws EmbedUnavailableError on
 * every failure mode in the fallback contract; never returns partial output.
 */
export async function embedBatch(
  inputs: string[],
  opts: EmbedOptions,
  timeoutMs: number = BATCH_TIMEOUT_MS,
): Promise<number[][]> {
  if (inputs.length === 0) return [];
  const body: Record<string, unknown> = { model: opts.model, input: inputs };
  if (opts.dimensions !== undefined) body.dimensions = opts.dimensions;

  let response: Response;
  try {
    response = await fetch(new URL("/api/embed", opts.endpoint), {
      method: "POST",
      headers: { "content-type": "application/json" },
      body: JSON.stringify(body),
      signal: AbortSignal.timeout(timeoutMs),
    });
  } catch (err) {
    throw new EmbedUnavailableError("fetch rejected (endpoint down or timeout)", err);
  }
  if (!response.ok) {
    throw new EmbedUnavailableError(`non-2xx status ${response.status}`);
  }
  let payload: unknown;
  try {
    payload = await response.json();
  } catch (err) {
    throw new EmbedUnavailableError("non-JSON response body", err);
  }
  if (typeof payload === "object" && payload !== null && "error" in payload) {
    throw new EmbedUnavailableError(`error body: ${String((payload as { error: unknown }).error)}`);
  }
  const embeddings = (payload as { embeddings?: unknown }).embeddings;
  if (
    !Array.isArray(embeddings) ||
    embeddings.length !== inputs.length ||
    !embeddings.every((row) => Array.isArray(row))
  ) {
    throw new EmbedUnavailableError("malformed embeddings payload");
  }
  const rows = embeddings as number[][];
  // Width guard: an endpoint that ignores the Matryoshka `dimensions` knob
  // (older Ollama) would otherwise feed mismatched vectors into a truncating
  // matrix build — degrade to BM25-only instead of computing wrong cosines.
  const width = (rows[0] as number[]).length;
  if (!rows.every((row) => row.length === width)) {
    throw new EmbedUnavailableError("non-uniform embedding widths in batch");
  }
  if (opts.dimensions !== undefined && width !== opts.dimensions) {
    throw new EmbedUnavailableError(
      `embedding width ${width} != requested dimensions ${opts.dimensions}`,
    );
  }
  return rows;
}

/** Embed corpus texts with the scheme's document prefix. */
export function embedDocuments(
  texts: string[],
  opts: EmbedOptions,
  timeoutMs: number = BATCH_TIMEOUT_MS,
): Promise<number[][]> {
  const { document } = prefixesFor(opts);
  return embedBatch(
    texts.map((t) => `${document}${t}`),
    opts,
    timeoutMs,
  );
}

/** Embed a query with the scheme's query prefix. */
export async function embedQuery(
  query: string,
  opts: EmbedOptions,
  timeoutMs: number = BATCH_TIMEOUT_MS,
): Promise<number[]> {
  const rows = await embedBatch([`${prefixesFor(opts).query}${query}`], opts, timeoutMs);
  const row = rows[0];
  if (!row) throw new EmbedUnavailableError("empty embeddings payload");
  return row;
}

/**
 * Build-time availability probe: embeds one short string with a short
 * timeout. Returns true when the endpoint answered correctly.
 */
export async function probeEndpoint(opts: EmbedOptions): Promise<boolean> {
  try {
    await embedBatch([`${prefixesFor(opts).document}probe`], opts, PROBE_TIMEOUT_MS);
    return true;
  } catch {
    return false;
  }
}

/** L2-normalize rows into one flat Float32Array (cosine = dot product). */
export function toNormalizedMatrix(rows: number[][], dims: number): Float32Array {
  const matrix = new Float32Array(rows.length * dims);
  rows.forEach((row, i) => {
    let normSq = 0;
    for (const v of row) normSq += v * v;
    const inv = normSq > 0 ? 1 / Math.sqrt(normSq) : 0;
    for (let j = 0; j < dims; j++) {
      matrix[i * dims + j] = (row[j] ?? 0) * inv;
    }
  });
  return matrix;
}

/** Dot product of a normalized query vector against row i of the matrix. */
export function dotRow(matrix: Float32Array, dims: number, i: number, query: Float32Array): number {
  let sum = 0;
  const base = i * dims;
  for (let j = 0; j < dims; j++) {
    sum += (matrix[base + j] ?? 0) * (query[j] ?? 0);
  }
  return sum;
}

/** L2-normalize a single vector into a Float32Array. */
export function normalizeVector(row: number[]): Float32Array {
  let normSq = 0;
  for (const v of row) normSq += v * v;
  const inv = normSq > 0 ? 1 / Math.sqrt(normSq) : 0;
  const out = new Float32Array(row.length);
  row.forEach((v, i) => {
    out[i] = v * inv;
  });
  return out;
}
