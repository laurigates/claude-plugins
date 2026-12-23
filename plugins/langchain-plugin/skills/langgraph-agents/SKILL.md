---
name: langgraph-agents
description: LangGraph stateful AI agents with graph-based workflows. Use when creating state-machine agents with checkpoints, human-in-the-loop, streaming execution, or subgraph composition.
user-invocable: false
allowed-tools: Read, Write, Edit, Grep, Glob, TodoWrite, Bash(uv *)
created: 2026-01-08
modified: 2026-12-22
reviewed: 2026-12-22
---

# LangGraph Agents

## When to Use This Skill

| Use this skill when... | Use a sibling skill instead when... |
|---|---|
| Building stateful agents as graphs of nodes/edges with checkpointing | Writing simple LCEL chains without state — use `langchain-development` |
| Adding human-in-the-loop approval, streaming, or time-travel debugging | Doing basic tool binding without a graph — use `langchain-development` |
| Composing multi-agent systems as subgraphs | Needing hierarchical planning + file-system context — use `deep-agents` |
| Wiring graphs into an initialised project | Scaffolding a brand-new project — use `langchain-init` (`/langchain:init`) |

## Core Expertise

LangGraph is a low-level orchestration framework for stateful agents:
- Graph-based workflow definition (nodes and edges)
- Durable execution with checkpointing
- Human-in-the-loop interactions
- Short-term and long-term memory
- Streaming and time-travel debugging
- LangSmith observability integration

The examples are for JavaScript LangGraph 1.8 and LangChain 1.6.

## Installation

```bash
npm install @langchain/langgraph @langchain/core zod
npm install langchain               # createAgent, tool
npm install @langchain/openai       # or your model provider

# Persistent checkpointers
npm install @langchain/langgraph-checkpoint-sqlite     # one machine
npm install @langchain/langgraph-checkpoint-postgres   # production
```

## Graph Fundamentals

### State Definition

```typescript
import { StateSchema, MessagesValue, StateGraph, START, END } from "@langchain/langgraph";
import * as z from "zod";

const State = new StateSchema({
  // Appends messages, and replaces one that has the same id
  messages: MessagesValue,
  currentStep: z.string().default("start"), // no reducer: the last write wins
});
```

`Annotation.Root` still works. For messages in it, use `messagesStateReducer` rather than
`[...prev, ...next]`: plain appending cannot update or remove a message.

### Basic Graph

```typescript
import { ToolNode, toolsCondition } from "@langchain/langgraph/prebuilt";

const graph = new StateGraph(State)
  .addNode("agent", agentNode)
  .addNode("tools", new ToolNode(tools))
  .addEdge(START, "agent")
  .addConditionalEdges("agent", toolsCondition, ["tools", END])
  .addEdge("tools", "agent")
  .compile();
```

A node that nothing leads to fails at `compile()`.

### Nodes

```typescript
import type { GraphNode } from "@langchain/langgraph";

const modelWithTools = model.bindTools(tools);

// A node receives the state and returns only the fields it changes
const agentNode: GraphNode<typeof State> = async (state) => {
  const response = await modelWithTools.invoke(state.messages);
  return { messages: [response] };
};
```

`ToolNode` runs the tool calls of the last message in parallel and returns a
`ToolMessage` for each, including for a tool that throws.

### Conditional Edges

```typescript
import { AIMessage } from "@langchain/core/messages";

// What toolsCondition does; write your own for other routes
function routeAgent(state: typeof State.State) {
  const last = state.messages.at(-1);
  return AIMessage.isInstance(last) && last.tool_calls?.length ? "tools" : END;
}

// On the builder, before compile(). The third argument lists the possible targets.
builder.addConditionalEdges("agent", routeAgent, ["tools", END]);
```

## Prebuilt Agent

Use this when the loop is only "model, tools, repeat". `createReactAgent` from
`@langchain/langgraph/prebuilt` is deprecated in favour of it.

```typescript
import { createAgent } from "langchain";

const agent = createAgent({
  model: "openai:<model-id>", // or a chat model instance
  tools: [searchTool, calculatorTool],
  systemPrompt: "You are a helpful research assistant.",
});

const result = await agent.invoke({
  messages: [{ role: "user", content: "What's the weather in NYC?" }],
});
```

The agent is itself a LangGraph graph: it takes a `checkpointer`, streams, and can be a
node in another graph. Approval, summarization and retries are `middleware`.

## Agentic Optimizations

| Context | Pattern |
|---------|---------|
| Quick iteration | Use `MemorySaver` for development |
| Production | `PostgresSaver`; `SqliteSaver` for one local process |
| Debug state | `await graph.getState(config)` |
| Time travel | `for await (const s of graph.getStateHistory(config))` |
| Trace execution | `LANGSMITH_TRACING=true` and `LANGSMITH_API_KEY` |
| Reduce tokens | Stream updates, not full state |
| Human approval | `interrupt()` in the node, resume with `new Command({ resume })` |

## Quick Reference

### Core Imports

| Import | Package |
|--------|---------|
| `StateGraph`, `StateSchema`, `MessagesValue`, `START`, `END` | `@langchain/langgraph` |
| `MemorySaver`, `interrupt`, `Command`, `isInterrupted` | `@langchain/langgraph` |
| `ToolNode`, `toolsCondition` | `@langchain/langgraph/prebuilt` |
| `createAgent`, `tool` | `langchain` |

### Graph Methods

| Method | Description |
|--------|-------------|
| `.addNode(id, fn)` | Add a node |
| `.addEdge(from, to)` | Add unconditional edge |
| `.addConditionalEdges(from, fn)` | Add conditional routing |
| `.compile()` | Build executable graph |
| `.invoke(input, config)` | Run to completion |
| `.stream(input, config)` | Stream execution |
| `.getState(config)` | Get current state |
| `.updateState(config, update)` | Modify state |

### Stream Modes

| Mode | Output |
|------|--------|
| `"values"` | Full state after each step |
| `"updates"` | Only changed values |
| `"messages"` | Message chunks for streaming UI |
| `"custom"` | What a node writes with `config.writer` |
| `"debug"` | Detailed execution info |

Pass an array to get several; each chunk is then `[mode, data]`.

### Config Options

| Option | Description |
|--------|-------------|
| `configurable.thread_id` | Conversation ID; required with a checkpointer |
| `configurable.checkpoint_id` | Specific checkpoint to resume |
| `recursionLimit` | Max steps, beside `configurable` and not in it; `GraphRecursionError` past it |

For checkpointing backends, human-in-the-loop interrupts, streaming modes, subgraph composition, long-term memory, and composite graph patterns, see [REFERENCE.md](REFERENCE.md).
