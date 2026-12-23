#!/usr/bin/env bash
# Behaviour test for git-issue-converge's classify.workflow.js, run against a
# stub runtime (run-classify.mjs). It pins what the template generalised from a
# one-off 188-issue convergence classification:
#   - repositories, clone paths and issues come from args (a flat list cut into
#     chunks of 40, explicit chunks, or chunk names in an issue file the agents
#     read); no owner or session path is hardcoded;
#   - one classifier per chunk, and one skeptic per chunk that has a close or
#     fold verdict; an overturned verdict takes the corrected bucket (or
#     needs_person), and a closure with no check is reported unverified;
#   - a dead classifier is a missing chunk, a dropped issue is unclassified, and
#     a row outside its chunk is dropped;
#   - over the cap, below the floor, a repository with no clone, an unparseable
#     reference and malformed input all abort with zero agents.
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
wf="$here/../../workflows/classify.workflow.js"

command -v node >/dev/null || { echo "SKIP: node not installed"; exit 0; }
[[ -f "$wf" ]] || { echo "FAIL template missing: $wf"; exit 1; }

node "$here/run-classify.mjs" "$wf"
