# Justfile Expert — MCP Integration (just-mcp)

For [SKILL.md](../SKILL.md).

## MCP Integration (just-mcp)

The `just-mcp` MCP server enables AI assistants to discover and execute justfile recipes through the Model Context Protocol, reducing context waste since the AI doesn't need to read the full justfile.

**Installation:**
```bash
cargo install just-mcp
```

Install it from crates.io only
([PromptExecution/just-mcp](https://github.com/PromptExecution/just-mcp)). The
npm package named `just-mcp` is a third-party placeholder, not this server, and
PyPI has no package of that name (checked 2026-12-22), so a config that fetches
it through an npm or PyPI runner executes whatever is published there later.

**Claude Code configuration (`.mcp.json` in the project root):**
```json
{
  "mcpServers": {
    "just-mcp": {
      "command": "just-mcp",
      "args": ["--stdio"]
    }
  }
}
```

**Available MCP Tools:**
- `list_recipes` - Discover all recipes and parameters
- `run_recipe` - Execute a recipe with arguments
- `get_recipe_info` - Get detailed recipe documentation
- `validate_justfile` - Check for syntax errors
