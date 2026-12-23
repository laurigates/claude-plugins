# LangGraph Agents - Reference

Checkpointing backends, human-in-the-loop interrupts, streaming modes, subgraph composition, long-term memory, and composite graph patterns.

## Checkpointing (Persistence)

### Memory Checkpointer

```typescript
import { MemorySaver } from "@langchain/langgraph";

const checkpointer = new MemorySaver(); // lost when the process exits

const graph = new StateGraph(State)
  .addNode("agent", agentNode)
  .addEdge(START, "agent")
  .addEdge("agent", END)
  .compile({ checkpointer });

// Invoke with thread_id for persistence
const config = { configurable: { thread_id: "user-123" } };

await graph.invoke({ messages: [userMessage] }, config);

// Continue conversation in same thread
await graph.invoke({ messages: [anotherMessage] }, config);
```

### SQLite Checkpointer

```typescript
import { SqliteSaver } from "@langchain/langgraph-checkpoint-sqlite";

const checkpointer = SqliteSaver.fromConnString("./checkpoints.db");

const graph = builder.compile({ checkpointer });
```

### Postgres Checkpointer

```typescript
import { PostgresSaver } from "@langchain/langgraph-checkpoint-postgres";

const checkpointer = PostgresSaver.fromConnString(process.env.DATABASE_URL!);
await checkpointer.setup(); // creates the tables; run it once
```

### Get State History

```typescript
// Get current state
const state = await graph.getState(config);

// Get state history (time travel)
for await (const snapshot of graph.getStateHistory(config)) {
  console.log(snapshot.values, snapshot.next);
  // To run again from here: graph.invoke(null, snapshot.config)
}
```

## Human-in-the-Loop

Every form needs a checkpointer and a `thread_id`.

### Ask Inside a Node

```typescript
import { interrupt, Command, isInterrupted, INTERRUPT } from "@langchain/langgraph";

const approveNode: GraphNode<typeof State> = async (state) => {
  const approved = interrupt<{ question: string }, boolean>({
    question: `Run ${state.currentStep}?`,
  });
  return { currentStep: approved ? "run" : "cancelled" };
};

const result = await graph.invoke(input, config);
if (isInterrupted(result)) {
  console.log(result[INTERRUPT][0].value); // { question: ... }
  // Later, also from another process with the same checkpointer
  await graph.invoke(new Command({ resume: true }), config);
}
```

On resume the node runs again from its start. Do side effects after `interrupt()` or
in another node, and do not catch the exception it throws.

### Static Breakpoints

Meant for debugging: they stop at a node every time, whatever the state.

```typescript
const graph = builder.compile({
  checkpointer,
  interruptBefore: ["tools"], // or interruptAfter: ["agent"]
});

await graph.invoke(input, config); // stops before tools
const { next } = await graph.getState(config); // ["tools"]

await graph.invoke(null, config); // continue
```

### Update State

```typescript
// Modify state during interrupt
await graph.updateState(config, {
  messages: [new HumanMessage("Actually, do X instead")],
});

// Continue with modified state
await graph.invoke(null, config);
```

## Streaming

### Stream State

```typescript
const stream = await graph.stream(
  { messages: [userMessage] },
  { ...config, streamMode: "values" }
);

for await (const state of stream) {
  console.log(state.messages[state.messages.length - 1]);
}
```

### Stream Updates

```typescript
const stream = await graph.stream(
  { messages: [userMessage] },
  { ...config, streamMode: "updates" }
);

for await (const update of stream) {
  // { nodeId: { ...stateUpdate } }
  console.log(update);
}
```

### Stream Messages

```typescript
const stream = await graph.stream(
  { messages: [userMessage] },
  { ...config, streamMode: "messages" }
);

for await (const [message, metadata] of stream) {
  // metadata.langgraph_node names the node; text joins the text parts of the content
  process.stdout.write(message.text);
}
```

## Subgraphs

### Define Subgraph

```typescript
const researchGraph = new StateGraph(ResearchState)
  .addNode("search", searchNode)
  .addNode("summarize", summarizeNode)
  .addEdge(START, "search")
  .addEdge("search", "summarize")
  .addEdge("summarize", END)
  .compile();

// Use as node in parent graph. They share the state keys that have the same name;
// with no common key, call researchGraph.invoke() in a node and map the state.
const parentGraph = new StateGraph(ParentState)
  .addNode("research", researchGraph)
  .addNode("write", writeNode)
  .addEdge(START, "research")
  .addEdge("research", "write")
  .addEdge("write", END)
  .compile();
```

## Long-Term Memory (Store)

```typescript
import { InMemoryStore } from "@langchain/langgraph"; // PostgresStore in production

const store = new InMemoryStore();

const graph = builder.compile({
  checkpointer,
  store,
});

// Nodes get the store from the second argument
const agentNode: GraphNode<typeof State> = async (state, config) => {
  const namespace = ["users", config.configurable?.userId, "memories"];

  const memories = await config.store!.search(namespace, { limit: 10 });
  await config.store!.put(namespace, crypto.randomUUID(), { content: "..." });

  return { currentStep: `loaded ${memories.length}` };
};
```

## Common Patterns

### Multi-Agent Workflow

```typescript
const graph = new StateGraph(State)
  .addNode("researcher", researcherAgent)
  .addNode("writer", writerAgent)
  .addNode("reviewer", reviewerAgent)
  .addEdge(START, "researcher")
  .addEdge("researcher", "writer")
  .addEdge("writer", "reviewer")
  // Count the rounds, or an unhappy reviewer loops until recursionLimit
  .addConditionalEdges(
    "reviewer",
    (state) => (state.approved || state.rounds >= 3 ? END : "writer"),
    ["writer", END],
  )
  .compile();
```
