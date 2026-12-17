#!/usr/bin/env python3
"""Merge the dotfiles-managed Codex keys into ~/.codex/config.toml.

Usage: python3 -I merge-codex-config.py <example.toml> <config.toml>
Writes the merged document to stdout; the caller replaces the file.

Rules:
- Top-level keys in the example overwrite the same keys in config.toml
  (inserted before the first table when missing).
- [permissions.<profile>] tables in the example replace the same profile
  (including its sub-tables) in config.toml, appended at the end.
- When the example sets default_permissions, the legacy sandbox_mode key and
  [sandbox_workspace_write] table are removed: Codex cannot combine them.
- Everything else is kept byte-for-byte. The result is re-parsed and checked:
  managed values must match the example and all other data must be unchanged.

Only plain line-level TOML is supported for managed keys: each top-level key
in the example must fit on one line.
"""

import re
import sys
import tomllib

HEADER = re.compile(r"^\s*\[\[?\s*([^\]]+?)\s*\]\]?\s*(#.*)?$")
KEY = re.compile(r"^\s*([A-Za-z0-9_-]+)\s*=")
LEGACY_KEYS = {"sandbox_mode"}
LEGACY_TABLES = {"sandbox_workspace_write"}


def split_preamble(lines):
    for i, line in enumerate(lines):
        if HEADER.match(line):
            return lines[:i], lines[i:]
    return lines, []


def table_path(header_line):
    m = HEADER.match(header_line)
    assert m, header_line
    name = m.group(1)
    return [p.strip().strip('"').strip("'") for p in name.split(".")]


def main(example_path, target_path):
    example_text = open(example_path, encoding="utf-8").read()
    target_text = open(target_path, encoding="utf-8").read()
    example = tomllib.loads(example_text)
    original = tomllib.loads(target_text)

    ex_pre, ex_tables = split_preamble(example_text.splitlines(keepends=True))
    managed_lines = {}
    for line in ex_pre:
        m = KEY.match(line)
        if m:
            managed_lines[m.group(1)] = line if line.endswith("\n") else line + "\n"
    scalar_keys = [k for k, v in example.items() if not isinstance(v, dict)]
    missing = set(scalar_keys) - set(managed_lines)
    if missing:
        sys.exit(f"example top-level keys must be single-line: {sorted(missing)}")
    profiles = set(example.get("permissions", {}))
    drop_legacy = "default_permissions" in example

    pre, rest = split_preamble(target_text.splitlines(keepends=True))

    # Top-level keys: replace in place, drop legacy, then append the missing ones.
    new_pre, seen = [], set()
    for line in pre:
        m = KEY.match(line)
        key = m.group(1) if m else None
        if key in managed_lines:
            new_pre.append(managed_lines[key])
            seen.add(key)
        elif drop_legacy and key in LEGACY_KEYS:
            continue
        else:
            new_pre.append(line)
    while new_pre and not new_pre[-1].strip():
        new_pre.pop()
    for key in scalar_keys:
        if key not in seen:
            new_pre.append(managed_lines[key])
    if new_pre:
        new_pre.append("\n")

    # Tables: drop managed profiles (and legacy sandbox tables), keep the rest.
    kept, skipping = [], False
    for line in rest:
        if HEADER.match(line):
            path = table_path(line)
            skipping = (path[0] == "permissions" and len(path) > 1 and path[1] in profiles) or (
                drop_legacy and path[0] in LEGACY_TABLES
            )
        if not skipping:
            kept.append(line)
    body = "".join(kept).rstrip("\n")
    block = "".join(ex_tables).strip("\n")
    result = "".join(new_pre) + body + ("\n\n" if body else "") + block + "\n"

    # Verify: managed values match the example; everything else is untouched.
    merged = tomllib.loads(result)
    for key in scalar_keys:
        assert merged.get(key) == example[key], f"managed key {key} not applied"
    for name in profiles:
        assert merged["permissions"][name] == example["permissions"][name], f"profile {name} mismatch"

    def strip(doc):
        doc = {k: v for k, v in doc.items() if k not in scalar_keys}
        if drop_legacy:
            for k in LEGACY_KEYS | LEGACY_TABLES:
                doc.pop(k, None)
        perms = {k: v for k, v in doc.get("permissions", {}).items() if k not in profiles}
        doc.pop("permissions", None)
        if perms:
            doc["permissions"] = perms
        return doc

    assert strip(merged) == strip(original), "unmanaged content changed during merge"
    sys.stdout.write(result)


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
