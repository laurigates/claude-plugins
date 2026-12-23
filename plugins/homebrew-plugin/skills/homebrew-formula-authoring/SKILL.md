---
created: 2026-12-04
modified: 2026-12-23
reviewed: 2026-12-23
name: homebrew-formula-authoring
description: "Homebrew formula Ruby: binary and source formulas, depends_on, test do, livecheck. Use when writing, fixing or reviewing a formula for a tap."
user-invocable: false
allowed-tools: Bash(brew audit *), Bash(brew style *), Bash(brew install *), Bash(brew test *), Bash(brew livecheck *), Bash(brew linkage *), Bash(brew fetch *), Bash(shasum -a 256 *), Read, Write, Edit, Grep, Glob
---

# Homebrew Formula Authoring

A formula is a Ruby class that says where to download a release, how to
install it, what it needs at run time, and how to prove it works. The same
format serves a personal tap and homebrew-core; core adds acceptance policy on
top (`homebrew-plugin:homebrew-core-eligibility`).

## When to Use This Skill

| Use this skill when... | Use instead when... |
|------------------------|---------------------|
| Writing or reviewing a formula's Ruby | Creating the tap repository or its CI: `homebrew-plugin:homebrew-tap` |
| Choosing binary vs source install | Updating formulae automatically on release: `homebrew-plugin:homebrew-publish-from-ci` |
| Declaring dependencies, a `test do` block, `livecheck` | Generating the formula from a Rust release: `rust-plugin:cargo-dist` |

## Binary or source

| Install style | Fits | Notes |
|---------------|------|-------|
| **Binary** (prebuilt release archives) | A personal tap fed by cargo-dist, GoReleaser or a vendor release | One `url` + `sha256` per OS/arch. Not accepted in homebrew-core |
| **Source** (build in the formula) | homebrew-core, or a tap that wants bottles | Needs every build dependency declared and a reproducible build |

### Binary formula

```ruby
class Mytool < Formula
  desc "One-line description, no leading article"
  homepage "https://github.com/<owner>/mytool"
  license "MIT"

  on_macos do
    on_arm do
      url "https://github.com/<owner>/mytool/releases/download/v1.4.0/mytool-aarch64-apple-darwin.tar.xz"
      sha256 "<sha256>"
    end
    on_intel do
      url "https://github.com/<owner>/mytool/releases/download/v1.4.0/mytool-x86_64-apple-darwin.tar.xz"
      sha256 "<sha256>"
    end
  end
  on_linux do
    on_intel do
      url "https://github.com/<owner>/mytool/releases/download/v1.4.0/mytool-x86_64-unknown-linux-gnu.tar.xz"
      sha256 "<sha256>"
    end
  end

  def install
    bin.install "mytool"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/mytool --version")
  end
end
```

`brew` reads the version from the URL, and `brew audit` rejects a `version` line
that repeats it ("redundant with version scanned from URL"). dist writes that
line into its generated formulas, so for those run
`brew audit --except=version` or expect the finding.

Compute each checksum from the published asset, never from a local build:
`curl -fsSL <url> | shasum -a 256`, or `brew fetch --formula <formula>` after
editing, which reports a mismatch. An arch with no `url` simply cannot install;
`brew` says so.

cargo-dist's generated formulas define a `BINARY_ALIASES` hash and an
`install_binary_aliases!` helper that symlinks extra names per target. Keep
both when hand-editing such a formula, or the aliases disappear on the next
install. Regenerating from dist is safer than editing.

### Source formula: Rust

```ruby
class Mytool < Formula
  desc "One-line description"
  homepage "https://github.com/<owner>/mytool"
  url "https://github.com/<owner>/mytool/archive/refs/tags/v1.4.0.tar.gz"
  sha256 "<sha256>"
  license "MIT"

  depends_on "rust" => :build

  def install
    system "cargo", "install", *std_cargo_args
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/mytool --version")
  end
end
```

`std_cargo_args` passes `--locked`, `--root` and `--path .`; for a workspace
member use `*std_cargo_args(path: "crates/mytool")`. `--locked` means the tag
must ship a `Cargo.lock`.

### Source formula: CMake with pinned dependencies

For a C/C++ project, depend on homebrew-core formulae for libraries core
already has, and vendor the rest as checksummed `resource` blocks so the build
never fetches a moving branch. Example shape for a CPU-only build of a
photogrammetry tool that would otherwise pull CUDA:

```ruby
  depends_on "cmake" => :build
  depends_on "boost"
  depends_on "eigen"
  depends_on "opencv"

  resource "vcglib" do
    url "https://github.com/cnr-isti-vclab/vcglib/archive/refs/tags/<tag>.tar.gz"
    sha256 "<sha256>"
  end

  def install
    resource("vcglib").stage(buildpath/"vcglib")
    args = %W[-DVCG_ROOT=#{buildpath}/vcglib -DOpenMVS_USE_CUDA=OFF]
    system "cmake", "-S", ".", "-B", "build", *args, *std_cmake_args
    system "cmake", "--build", "build"
    system "cmake", "--install", "build"
  end
```

Turn optional GPU or GUI features off explicitly with `-D…=OFF`, so the
result does not depend on what happens to be installed on the build machine.

## Dependencies

| Declaration | Meaning |
|-------------|---------|
| `depends_on "x" => :build` | Needed only to build; not installed for bottle users |
| `depends_on "x"` | Needed at run time |
| `depends_on "x" => :test` | Needed only by `test do` |
| `uses_from_macos "zlib"` | Provided by macOS, a formula on Linux |
| `depends_on macos: :ventura` | Minimum macOS |

Declare every **runtime tool** the program shells out to (`git`, `ffmpeg`,
`gh`). cargo-dist's Homebrew installer adds `depends_on` only for libraries
the binary links against, never for tools it runs at run time, so a dist
formula needs those lines added through dist's config
(`rust-plugin:cargo-dist` § Limits) or the program fails on first use on a
clean machine. `brew linkage <formula>` lists what the installed binary links,
which settles the library half; the tool half comes from reading the code.

## `test do`

The test runs in a temporary directory after install. Make it exercise real
behaviour, not just that the file exists:

- `--version` matching `version.to_s` is the floor.
- Better: run a subcommand on a small input written in the test
  (`(testpath/"in.txt").write "…"`) and assert on its output.
- No network, no writes outside `testpath`, finishes in seconds.

## `livecheck`

`brew livecheck <formula>` finds the newest upstream version. A GitHub
release `url` is checked by default; add a block only when the default picks
the wrong thing:

```ruby
  livecheck do
    url :stable
    strategy :github_latest
  end
```

homebrew-core requires a working `livecheck` that does not `skip`.

## Verify

`brew` refuses to load a formula from an untrusted tap, including one you just
generated yourself, so `audit`, `livecheck` and `test` fail until it is
trusted:

```bash
brew trust --formula <tap>/<formula>
```

| Check | Command |
|-------|---------|
| Policy and style | `brew audit --strict --online <tap>/<formula>` |
| Ruby style | `brew style <tap>` |
| Build from source | `brew install --build-from-source <tap>/<formula>` |
| Test block | `brew test <tap>/<formula>` |
| Version detection | `brew livecheck <tap>/<formula>` |
