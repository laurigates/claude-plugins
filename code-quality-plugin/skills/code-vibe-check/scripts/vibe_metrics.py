#!/usr/bin/env python3
"""Collect deterministic vibe-check metrics for a repository.

Usage: vibe_metrics.py <repo> [--lang rust|python|ts] [--sample-dir DIR]

Prints KEY=VALUE lines (one metric per line) for vibe_score.py to read.
With --sample-dir, also writes deterministic samples (every k-th item) for
the judgment checklist: fallbacks.txt, tests.txt, functions.txt.

Production code = source files outside tests/, vendor/, target/,
node_modules/, bundler caches (.vite/, .next/, ...), and (Rust) everything
after a file's first #[cfg(test)].
"""

import argparse
import os
import re
import statistics
import subprocess
from collections import defaultdict

SKIP_DIRS = {
    "vendor",
    "target",
    "node_modules",
    ".git",
    "dist",
    "build",
    "third_party",
    "third-party",
    "thirdparty",
    "js-lib",
    ".venv",
    "venv",
    "__pycache__",
    # Bundler and framework caches: prebundled dependencies and build output.
    ".vite",
    ".next",
    ".nuxt",
    ".svelte-kit",
    ".parcel-cache",
    ".turbo",
    ".angular",
}

LOCKFILES = {
    "Cargo.lock",
    "uv.lock",
    "poetry.lock",
    "package-lock.json",
    "bun.lock",
    "bun.lockb",
    "pnpm-lock.yaml",
    "yarn.lock",
}


def has_lockfile(repo):
    """True if any directory outside SKIP_DIRS holds a lockfile; monorepos nest them."""
    for _, dirs, files in os.walk(repo):
        dirs[:] = [x for x in dirs if x not in SKIP_DIRS]
        if LOCKFILES.intersection(files):
            return True
    return False


TEST_DIRS = {"tests", "test", "__tests__", "spec"}
EXT = {"rust": (".rs",), "python": (".py",), "ts": (".ts", ".tsx", ".js", ".jsx")}

LANG = {
    "rust": dict(
        comment=re.compile(r"^\s*//(?!/|!)"),
        doc=re.compile(r"^\s*//[/!]"),
        panic=re.compile(r"\.unwrap\(\)|\.expect\(|\bpanic!|\btodo!|\bunimplemented!"),
        swallow=re.compile(r"\blet _ =|\.ok\(\);|Err\(_\)\s*=>|map_err\(\|_\|"),
        fallback=re.compile(r"\.unwrap_or(_default)?\("),
        parse_default=re.compile(r"\.parse(::<[^>]+>)?\(\)[^;]{0,40}\.unwrap_or"),
        func=re.compile(
            r"^\s*(pub(\([^)]*\))?\s+)?(async\s+)?(const\s+)?(unsafe\s+)?fn\s+(\w+)"
        ),
        test_attr=re.compile(r"#\[(tokio::)?test\]"),
        mock=re.compile(r"\b(mock|Mock|fake|Fake|stub|Stub)\w*"),
    ),
    "python": dict(
        comment=re.compile(r"^\s*#"),
        doc=re.compile(r'^\s*("""|\'\'\')'),
        panic=re.compile(r"\braise\s+NotImplementedError|\bassert\s+False"),
        swallow=re.compile(
            r"except\s*(Exception|BaseException)?\s*(as\s+\w+)?\s*:\s*(pass|continue|return\s*(None)?)\s*$"
        ),
        fallback=re.compile(
            r"\.get\([^)]*,\s*[^)]+\)|\bor\s+(\"\"|''|0|\[\]|\{\}|None)\b"
        ),
        parse_default=re.compile(
            r"except\s*(ValueError|TypeError)?[^:]*:\s*\w+\s*=\s*(0|0\.0|None|\"\")"
        ),
        func=re.compile(r"^(\s*)(async\s+)?def\s+(\w+)"),
        test_attr=re.compile(r"^\s*(async\s+)?def\s+test_\w+"),
        mock=re.compile(r"\b(mock|Mock|MagicMock|patch|fake|stub)\b"),
    ),
    "ts": dict(
        comment=re.compile(r"^\s*//(?!/)"),
        doc=re.compile(r"^\s*/\*\*|^\s*\*"),
        panic=re.compile(r"\bas\s+any\b|:\s*any\b|@ts-ignore|@ts-expect-error"),
        swallow=re.compile(
            r"catch\s*(\(\s*\w*\s*\))?\s*\{\s*\}|\.catch\(\s*\(\)\s*=>\s*(\{\s*\}|null|undefined)\s*\)"
        ),
        fallback=re.compile(
            r"\?\?\s*(\"\"|''|0|\[\]|\{\}|null|false)|\|\|\s*(\"\"|''|0|\[\]|\{\})"
        ),
        parse_default=re.compile(
            r"(parseInt|parseFloat|Number)\([^)]*\)\s*(\|\||\?\?)\s*0"
        ),
        func=re.compile(
            r"^\s*(export\s+)?(default\s+)?(async\s+)?function\s*\*?\s*(\w+)|^\s*(export\s+)?const\s+(\w+)\s*=\s*(async\s+)?\([^)]*\)\s*(:\s*[^=]+)?=>"
        ),
        test_attr=re.compile(r"^\s*(it|test)(\.\w+)?\(\s*['\"`]"),
        mock=re.compile(r"\b(jest\.mock|vi\.mock|sinon|mock\w*|fake\w*|stub\w*)\b"),
    ),
}
NARRATION = re.compile(
    r"(//|#)\s*(Now|First,|Next,|Then,|Finally,|Step \d|Here we|Let's|We (now|then|need to))\b"
)
TODO = re.compile(r"\b(TODO|FIXME|HACK|XXX)\b")
TEMPORAL = re.compile(
    r"(\d{3,}|_v\d+|[_-](new|old|final|fixed|copy|backup|tmp)\b|phase_?\d|step_?\d|part_?\d)",
    re.I,
)
ASSERT = re.compile(
    r"(\.(test|check|verify)\w*\(|\b(check|verify|assert)_\w+\()|\b(\w*(assert|eq)\w*!|assert\w*|panic!|matches!|expect\(|should\.|\.to(Be|Equal|Throw|Match|Have|Contain)\w*)"
)
WEAK = re.compile(
    r"(assert!?\(?\s*!?[\w.\[\]()&]*\.(is_ok|is_some|is_err|is_none|is_empty)\(\)\s*\)?|"
    r"assert\s+\w+\s+is\s+not\s+None\s*$|toBeDefined\(\)|toBeTruthy\(\))"
)


def lang_of(filename, langs):
    return next((lang for lang in langs if filename.endswith(EXT[lang])), None)


def source_files(repo, langs):
    """Yield (path, relpath, is_test, lang) for every file in one of `langs`."""
    for d, dirs, files in os.walk(repo):
        dirs[:] = sorted(x for x in dirs if x not in SKIP_DIRS)
        for f in sorted(files):
            lang = lang_of(f, langs)
            if lang and not re.search(r"[.-]min\.js$|\.bundle\.js$", f):
                p = os.path.join(d, f)
                rel = os.path.relpath(p, repo)
                parts = set(rel.split(os.sep)[:-1])
                is_test = bool(parts & TEST_DIRS) or re.search(
                    r"(^test_|_test\.|\.test\.|\.spec\.)", f
                )
                yield p, rel, bool(is_test), lang


def read(p):
    with open(p, encoding="utf-8", errors="replace") as fh:
        return fh.read().split("\n")


def production_lines(lines, lang):
    if lang == "rust":
        for i, line in enumerate(lines):
            if "#[cfg(test)]" in line:
                return lines[:i]
    return lines


def block_end(lines, start, lang):
    """Index of the last line of the function/test starting at `start`."""
    if lang == "python":
        indent = len(lines[start]) - len(lines[start].lstrip())
        j = start + 1
        while j < len(lines) and (
            not lines[j].strip() or len(lines[j]) - len(lines[j].lstrip()) > indent
        ):
            j += 1
        return j - 1
    depth, seen = 0, False
    for j in range(start, len(lines)):
        # Raw counting: braces inside string literals (JSON fixtures) are balanced in
        # practice, while stripping literals per line breaks on multi-line raw strings.
        code = re.sub(r"^\s*//.*", "", lines[j])
        depth += code.count("{") - code.count("}")
        seen = seen or "{" in code
        if seen and depth <= 0:
            return j
        if not seen and code.rstrip().endswith(";"):
            return j
    return len(lines) - 1


def git(repo, *args):
    r = subprocess.run(["git", "-C", repo, *args], capture_output=True, text=True)
    return r.stdout if r.returncode == 0 else ""


def git_metrics(repo, exts, out):
    log = git(
        repo,
        "log",
        "--no-merges",
        "--format=@@%H\t%ad\t%an\t%s\t%(trailers:unfold,separator=%x1f)",
        "--date=short",
        "--numstat",
    )
    commits = []
    for line in log.split("\n"):
        if line.startswith("@@"):
            h, date, author, subj, trailers = (line[2:].split("\t", 4) + [""])[:5]
            commits.append(
                dict(
                    date=date,
                    author=author,
                    subj=subj,
                    trailers=trailers,
                    add=0,
                    dele=0,
                )
            )
        elif line.count("\t") == 2 and commits:
            a, d, path = line.split("\t")
            if (
                a.isdigit()
                and path.endswith(exts)
                and not any(s in path.split("/") for s in SKIP_DIRS)
            ):
                commits[-1]["add"] += int(a)
                commits[-1]["dele"] += int(d)
    human = [
        c
        for c in commits
        if "[bot]" not in c["author"] and "renovate" not in c["author"].lower()
    ]
    out["GIT_COMMITS"] = len(human)
    ai = re.compile(
        r"co-authored-by:[^\x1f]*(claude|copilot|cursor|gpt|codex|gemini|aider|devin|windsurf|jules)",
        re.I,
    )
    if human:
        out["AI_TRAILER_COMMIT_PCT"] = round(
            100 * sum(bool(ai.search(c["trailers"])) for c in human) / len(human), 1
        )
    out["GIT_AUTHORS"] = len({c["author"] for c in human})
    if not human:
        return
    human.reverse()  # oldest first
    first = human[0]
    total_add = sum(c["add"] for c in human) or 1
    # A first commit holding 30%+ of all source ever added is an import of earlier work.
    snapshot = first["add"] > 0.3 * total_add and first["add"] > 5000
    out["SNAPSHOT_IMPORT"] = int(snapshot)
    out["FIRST_COMMIT_SRC_LINES"] = first["add"]
    rest = human[1:] if snapshot else human
    from datetime import date

    d0 = (
        date.fromisoformat(rest[0]["date"])
        if rest
        else date.fromisoformat(first["date"])
    )
    d1 = date.fromisoformat(human[-1]["date"])
    span = max((d1 - d0).days, 1)
    net = sum(c["add"] - c["dele"] for c in rest)
    out["GIT_SPAN_DAYS"] = span
    out["GIT_ACTIVE_DAYS"] = len({c["date"] for c in rest})
    out["POST_IMPORT_COMMITS"] = len(rest)
    # Agent loops commit many times a day; the human calibration repos make 3-5.
    out["COMMITS_PER_ACTIVE_DAY"] = round(len(rest) / max(out["GIT_ACTIVE_DAYS"], 1), 1)
    out["NET_SRC_LINES_MEASURED"] = net
    out["NET_SRC_LINES_PER_DAY"] = round(net / span)
    big = sum(c["add"] for c in rest if c["add"] > 2000)
    out["BIG_COMMIT_SHARE_PCT"] = round(
        100 * big / max(sum(c["add"] for c in rest), 1), 1
    )
    ver = re.compile(r"^(\S+\s+)?v?\d+\.\d+(\.\d+)?(\s.*)?$|^release\b", re.I)
    out["VERSION_ONLY_MSG_PCT"] = round(
        100 * sum(bool(ver.match(c["subj"])) for c in human) / len(human), 1
    )


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("repo")
    ap.add_argument(
        "--lang",
        default=",".join(EXT),
        help="comma-separated subset of rust,python,ts (default: all)",
    )
    ap.add_argument("--sample-dir")
    ap.add_argument("--out", help="write the KEY=VALUE metrics here instead of stdout")
    a = ap.parse_args()
    repo = os.path.abspath(a.repo)
    langs = [x.strip() for x in a.lang.split(",") if x.strip()]
    unknown = [x for x in langs if x not in EXT]
    if unknown:
        ap.error(f"unsupported --lang {','.join(unknown)}; choose from {','.join(EXT)}")
    out = {}
    lang_lines = defaultdict(int)

    prod_lines = comment = doc = narr = todo = panic = swallow = fallback = (
        parse_def
    ) = 0
    temporal_lines = 0
    file_sizes, func_lens, fallbacks, funcs = [], [], [], []
    tests = []
    windows = defaultdict(list)
    mock_refs = 0
    for p, rel, is_test, lang in source_files(repo, langs):
        L = LANG[lang]
        lines = read(p)
        # Tests (from every file: inline Rust test modules count too).
        for i, line in enumerate(lines):
            if L["test_attr"].search(line):
                start = i
                if lang == "rust":
                    # The fn line follows within a few attribute lines; a `fn $name` is a
                    # macro_rules! template, whose generated tests cannot be counted here.
                    while start < min(i + 6, len(lines)) and not re.search(
                        r"\bfn\s+\$?\w+", lines[start]
                    ):
                        start += 1
                    if start >= len(lines) or not re.search(
                        r"\bfn\s+\w+", lines[start]
                    ):
                        continue
                end = block_end(lines, start, lang)
                body = "\n".join(lines[start : end + 1])
                head = "\n".join(lines[max(i - 2, 0) : start + 1])
                n = len(ASSERT.findall(body))
                tests.append(
                    dict(
                        loc=f"{rel}:{i + 1}",
                        n=n,
                        weak=len(WEAK.findall(body)),
                        sp="should_panic" in head
                        or "pytest.raises" in body
                        or "toThrow" in body,
                        body=body,
                    )
                )
        mock_refs += (
            sum(1 for line in lines if L["mock"].search(line))
            if is_test or lang == "rust"
            else 0
        )
        if is_test:
            continue
        prod = production_lines(lines, lang)
        nonblank = [line for line in prod if line.strip()]
        n = len(nonblank)
        prod_lines += n
        lang_lines[lang] += n
        file_sizes.append((n, rel))
        if TEMPORAL.search(os.path.splitext(os.path.basename(rel))[0]):
            temporal_lines += n
        norm = []
        for i, line in enumerate(prod):
            s = line.strip()
            if not s:
                continue
            if L["doc"].search(line):
                doc += 1
                continue
            if L["comment"].search(line):
                comment += 1
                narr += bool(NARRATION.search(line))
                todo += bool(TODO.search(line))
                continue
            todo += bool(TODO.search(line))
            panic += bool(L["panic"].search(line))
            swallow += bool(L["swallow"].search(line))
            if L["fallback"].search(line):
                fallback += 1
                fallbacks.append(f"{rel}:{i + 1}: {s[:160]}")
            parse_def += bool(L["parse_default"].search(line))
            if not re.fullmatch(r"[{}()\[\];,]*", s):
                norm.append((i + 1, " ".join(s.split())))
        for k in range(len(norm) - 7):
            windows["\n".join(t for _, t in norm[k : k + 8])].append((rel, norm[k][0]))
        for i, line in enumerate(prod):
            m = L["func"].search(line)
            if m:
                end = block_end(prod, i, lang)
                length = end - i + 1
                func_lens.append(length)
                name = next(
                    g for g in reversed(m.groups()) if g and re.fullmatch(r"\w+", g)
                )
                funcs.append((length, f"{rel}:{i + 1} {name}"))

    kloc = max(prod_lines / 1000, 0.001)
    code_lines = max(prod_lines - comment - doc, 1)
    dup = {loc for locs in windows.values() if len(locs) > 1 for loc in locs}
    present = sorted(lang_lines, key=lambda k: -lang_lines[k])
    out["LANG"] = "+".join(present) or "-"
    out["LANG_SHARE"] = (
        ",".join(
            f"{k}:{round(100 * lang_lines[k] / max(prod_lines, 1))}" for k in present
        )
        or "-"
    )
    out.update(
        {
            "SRC_FILES": len(file_sizes),
            "SRC_LINES": prod_lines,
            "COMMENT_PCT": round(100 * (comment + doc) / prod_lines, 1)
            if prod_lines
            else 0,
            "INLINE_COMMENT_PCT": round(100 * comment / prod_lines, 1)
            if prod_lines
            else 0,
            "NARRATION_PER_KLOC": round(narr / kloc, 2),
            "TODO_PER_KLOC": round(todo / kloc, 2),
            "PANIC_PER_KLOC": round(panic / kloc, 2),
            "SWALLOW_PER_KLOC": round(swallow / kloc, 2),
            "FALLBACK_PER_KLOC": round(fallback / kloc, 2),
            "PARSE_DEFAULT_PER_KLOC": round(parse_def / kloc, 2),
            "DUP_WINDOW_PCT": round(100 * len(dup) / code_lines, 2),
            "TEMPORAL_NAMED_PCT": round(100 * temporal_lines / max(prod_lines, 1), 1),
            "FILES_OVER_2000": sum(1 for n, _ in file_sizes if n > 2000),
            "FUNCS": len(func_lens),
            "FUNC_MEDIAN_LINES": int(statistics.median(func_lens)) if func_lens else 0,
            "FUNCS_OVER_100_PER_KLOC": round(sum(x > 100 for x in func_lens) / kloc, 2),
            "FUNCS_OVER_300": sum(x > 300 for x in func_lens),
            "TESTS": len(tests),
            "TESTS_PER_KLOC": round(len(tests) / kloc, 2),
            "TEST_NO_ASSERT_PCT": round(
                100
                * sum(t["n"] == 0 and not t["sp"] for t in tests)
                / max(len(tests), 1),
                1,
            ),
            "TEST_WEAK_ONLY_PCT": round(
                100
                * sum(t["n"] > 0 and t["n"] == t["weak"] for t in tests)
                / max(len(tests), 1),
                1,
            ),
            "TEST_MEDIAN_ASSERTS": int(statistics.median([t["n"] for t in tests]))
            if tests
            else 0,
            "MOCK_REFS": mock_refs,
        }
    )

    # Docs: numeric test-count claims vs measured.
    claims = []
    for d, dirs, files in os.walk(repo):
        dirs[:] = [x for x in dirs if x not in SKIP_DIRS]
        for f in files:
            if f.lower().endswith(".md") and f.upper() != "CHANGELOG.MD":
                for line in read(os.path.join(d, f)):
                    for m in re.finditer(
                        r"\b(\d[\d,]{1,6})\s+(unit\s+|integration\s+)?tests\b", line
                    ):
                        claims.append(int(m.group(1).replace(",", "")))
    if claims and tests:
        c = max(claims)
        out["DOC_TEST_CLAIM"] = c
        out["DOC_TEST_DRIFT_PCT"] = round(100 * abs(c - len(tests)) / len(tests), 1)

    # Gates.
    wf = ""
    wdir = os.path.join(repo, ".github", "workflows")
    if os.path.isdir(wdir):
        for f in sorted(os.listdir(wdir)):
            wf += open(os.path.join(wdir, f), encoding="utf-8", errors="replace").read()
    for f in (".gitlab-ci.yml", ".pre-commit-config.yaml", "justfile", "Makefile"):
        if os.path.exists(os.path.join(repo, f)):
            wf += open(os.path.join(repo, f), encoding="utf-8", errors="replace").read()
    out["CI_LINT_STRICT"] = int(
        bool(
            re.search(
                r"clippy[^\n]*-D\s*warnings|ruff check|eslint[^\n]*--max-warnings[ =]0|mypy --strict|tsc --noEmit",
                wf,
            )
        )
    )
    out["CI_TEST"] = int(
        bool(
            re.search(
                r"(cargo|cross|\$\{\{\s*env\.CARGO\s*\}\})\s+(test|nextest)|pytest|npm (run )?test|vitest|jest|bun test|go test",
                wf,
            )
        )
    )
    out["DEP_POLICY"] = int(
        any(
            os.path.exists(os.path.join(repo, f))
            for f in (
                "deny.toml",
                ".cargo/audit.toml",
                "renovate.json",
                ".github/dependabot.yml",
                ".github/renovate.json",
                "osv-scanner.toml",
            )
        )
    )
    out["LOCKFILE"] = int(has_lockfile(repo))
    git_metrics(repo, tuple(e for x in langs for e in EXT[x]), out)
    # Tracked AI-tool instruction files (git ls-files: an untracked local .claude/ is not evidence).
    tracked = set(git(repo, "ls-files").split("\n"))
    ai_files = re.compile(
        r"^(CLAUDE\.md|AGENTS\.md|GEMINI\.md|\.cursorrules|\.windsurfrules|\.clinerules|\.aider[^/]*|PROMPT\.md|@?fix_plan\.md|\.github/copilot-instructions\.md|\.(cursor|claude|roo|kiro|windsurf)/)",
        re.I,
    )
    found = sorted({m.group(1) for f in tracked for m in [ai_files.match(f)] if m})
    out["AI_TOOL_FILES"] = len(found)
    out["AI_TOOL_FILE_LIST"] = ",".join(found) or "-"

    text = "".join(f"{k}={v}\n" for k, v in out.items())
    if a.out:
        with open(a.out, "w") as fh:
            fh.write(text)
    else:
        print(text, end="")

    if a.sample_dir:
        os.makedirs(a.sample_dir, exist_ok=True)

        def every_kth(items, n):
            step = max(len(items) // n, 1)
            return items[::step][:n]

        with open(os.path.join(a.sample_dir, "fallbacks.txt"), "w") as fh:
            fh.write("\n".join(every_kth(fallbacks, 20)) + "\n")
        with open(os.path.join(a.sample_dir, "tests.txt"), "w") as fh:
            for t in every_kth(tests, 8):
                fh.write(f"=== {t['loc']} ({t['n']} asserts)\n{t['body'][:1500]}\n\n")
        with open(os.path.join(a.sample_dir, "no_assert_tests.txt"), "w") as fh:
            for t in tests:
                if t["n"] == 0 and not t["sp"]:
                    fh.write(f"=== {t['loc']}\n{t['body'][:400]}\n\n")
        with open(os.path.join(a.sample_dir, "functions.txt"), "w") as fh:
            fh.write(
                "\n".join(
                    f"{n:5d} {where}" for n, where in sorted(funcs, reverse=True)[:10]
                )
                + "\n"
            )
            fh.write(
                "\nlargest files:\n"
                + "\n".join(
                    f"{n:5d} {r}" for n, r in sorted(file_sizes, reverse=True)[:10]
                )
                + "\n"
            )


if __name__ == "__main__":
    main()
