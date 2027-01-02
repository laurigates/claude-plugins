# Release checklist

## One-time setup

- [ ] Register the publisher / confirm `PublisherId` in `pyproject.toml` `[tool.comfy]`.
- [ ] Add the repo to `gitops/repositories.tf` with `comfy_registry = true` and
      `release_please = true` (do not configure via the GitHub UI). On the gitops
      apply (the `tofu-apply.yml` workflow, triggered by the gitops release),
      gitops pushes `REGISTRY_ACCESS_TOKEN`, `RELEASE_PLEASE_CLIENT_ID` (var),
      and `RELEASE_PLEASE_PRIVATE_KEY` (secret) automatically — no manual secret
      creation. The `/comfy-node` orchestrator does this wiring for you.
- [ ] Verify the secrets landed: `gh secret list -R <owner>/<name>`.

## Finishing pass (before the first release)

The template ships the SVG artwork and wires `[tool.comfy]` `Icon`/`Banner` at
the PNGs the registry serves — but it cannot rasterize them. Until it does, the
registry listing resolves those URLs to a 404.

- [ ] Draw the bespoke pictogram in `icon.svg` / `banner.svg` (family spec:
      `#ffb02e` line-art on the dark tile) and delete the `PLACEHOLDER-GLYPH`
      marker comments.
- [ ] `just assets` — rasterize to `icon.png` + `banner.png` (needs
      `rsvg-convert`), then commit both.
- [ ] Flesh out README `## What it does` (ships as a family placeholder).
- [ ] Add the screenshot pipeline + README hero: run the
      `comfyui-screenshot-pipeline` skill, then `just screenshots`.

The first two are enforced — `tests/test_publish_hygiene.py` fails CI while the
PNGs are missing or the placeholder marker survives. The last two are advisory.
This list is not the source of truth; run the audit instead:

```
python3 <claude-plugins>/plugins/comfyui-plugin/skills/comfyui-node-scaffold/scripts/verify-pack.py .
```

## Per release

- [ ] Land work via conventional commits on feature branches → PRs to `main`.
- [ ] Merge the release-please PR (it bumps `version` + updates `CHANGELOG.md`).
- [ ] Publishing the GitHub release (release-please does this on merge)
      triggers `publish.yml`, which runs `bun install && bun run build` before
      `publish-node-action` so the built `web/dist/` exists at publish time →
      Comfy Registry. The same step sends the release notes as the version's
      changelog (the "Updates" section on the registry).
- [ ] Verify the new version appears on registry.comfy.org.
