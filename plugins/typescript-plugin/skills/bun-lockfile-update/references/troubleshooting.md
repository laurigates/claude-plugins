# bun-lockfile-update — Troubleshooting

Open this when `bun install` fails after an update: checksum mismatches, peer
dependency warnings, cache problems, or versions that do not match expectations.

## Troubleshooting

### Lockfile Corruption
```bash
# Symptoms: Install errors, checksum mismatches
# Solution: Regenerate lockfile
rm bun.lock
bun install
```

### Peer Dependency Conflicts
Bun installs conflicting peers without an error, so the symptom is a failure at
build or run time. `bun why <package>` shows which version each dependent asks
for. Change the version in `package.json`, or force one with `overrides`.

### Cache Issues
```bash
# Clear Bun cache, then reinstall the locked versions
bun pm cache rm
rm -rf node_modules
bun install
```

### Version Mismatch Errors
```bash
# Symptoms: Package version doesn't match expectations
bun pm ls <package>    # Installed versions
bun why <package>      # The range each dependent declares
bun update <package>   # Move only this package within its range
```
