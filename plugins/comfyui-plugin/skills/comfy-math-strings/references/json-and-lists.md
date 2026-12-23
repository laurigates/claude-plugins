# ComfyUI math & strings — JSON and Lists

Reading JSON, building lists, and saving text. Entry point: [`../SKILL.md`](../SKILL.md).

| Need | Core node | Crystools |
|---|---|---|
| Load a JSON file from disk | none | `Read JSON file [Crystools]` |
| One value by key | `JsonExtractString`: top-level key, always a STRING | `JSON extractor [Crystools]`: dotted path through objects, with typed outputs |
| Build a list | `CreateList` (typed, grows as inputs are connected) | `List of any [Crystools]`, `List of strings [Crystools]` (8 inputs) |
| One item of a list | `GetItemFromList` | none |
| An ARRAY value to one JSON string | `ConvertArrayToString`: takes one array; on a ComfyUI list it runs once per item and does not join them | none |
| Save text or JSON | `SaveText`: txt, md, csv or json, in the output directory | none |

- The Crystools extractor does not support JSONPath or list indexes. A missing
  key returns the `default` input.
- A ComfyUI **list** output makes each following node run once per item, unless
  that node takes lists. That is often enough to avoid a loop.
