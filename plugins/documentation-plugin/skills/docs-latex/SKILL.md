---
name: docs-latex
description: Convert Markdown to LaTeX with TikZ and compile to PDF. Use when wanting a presentation-quality PDF, a professional report with diagrams, or print-ready documentation.
args: <file> [--no-compile] [--visualizations] [--report-type=roadmap|lifecycle|general]
allowed-tools: Bash(latexmk *), Bash(pdfinfo *), Bash(pdftoppm *), Bash(apt-get *), Bash(find *), Bash(which *), Read, Write, Edit, Grep, Glob, TodoWrite
argument-hint: path/to/document.md
disable-model-invocation: true
created: 2026-02-08
modified: 2026-12-22
reviewed: 2026-12-22
---

# Markdown to LaTeX Conversion

Convert Markdown documents to professional LaTeX with advanced typesetting, TikZ/PGFPlots visualizations, and PDF compilation.

## When to Use This Skill

| Use this skill when... | Use another skill when... |
|------------------------|--------------------------|
| Converting Markdown to presentation-quality PDF | Writing Markdown documentation (`/docs:generate`) |
| Creating reports with diagrams and visualizations | Simple text formatting |
| Generating print-ready strategic documents | Creating HTML documentation |
| Building lifecycle reports with charts and timelines | Syncing existing docs (`/docs:sync`) |

## Context

- Current directory: !`pwd`
- Available .md files: !`find . -maxdepth 2 -name '*.md' -not -name 'CHANGELOG.md' -not -name 'README.md'`

## Parameters

- `<file>`: Path to the Markdown source file (required)
- `--no-compile`: Generate `.tex` file only, skip PDF compilation
- `--visualizations`: Include TikZ/PGFPlots diagrams (timelines, charts, risk matrices)
- `--report-type`: Document structure preset
  - `roadmap`: Phase-based roadmap with timeline visualization
  - `lifecycle`: Project lifecycle with release charts and velocity graphs
  - `general`: Standard professional document (default)

## Execution

Execute this Markdown-to-LaTeX conversion workflow:

### Step 1: Analyze the Markdown source

Read the source Markdown file and extract:
- Document title and metadata
- Section hierarchy (map `#` levels to LaTeX chapters/sections)
- Tables, lists, code blocks, callout blocks, and blockquotes
- Priorities or status indicators for color-coded markers
- Numerical data suitable for visualization

### Step 2: Generate the LaTeX document

Create a `.tex` file adjacent to the source. Use the document preamble, color definitions, custom environments, and conversion rules from [REFERENCE.md](REFERENCE.md).

Apply the Markdown-to-LaTeX conversion rules:

| Markdown | LaTeX |
|----------|-------|
| `# Title` (the only one) | `\title{Title}` and `\maketitle`, then `\tableofcontents` |
| `## Section` | `\chapter{Section}` |
| `### Subsection` | `\section{Subsection}` |
| `**bold**` | `\textbf{bold}` |
| `*italic*` | `\textit{italic}` |
| `` `code` `` | `\texttt{code}` |
| `- item` | `\begin{itemize}\item ...\end{itemize}` |
| `1. item` | `\begin{enumerate}\item ...\end{enumerate}` |
| `> quote` | `\begin{tcolorbox}...\end{tcolorbox}` |
| `[text](url)` | `\href{url}{text}` |
| Tables | `booktabs` tables with `\toprule`, `\midrule`, `\bottomrule` |
| Code blocks | `\begin{lstlisting}...\end{lstlisting}` |
| `- [ ]` / `- [x]` | `$\square$` / `$\boxtimes$` (requires `amssymb`) |

In text, escape the LaTeX special characters (`& % $ # _ { } ~ ^ \`). Do not escape inside `lstlisting` or in the URL of `\href`; a `%` or `#` there needs `\%` or `\#` only when the link is inside another command's argument.

### Step 3: Add visualizations (when --visualizations or data suggests it)

Choose appropriate TikZ/PGFPlots visualizations based on document content. Use the visualization templates from [REFERENCE.md](REFERENCE.md):
- **Timeline** for roadmaps with phases
- **Bar/pie charts** for release or metric data
- **Risk matrix** for documents with risk/impact data
- **Test pyramid** for QA/testing documents

### Step 4: Compile to PDF

1. If `latexmk` is missing, install the toolchain. It takes about 2 GB, so ask first on
   the user's own machine:
   ```bash
   # Debian and Ubuntu
   apt-get install -y texlive-latex-extra texlive-fonts-recommended \
     texlive-fonts-extra texlive-science latexmk
   ```
   On macOS, install MacTeX (Homebrew cask `mactex-no-gui`).
2. Compile. `latexmk` repeats the run until the references are stable:
   ```bash
   latexmk -pdf -interaction=nonstopmode -halt-on-error DOCUMENT.tex
   ```
3. If compilation fails, read the first line that starts with `!` in `DOCUMENT.log`, and
   check [REFERENCE.md](REFERENCE.md#compilation-troubleshooting).
4. Look at the pages. A document can compile and still have labels that overlap or text
   outside the margin:
   ```bash
   pdftoppm -r 60 -png DOCUMENT.pdf page
   ```
   Read the images of the pages with figures and tables.

### Step 5: Clean up repository artifacts

Remove the build files with `latexmk -c DOCUMENT.tex`, which keeps the PDF. If the document stays in the repository, add the artifacts to `.gitignore` if not already present: `*.aux`, `*.log`, `*.out`, `*.toc`, `*.lof`, `*.lot`, `*.fls`, `*.fdb_latexmk`, `*.synctex.gz`, `*.bbl`, `*.blg`, `*.nav`, `*.snm`, `*.vrb`.

## Post-actions

1. Report the output PDF path, page count, and file size
2. Summarize what visualizations were generated
3. List any compilation warnings that may need attention
4. Suggest the `.gitignore` additions if not already present

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Check LaTeX installed | `which latexmk` |
| Compile | `latexmk -pdf -interaction=nonstopmode -halt-on-error FILE.tex` |
| Errors | search `FILE.log` for lines that start with `!` |
| Text outside the margin | search `FILE.log` for `Overfull` |
| Page count and size | `pdfinfo FILE.pdf` |
| Remove build files | `latexmk -c FILE.tex` |

For detailed LaTeX patterns, TikZ templates, and package reference, see [REFERENCE.md](REFERENCE.md).
