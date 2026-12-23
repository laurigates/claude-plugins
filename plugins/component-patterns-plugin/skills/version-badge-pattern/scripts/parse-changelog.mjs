#!/usr/bin/env node
/**
 * Parses a release-please / conventional-changelog CHANGELOG.md for the
 * version badge tooltip.
 *
 * Usage:  node scripts/parse-changelog.mjs [path/to/CHANGELOG.md]
 * Output: JSON array of the latest versions with their changes; [] when the
 *         file does not exist.
 *
 * A change's type comes from its "### Features" style section heading. The bold
 * text in "* **api:** ..." is the commit scope, not the type.
 */
import { existsSync, readFileSync } from 'node:fs';

const MAX_VERSIONS = 2;
const LIMITS = { features: 3, fixes: 2, other: 2 };

const SECTIONS = [
  [/breaking/i, { type: 'breaking', icon: 'warning', bucket: 'other' }],
  [/^(features?|added)$/i, { type: 'feat', icon: 'sparkles', bucket: 'features' }],
  [/^(bug fixes|fixed)$/i, { type: 'fix', icon: 'bug', bucket: 'fixes' }],
  [/performance/i, { type: 'perf', icon: 'zap', bucket: 'other' }],
  [/refactor/i, { type: 'refactor', icon: 'recycle', bucket: 'other' }],
  [/documentation/i, { type: 'docs', icon: 'book', bucket: 'other' }],
];

// "**api:** add x ([#12](url)) ([abc1234](url)), closes [#3](url)" -> "api: add x"
function cleanDescription(text) {
  return text
    .replace(/,? closes \[#\d+\]\([^)]*\).*$/, '')
    .replace(/\s*\(\[[^\]]*\]\([^)]*\)\)/g, '')
    .replace(/\[([^\]]*)\]\([^)]*\)/g, '$1')
    .replace(/\*\*/g, '')
    .trim();
}

function parseChangelog(content) {
  const versions = [];
  let section = null;

  for (const line of content.split(/\r?\n/)) {
    // release-please writes patch releases as "## " or, in older versions, "### "
    const version = line.match(/^##+ \[?v?(\d+\.\d+\.\d+[^\]\s]*)\]?/);
    if (version) {
      if (versions.length === MAX_VERSIONS) break;
      versions.push({ version: version[1], features: [], fixes: [], other: [] });
      section = null;
      continue;
    }

    const heading = line.match(/^### (.+)$/);
    if (heading) {
      const title = heading[1].trim();
      section = SECTIONS.find(([pattern]) => pattern.test(title))?.[1] ?? null;
      continue;
    }

    const change = line.match(/^[*-] (.+)$/);
    const current = versions.at(-1);
    if (!change || !section || !current) continue;

    const bucket = current[section.bucket];
    if (bucket.length < LIMITS[section.bucket]) {
      const { type, icon } = section;
      bucket.push({ type, icon, description: cleanDescription(change[1]) });
    }
  }

  return versions;
}

const path = process.argv[2] ?? 'CHANGELOG.md';
console.log(JSON.stringify(existsSync(path) ? parseChangelog(readFileSync(path, 'utf-8')) : []));
