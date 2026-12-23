#!/usr/bin/env bash
# filter-harper-hits.sh -- drop harper hits that fire on Markdown structure, not
# on prose. Reads `harper-cli lint --format compact` lines on stdin and prints
# the ones to keep.
#
# Usage: harper-cli lint --format compact ... FILE... | filter-harper-hits.sh FILE...
#
# Dropped: Capitalization::SentenceCapitalization on a list item (`-`, `*`, `+`
# or `N.` marker, any indent) whose first token after the marker starts with
# `**` or a backtick, e.g. `- **pre-commit:** adds ...`. Harper reads the label
# as the start of a lowercase sentence, so on a ticket or PR body every
# label-led bullet is a candidate and the real ones are lost in them (#3990).
# Every other rule on such a line, and the same rule on any other line, is kept.
#
# Each hit names its file and line (`FILE:LINE:COL: Rule: message`). harper-cli
# 3.x prints the file's basename, not the path it was given, so the FILE
# arguments (the files harper scanned) map a hit back to its source. A hit is
# kept when its file cannot be resolved to exactly one readable file.

set -uo pipefail

awk '
    BEGIN {
        for (i = 1; i < ARGC; i++) {
            p = ARGV[i]
            b = p; sub(/.*\//, "", b)
            if (b in by_base && by_base[b] != p) ambiguous[b] = 1
            by_base[b] = p
            given[p] = 1
            delete ARGV[i]
        }
    }
    function resolve(f,    b) {
        b = f; sub(/.*\//, "", b)
        if (b in ambiguous) return ""
        if (f in given) return f
        if (b in by_base) return by_base[b]
        return ""
    }
    function load(f,    line, n) {
        if (f in loaded) return
        loaded[f] = 1
        n = 0
        while ((getline line < f) > 0) src[f, ++n] = line
        close(f)
    }
    {
        if (!match($0, /:[0-9]+:[0-9]+: /)) { print; next }
        file = resolve(substr($0, 1, RSTART - 1))
        loc = substr($0, RSTART + 1, RLENGTH - 2)
        rule = substr($0, RSTART + RLENGTH)
        split(loc, parts, ":")
        lineno = parts[1] + 0
        if (rule !~ /^([A-Za-z]+::)?SentenceCapitalization:/) { print; next }
        if (file == "") { print; next }
        load(file)
        if (!((file, lineno) in src)) { print; next }
        if (src[file, lineno] ~ /^[ \t]*([-*+]|[0-9]+\.)[ \t]+(\*\*|`)/) next
        print
    }
' "$@"
