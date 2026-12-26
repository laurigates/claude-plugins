---
created: 2026-06-29
modified: 2026-12-24
reviewed: 2026-12-23
name: cargo-worktree-builds
description: "Compile Rust deps once for parallel git-worktree agents by seeding each worktree's CARGO_TARGET_DIR from one pre-warmed dir. Use when worktrees run cargo concurrently or rebuild deps N times."
user-invocable: false
allowed-tools: Bash(printenv CARGO_TARGET_DIR), Bash(git worktree list *), Bash(find *), Bash(mkdir *), Bash(du *), Bash(cargo build *), Bash(cargo test *), Bash(cargo clippy *), Bash(just check *), Read
---

# cargo-worktree-builds - Dependency Builds for Parallel Worktree Agents

When you fan out parallel agents into separate `git worktree`s of a Rust repo
(one per issue/feature), each worktree builds into its **own** `target/` by
default, so every worktree pays the full cold dependency build (minutes for a
project with hundreds of crates).

Compile the dependencies once into a **seed** dir, then give every worktree its
own copy of it. Do not point the worktrees at one shared `CARGO_TARGET_DIR`:
cargo then reports one worktree's build and test results for another
([When Not to Share](#when-not-to-share)).

## When to Use This Skill

| Use this skill when... | Use X instead when... |
|------------------------|-----------------------|
| Dispatching parallel agents into multiple git worktrees of one Rust repo | A single working tree — the default `target/` is already optimal |
| `cargo`/`clippy`/`test` is rebuilding the same deps in each worktree | Caching deps in **CI** — use `Swatinem/rust-cache@v2` (see cargo-llvm-cov) |
| A worktree's tests pass or fail in a way its source does not explain | Speeding up a single build — use a faster linker / `cargo check` |
| Coordinating a multi-worktree wave (see agent-patterns-plugin) | Cross-machine sharing — use `sccache`, not a copied dir |

## Context

- Cargo.toml present: !`find . -maxdepth 1 -name 'Cargo.toml'`
- CARGO_TARGET_DIR (empty: each worktree uses its own `./target`): !`printenv CARGO_TARGET_DIR || true`
- Active git worktrees: !`git worktree list`

## The Pattern

Replace `<repo>` and `<worktree>` in each command. Shell variables do not
survive from one Bash call to the next, so the paths are written out.

### Step 1: Build the seed once, before dispatching agents

Put it **outside** any worktree and on the same disk as the copies. Build with
the commands the agents will run: `cargo test` and `cargo clippy` compile
dependencies in other configurations than a plain `cargo build`.

```bash
mkdir -p "$HOME/.cache/<repo>-target"
CARGO_TARGET_DIR="$HOME/.cache/<repo>-target/seed" cargo test --workspace --no-run
CARGO_TARGET_DIR="$HOME/.cache/<repo>-target/seed" cargo clippy --workspace --all-targets
```

### Step 2: Remove the workspace's own crates from the seed

What is left is dependencies only, so no worktree can mistake the seed's build
of a workspace crate for its own:

```bash
CARGO_TARGET_DIR="$HOME/.cache/<repo>-target/seed" cargo clean --workspace
```

On cargo older than 1.93, name each member: `cargo clean -p <member>`.

### Step 3: Copy the seed for each worktree

```bash
cp -a --reflink=auto "$HOME/.cache/<repo>-target/seed" "$HOME/.cache/<repo>-target/<worktree>"
```

`--reflink=auto` (GNU `cp`) shares the disk blocks on btrfs and XFS and makes a
full copy elsewhere; on macOS/APFS use `cp -Rpc`. Do not hard-link the copies
(`cp -l`): a build that writes a file in place would change it for all of them.

### Step 4: Every command in a worktree uses that worktree's dir

```bash
CARGO_TARGET_DIR="$HOME/.cache/<repo>-target/<worktree>" just check     # fmt + clippy + test
CARGO_TARGET_DIR="$HOME/.cache/<repo>-target/<worktree>" cargo test
```

Brief each agent with its exact prefix. The first build compiles only the
workspace's own crates.

## When Not to Share

Never share one target dir between worktrees for anything whose verdict you
report (build, clippy, tests). Give each worktree its own `CARGO_TARGET_DIR`.

Cargo identifies a workspace crate by its path inside the workspace, so the
same crate in two worktrees gets the same artifact. It decides whether that
artifact is current by comparing file times: when worktree A's sources are
older than worktree B's build, cargo prints `Finished` without compiling and
runs **B's** binary. Checked with cargo 1.97, one build after the other:

| Worktree A, after B has built into the same dir | Result |
|---|---|
| `cargo test`, with a test in A that must fail | B's test binary runs, exit 0 |
| Running the program in an unmodified worktree | Prints B's output |
| A calls a function that only B's copy of a non-leaf crate has | Compiles and runs |
| A calls a method that B's copy of a non-leaf crate lacks | `no method named X found`, though A's source has it |

The first two need only a leaf crate to differ. Cargo's build lock does not
help: it stops simultaneous writes, not reuse of the other worktree's result.
`touch`ing the sources before a build helps only until a peer builds again.

A brief for agents that already share a dir must carry the stale-rlib gotcha:
an isolated "method not found", or a pass, right after a peer build may be the
peer's crate. Re-run the gate in a private dir before believing either.

### sccache instead of copies

When N copies of the dependencies do not fit on the disk, start each worktree
with an empty target dir and let `sccache` supply the dependency builds:

```bash
CARGO_TARGET_DIR="$HOME/.cache/<repo>-target/<worktree>" RUSTC_WRAPPER=sccache just check
```

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Build the seed | `CARGO_TARGET_DIR="$HOME/.cache/<repo>-target/seed" cargo test --workspace --no-run` |
| Keep only dependencies in it | `CARGO_TARGET_DIR="$HOME/.cache/<repo>-target/seed" cargo clean --workspace` |
| Copy for a worktree | `cp -a --reflink=auto "$HOME/.cache/<repo>-target/seed" "$HOME/.cache/<repo>-target/<worktree>"` |
| Per-worktree gate | `CARGO_TARGET_DIR="$HOME/.cache/<repo>-target/<worktree>" just check` |
| Inspect cache size | `du -sh "$HOME/.cache/<repo>-target"` |

## Quick Reference

| Knob | Effect |
|------|--------|
| `CARGO_TARGET_DIR` (env) | Redirects **all** build output to the given path |
| `build.target-dir` in `.cargo/config.toml` | Per-repo equivalent. A committed absolute path makes every worktree share one dir, so check for it before dispatching |
| cargo build lock | Serializes builds in one target dir; with private dirs the builds run at the same time, so limit each with `-j` when CPU or memory is short |

## Relationship to Parallel-Agent Dispatch

This is the Rust-specific build-isolation companion to the worktree fan-out
patterns in `agent-patterns-plugin` (`parallel-agent-dispatch`,
`wave-based-dispatch`): those cover git/branch isolation and orchestrator-owned
shared files; this covers the build cache. Build the seed in the orchestrator,
then hand every agent its own `CARGO_TARGET_DIR=…` prefix.
