---
name: blog-post
description: Create a blog post via guided prompts with git context auto-populated. Use when writing a quick update, retrospective, tutorial, deep dive, or devlog entry.
args: "[type] [--project <name>] [--title <title>]"
allowed-tools: Read, Write, Edit, Grep, Glob, Bash(git log *), Bash(git remote -v), Bash(git remote get-url *), Bash(git rev-list *), Bash(git branch --show-current), Bash(find *), Bash(date *), TodoWrite, AskUserQuestion
argument-hint: "[quick-update|project-update|retrospective|tutorial|deep-dive] [--project <name>] [--title <title>]"
disable-model-invocation: true
created: 2026-01-10
modified: 2026-12-23
reviewed: 2026-12-23
---

# /blog:post

Create a blog post about your work with minimal friction. Gathers context automatically and provides structured templates to reduce blank-page anxiety.

## When to Use This Skill

| Use this skill when... | Use alternative when... |
|------------------------|--------------------------|
| Capturing work quickly into a blog post | Project documentation -> `documentation-plugin:docs-generate` |
| Want templates to reduce blank-page anxiety | Only the style guide and templates, no new file -> `blog-plugin:blog-post-writing` |
| Need git context auto-populated | |

## Context

- Blog directory: !`find . -maxdepth 2 -type d \( -path ./blog -o -path ./posts -o -path ./_posts -o -path ./content/blog -o -path ./content/posts \)`
- Git remotes: !`git remote -v`
- Commits in the last 7 days: !`git rev-list --count --since="7 days ago" HEAD`
- Current branch: !`git branch --show-current`

## Parameters

Parse `$ARGUMENTS` for:

- `type`: Post type (quick-update, project-update, retrospective, tutorial, deep-dive)
  - If not provided, ask user to select
- `--project <name>`: Specify project name (default: detected from git)
- `--title <title>`: Specify post title (default: ask user)

## Execution

Execute this blog post creation workflow:

### Step 1: Gather context

Detect project name and recent git history:

1. Read recent commits: `git log --since="7 days ago" --max-count=10 --format="%h %s"`
2. Take the project name from `git remote get-url origin` (last path segment without `.git`), or from the directory name when there is no remote
3. If blog directory doesn't exist, ask where to save posts

### Step 2: Determine post type

If the type argument is missing, ask with AskUserQuestion. It takes at most four options, so offer the four likeliest for this work and name the fifth in the question; the user can type it as "Other". The five types:

- Quick Update (5-15 min)
- Project Update (20-45 min)
- Retrospective (45-90 min)
- Tutorial (1-3 hours)
- Deep Dive (2-5 hours)

### Step 3: Ask targeted questions based on post type

For each type, ask 1-2 focused questions:
- Quick Update: "What did you just do?"
- Project Update: "Main accomplishment?" and "What was interesting?"
- Retrospective: "What period/project?" and "One thing to remember?"
- Tutorial: "What are you teaching?" and "Why document this?"
- Deep Dive: "What topic?" and "Key insight to share?"

### Step 4: Generate post file

1. Save in the blog directory from the context, or the path the user gave in Step 1
2. Generate filename: `YYYY-MM-DD-<slugified-title>.md`
3. Create file with frontmatter:
   - `title`: The title, in double quotes (an unquoted colon breaks the YAML)
   - `date`: Today
   - `project`: Detected or specified
   - `type`: Selected type
   - `status`: draft
4. Pre-fill the sections of that type's template in `blog-plugin:blog-post-writing` with placeholders, and add the git context as HTML comments

### Step 5: Offer writing assistance

Ask what user would like to do:
- "Help me write it" → Walk through each section interactively
- "I'll write it myself" → Show filepath
- "Add more context" → Pull more git history and files for reference

### Step 6: Finalize post

1. Present review checklist (title, content, tags, next steps)
2. Ask: "Is this post ready to publish?" (draft or published)
3. Output summary with file path and quick actions

## Agentic Optimizations

| Context | Command |
|---------|---------|
| Remote URL for the project name | `git remote get-url origin` |
| Recent commits | `git log --since="7 days ago" --max-count=10 --format="%h %s"` |
| Current date | `date +%Y-%m-%d` |
| Commits of the last 24 hours | `git log --since="1 day ago" --format="- %s"` |

## Quick Reference

| Post Type | Time | Use Case |
|-----------|------|----------|
| Quick Update | 5-15 min | Small wins, log entries |
| Project Update | 20-45 min | Milestone, feature complete |
| Retrospective | 45-90 min | Reflection on period/project |
| Tutorial | 1-3 hours | Teach how to do something |
| Deep Dive | 2-5 hours | Explain complex concepts |
