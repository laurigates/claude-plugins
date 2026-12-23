---
description: Initialize a new LangChain TypeScript project. Use when starting an LLM-powered app, scaffolding an AI agent project, or setting up LangChain from scratch.
args: "[project-name]"
allowed-tools: Bash(bun add *), Bash(npm install *), Bash(npx tsc --noEmit), Bash(node --version *), Bash(which bun *), Bash(mkdir *), Read, Write, Edit
argument-hint: my-agent-project
disable-model-invocation: true
created: 2026-01-08
modified: 2026-12-23
reviewed: 2026-12-23
name: langchain-init
---

# /langchain:init

Initialize a new LangChain TypeScript project with optimal configuration for building AI agents.

## When to Use This Skill

| Use this skill when... | Use a sibling skill instead when... |
|---|---|
| Scaffolding a brand-new LangChain TypeScript project from scratch | Adding LangChain to an existing project — use `langchain-development` |
| Generating boilerplate, dependencies, and starter config | Building stateful graph workflows — use `langgraph-agents` |
| Setting up the canonical project layout the other skills assume | Building hierarchical orchestrators — use `deep-agents` |

## Context

Detect the environment:
- `node --version` - Node.js version (LangChain needs 22 or later)
- `which bun` - Check if Bun is available

## Parameters

| Parameter | Description | Default |
|-----------|-------------|---------|
| `project-name` | Name of the project directory | Required |

## Execution

### 1. Create Project Directory

```bash
mkdir -p "$0/src" && cd "$0"
```

Run the remaining steps inside this directory.

### 2. Create package.json

Write `package.json`, with the project's name filled in. `"type": "module"` is
required: without it the example's top-level `await` does not compile.

```json
{
  "name": "<project-name>",
  "version": "0.1.0",
  "private": true,
  "type": "module",
  "scripts": {
    "dev": "tsx watch --env-file=.env src/agent.ts",
    "start": "tsx --env-file=.env src/agent.ts",
    "build": "tsc",
    "typecheck": "tsc --noEmit"
  }
}
```

### 3. Install Dependencies

Core packages:
```bash
# Package manager: bun or npm
bun add langchain @langchain/core @langchain/langgraph zod
bun add @langchain/openai  # Default model provider

# Dev dependencies
bun add -d typescript @types/node tsx
```

Without Bun, run the same installs with `npm install` (`npm install -D` for the
dev dependencies).

### 4. Create TypeScript Config

Create `tsconfig.json`:
```json
{
  "compilerOptions": {
    "target": "ES2022",
    "module": "NodeNext",
    "moduleResolution": "NodeNext",
    "esModuleInterop": true,
    "strict": true,
    "skipLibCheck": true,
    "types": ["node"],
    "rootDir": "src",
    "outDir": "dist",
    "declaration": true
  },
  "include": ["src/**/*"],
  "exclude": ["node_modules", "dist"]
}
```

### 5. Create Example Agent

Create `src/agent.ts`:
```typescript
import { ChatOpenAI } from "@langchain/openai";
import { createAgent, tool } from "langchain";
import { z } from "zod";

// Example tool
const greetTool = tool(
  async ({ name }) => `Hello, ${name}!`,
  {
    name: "greet",
    description: "Greet someone by name",
    schema: z.object({
      name: z.string().describe("The name to greet"),
    }),
  }
);

// Create the agent
const model = new ChatOpenAI({
  model: process.env.OPENAI_MODEL ?? "<current-model-id>",
});

export const agent = createAgent({
  model,
  tools: [greetTool],
});

// Run if executed directly
if (import.meta.url === `file://${process.argv[1]}`) {
  const result = await agent.invoke({
    messages: [{ role: "user", content: "Say hello to Claude" }],
  });
  console.log(result.messages[result.messages.length - 1].content);
}
```

Replace `<current-model-id>` with a model from the provider's current list.

### 6. Create Environment Template

Create `.env.example`:
```bash
# OpenAI (default)
OPENAI_API_KEY=sk-...

# Optional: Anthropic
# ANTHROPIC_API_KEY=sk-ant-...

# Optional: LangSmith tracing
# LANGSMITH_TRACING=true
# LANGSMITH_API_KEY=lsv2_...
# LANGSMITH_PROJECT=my-project
```

### 7. Create .gitignore

```
node_modules/
dist/
.env
*.log
```

### 8. Verify

```bash
npx tsc --noEmit
```

## Post-Actions

1. Display success message with next steps:
   - Copy `.env.example` to `.env` and add API key
   - Start it with the `dev` script (bun or npm)
   - Check LangChain docs for more examples

2. Suggest installing additional model providers if needed:
   - `@langchain/anthropic` for Claude
   - `@langchain/google-genai` for Gemini
