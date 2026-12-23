# jq — Troubleshooting

Debugging recipes for [SKILL.md](../SKILL.md).

## Troubleshooting

### Invalid JSON
```bash
# Validate JSON syntax
jq empty file.json  # Exit 0 if valid, 5 on a parse error (an empty file also exits 0)

# Find syntax errors
jq '.' file.json 2>&1 | grep "parse error"
```

### Empty Results
```bash
# Debug: Print entire structure
jq '.' file.json

# Debug: Check field existence
jq 'keys' file.json
jq 'type' file.json  # Check if array, object, etc.

# Debug: Show all values
jq '.. | scalars' file.json
```

### Type Errors
```bash
# Check field types
jq '.field | type' file.json

# Convert types safely
jq '.id | tonumber' file.json
jq '.count | tostring' file.json

# Handle mixed types
jq '.items[] | if type == "array" then .[] else . end' file.json
```

### Performance Issues
```bash
# Extract one field from a large top-level array in a single jq process
jq -c '.[].field' large.json

# File too large for memory: stream the elements of the top-level array
jq -cn --stream 'fromstream(1 | truncate_stream(inputs)) | .field' large.json
```
