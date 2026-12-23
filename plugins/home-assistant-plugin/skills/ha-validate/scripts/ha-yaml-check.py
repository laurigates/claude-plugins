#!/usr/bin/env python3
# /// script
# requires-python = ">=3.9"
# dependencies = ["pyyaml"]
# ///
"""Check Home Assistant YAML files without a Home Assistant install.

Usage: ha-yaml-check.py [CONFIG_DIR]

Reports syntax errors, duplicate keys, and !secret names that no secrets.yaml
defines. Knows Home Assistant's custom tags. Like Home Assistant, it looks for
a secret in the file's own folder first, then in each parent up to CONFIG_DIR.
Secret values are never printed. Exit 1 on any ERROR, 2 when it cannot run.
"""

import os
import sys

try:
    import yaml
except ModuleNotFoundError:
    sys.exit(
        "PyYAML is missing: run this script with `uv run --script`, or install pyyaml"
    )

SKIP_DIRS = {".git", ".storage", ".cloud", "node_modules", "deps", ".venv"}
BASE = getattr(yaml, "CSafeLoader", yaml.SafeLoader)


class HaLoader(BASE):
    """SafeLoader that accepts HA tags and records keys and secrets."""

    def __init__(self, stream):
        super().__init__(stream)
        self.duplicates = []
        self.secrets = []


def mapping(loader, node):
    seen = {}
    for key_node, _ in node.value:
        if not isinstance(key_node, yaml.ScalarNode):
            raise yaml.constructor.ConstructorError(
                None,
                None,
                "a mapping or list as a key; quote a value that starts with {{",
                key_node.start_mark,
            )
        if key_node.value == "<<":
            continue
        key, line = key_node.value, key_node.start_mark.line + 1
        if key in seen:
            loader.duplicates.append((line, key, seen[key]))
        seen[key] = line
    loader.flatten_mapping(node)
    return loader.construct_pairs(node, deep=True)


def secret(loader, node):
    loader.secrets.append((node.start_mark.line + 1, str(node.value)))


def other_tag(loader, suffix, node):
    if isinstance(node, yaml.MappingNode):
        return mapping(loader, node)
    if isinstance(node, yaml.SequenceNode):
        return loader.construct_sequence(node, deep=True)
    return node.value


HaLoader.add_constructor(yaml.resolver.BaseResolver.DEFAULT_MAPPING_TAG, mapping)
HaLoader.add_constructor("!secret", secret)
HaLoader.add_multi_constructor("!", other_tag)


def secret_names(folder, cache):
    """Top-level keys of folder/secrets.yaml, or None when there is no such file."""
    if folder not in cache:
        cache[folder] = None
        try:
            with open(os.path.join(folder, "secrets.yaml"), encoding="utf-8") as handle:
                root = yaml.compose(handle, Loader=BASE)
            pairs = root.value if isinstance(root, yaml.MappingNode) else []
            cache[folder] = {key.value for key, _ in pairs}
        except FileNotFoundError:
            pass
        except (yaml.YAMLError, UnicodeDecodeError):
            cache[folder] = set()  # the syntax error is reported for the file itself
    return cache[folder]


def secret_defined(name, path, root, cache):
    folder = os.path.dirname(path)
    while True:
        if name in (secret_names(folder, cache) or ()):
            return True
        if folder == root or os.path.dirname(folder) == folder:
            return False
        folder = os.path.dirname(folder)


def main():
    root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
    if not os.path.isdir(root):
        print(f"not a directory: {root}", file=sys.stderr)
        return 2
    files = errors = warnings = 0
    cache = {}
    for folder, dirs, names in os.walk(root):
        dirs[:] = sorted(d for d in dirs if d not in SKIP_DIRS)
        for name in sorted(names):
            if not name.endswith((".yaml", ".yml")):
                continue
            path = os.path.join(folder, name)
            shown = os.path.relpath(path, root)
            files += 1
            try:
                with open(path, encoding="utf-8") as handle:
                    loader = HaLoader(handle)
                    try:
                        while loader.check_data():
                            loader.get_data()
                    finally:
                        loader.dispose()
            except yaml.MarkedYAMLError as exc:
                mark = exc.problem_mark or exc.context_mark
                where = f"{shown}:{mark.line + 1}" if mark else shown
                print(f"ERROR {where}: {exc.problem or exc.context}")
                errors += 1
                continue
            except (yaml.YAMLError, OSError, ValueError) as exc:
                print(f"ERROR {shown}: {type(exc).__name__}")
                errors += 1
                continue
            for line, key, first in loader.duplicates:
                print(
                    f"WARN {shown}:{line}: duplicate key '{key}' (first on line {first}); the last one wins"
                )
                warnings += 1
            for line, key in loader.secrets:
                if not secret_defined(key, path, root, cache):
                    print(f"ERROR {shown}:{line}: secret '{key}' is not defined")
                    errors += 1
    print(f"FILES={files}\nERRORS={errors}\nWARNINGS={warnings}")
    if files == 0:
        print("STATUS=ERROR\nREASON=no_yaml_files")
        return 2
    print("STATUS=" + ("ERROR" if errors else "WARN" if warnings else "OK"))
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
