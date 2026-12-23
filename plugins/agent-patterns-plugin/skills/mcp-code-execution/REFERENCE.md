# MCP Code Execution — Reference

Supporting material for [`mcp-code-execution`](SKILL.md). Loaded on demand. The
decision tables, architecture overview, and checklists live in `SKILL.md`; this
file carries the typed-wrapper code, the six key-pattern examples, and the
project scaffolding steps.

## Typed wrapper pattern

Each MCP tool gets a typed wrapper function that the agent imports:

```typescript
// servers/google-drive/getDocument.ts
import { callMCPTool } from "../../client.js";

interface GetDocumentInput {
  documentId: string;
}

interface GetDocumentResponse {
  content: string;
}

/** Read a document from Google Drive */
export async function getDocument(
  input: GetDocumentInput
): Promise<GetDocumentResponse> {
  return callMCPTool<GetDocumentResponse>("google-drive__get_document", { ...input });
}
```

The agent then writes code that uses these wrappers naturally:

```typescript
import * as gdrive from "./servers/google-drive";
import * as salesforce from "./servers/salesforce";

const transcript = (
  await gdrive.getDocument({ documentId: "abc123" })
).content;

await salesforce.updateRecord({
  objectType: "SalesMeeting",
  recordId: "00Q5f000001abcXYZ",
  data: { Notes: transcript },
});
```

## Key patterns

### 1. Progressive tool discovery

The agent navigates the filesystem to find relevant tools on demand instead of
loading all definitions upfront.

```
Agent: "I need to read from Google Drive"
  → ls servers/
  → ls servers/google-drive/
  → cat servers/google-drive/getDocument.ts  (reads signature + JSDoc)
  → generates code importing only getDocument
```

**Token impact**: 150,000 tokens (all definitions) reduced to ~2,000 tokens (one
definition). 98.7% reduction.

### 2. Context-efficient data filtering

Filter large datasets in the execution environment before results reach the model:

```typescript
const allRows = await gdrive.getSheet({ sheetId: "abc123" });
const pending = allRows.filter((row) => row["Status"] === "pending");
console.log(`Found ${pending.length} pending orders`);
console.log(pending.slice(0, 5)); // Only first 5 for model review
```

### 3. Native control flow

Replace chained tool calls with code-native loops and conditionals:

```typescript
let found = false;
while (!found) {
  const messages = await slack.getChannelHistory({ channel: "C123456" });
  found = messages.some((m) => m.text.includes("deployment complete"));
  if (!found) await new Promise((r) => setTimeout(r, 5000));
}
console.log("Deployment notification received");
```

### 4. PII tokenization

The MCP client intercepts responses and tokenizes sensitive data before it
reaches the model:

```typescript
for (const row of sheet.rows) {
  await salesforce.updateRecord({
    objectType: "Lead",
    recordId: row.salesforceId,
    data: { Email: row.email, Phone: row.phone, Name: row.name },
  });
}
console.log(`Updated ${sheet.rows.length} leads`);
```

What the model sees:

```
[
  { salesforceId: "00Q...", email: "[EMAIL_1]", phone: "[PHONE_1]", name: "[NAME_1]" },
  { salesforceId: "00Q...", email: "[EMAIL_2]", phone: "[PHONE_2]", name: "[NAME_2]" }
]
Updated 247 leads
```

The actual PII flows between external systems without entering model context.

### 5. State persistence

Save intermediate results to the workspace for cross-execution continuity:

```typescript
import * as fs from "fs/promises";

// Execution 1: fetch and save
const leads = await salesforce.query({
  query: "SELECT Id, Email FROM Lead LIMIT 1000",
});
await fs.writeFile("./workspace/leads.csv", leads.map((l) => `${l.Id},${l.Email}`).join("\n"));

// Execution 2: resume from saved state
const saved = await fs.readFile("./workspace/leads.csv", "utf-8");
```

### 6. Skill accumulation

Agents persist reusable functions as skills for future executions:

```typescript
// skills/save-sheet-as-csv.ts
import * as gdrive from "../servers/google-drive";
import * as fs from "fs/promises";

export async function saveSheetAsCsv(sheetId: string): Promise<string> {
  const data = await gdrive.getSheet({ sheetId });
  const csv = data.map((row) => Object.values(row).join(",")).join("\n");
  const path = `./workspace/sheet-${sheetId}.csv`;
  await fs.writeFile(path, csv);
  return path;
}
```

Later executions import the skill directly:

```typescript
import { saveSheetAsCsv } from "./skills/save-sheet-as-csv";
const csvPath = await saveSheetAsCsv("abc123");
```

## Scaffolding a new project

### Step 1: Identify MCP servers

List the MCP servers the agent needs. Check `.mcp.json`:

```bash
cat .mcp.json 2>/dev/null || echo "No MCP config found"
```

### Step 2: Generate server directory

For each MCP server, create a directory with typed wrappers. Each tool gets its
own file with an input interface, output interface, JSDoc comment, and an async
function wrapping `callMCPTool`.

### Step 3: Create the MCP client

The client connects each server in `.mcp.json` on first use and routes
`callMCPTool` calls to it. The `server__` prefix is this pattern's own routing
key, so strip it before calling the server. `result.content` is a list of content
blocks, not the tool's return value; prefer `structuredContent` and fall back to
parsing the text block:

```typescript
// client.ts — for @modelcontextprotocol/sdk 1.x
import { readFile } from "node:fs/promises";
import { Client } from "@modelcontextprotocol/sdk/client/index.js";
import { StdioClientTransport } from "@modelcontextprotocol/sdk/client/stdio.js";

const clients = new Map<string, Promise<Client>>();

async function connect(serverName: string): Promise<Client> {
  const { mcpServers } = JSON.parse(await readFile(".mcp.json", "utf-8"));
  const config = mcpServers[serverName];
  if (!config?.command) throw new Error(`No stdio MCP server: ${serverName}`);
  const client = new Client({ name: "code-execution", version: "1.0.0" });
  await client.connect(
    new StdioClientTransport({ command: config.command, args: config.args, env: config.env })
  );
  return client;
}

export async function callMCPTool<T>(
  toolName: string,
  input: Record<string, unknown>
): Promise<T> {
  const split = toolName.indexOf("__");
  const serverName = toolName.slice(0, split);
  if (!clients.has(serverName)) {
    const pending = connect(serverName);
    clients.set(serverName, pending);
    pending.catch(() => clients.delete(serverName)); // let the next call retry
  }
  const client = await clients.get(serverName)!;

  const result = await client.callTool({ name: toolName.slice(split + 2), arguments: input });
  const [first] = result.content as { type: string; text?: string }[];
  if (result.isError) throw new Error(first?.text ?? `${toolName} failed`);
  if (result.structuredContent) return result.structuredContent as T;
  try {
    return JSON.parse(first?.text ?? "null") as T;
  } catch {
    return first?.text as T; // a tool that returns plain text
  }
}

/** Call once when the run is done; open stdio servers keep the process alive. */
export async function closeClients(): Promise<void> {
  for (const client of clients.values()) await (await client).close();
  clients.clear();
}
```

Type each wrapper's response from the tool's `outputSchema`. A Python SDK server
wraps a tool that returns a bare list or string as `{ "result": … }`, so there the
wrapper returns `.result`.

### Step 4: Configure the sandbox

| Concern | Requirement |
|---------|-------------|
| Isolation | Process-level or container-level sandboxing |
| Resource limits | CPU time, memory caps, disk quotas |
| Network | Restrict to MCP server connections only |
| Timeout | Hard execution time limit per run |
| Filesystem | Scoped to `workspace/` and `servers/` directories |
| Monitoring | Log all executions and MCP calls |

### Step 5: Wire up the agent loop

```
1. Receive user request
2. Agent explores servers/ tree to find relevant tools
3. Agent generates TypeScript code using typed wrappers
4. Code executes in sandbox
5. Filtered output returns to agent
6. Agent decides: done, or generate more code?
```
