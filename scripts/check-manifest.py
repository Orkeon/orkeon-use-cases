#!/usr/bin/env python3
"""Validates Teams manifest examples against the real Microsoft schema.

Usage:
    python3 check-manifest.py <guide.md or manifest.json>... <schema.json>

From a Markdown file, the manifest is its first ```json block that carries `manifestVersion`.

The schema is not executed: it is read as data. No network call.
"""
import json
import re
import sys

GUID = "00000000-0000-4000-8000-000000000000"


def manifest_text(path):
    """The manifest a file holds: the file itself, or the block a Markdown chapter quotes."""
    text = open(path, encoding="utf-8").read()
    if not path.endswith(".md"):
        return text
    for block in re.findall(r"```json\n(.*?)\n```", text, re.S):
        if '"manifestVersion"' in block:
            return block
    raise SystemExit(f"no ```json block with a manifestVersion in {path}")


def validate(manifest, schema):
    """Compares the manifest against the schema's constraints. Returns the list of problems."""
    problems = []
    props = schema.get("properties", {})

    # 1. required keys at the first level
    for key in schema.get("required", []):
        if key not in manifest:
            problems.append(f"required key missing: {key}")

    # 2. no unknown key at the first level
    if schema.get("additionalProperties") is False:
        for key in manifest:
            if key not in props:
                problems.append(f"key refused by the schema: {key}")

    # 3. the bots: additionalProperties false, a single element
    bots = manifest.get("bots", [])
    sub = props.get("bots", {}).get("items", {})
    if len(bots) > props.get("bots", {}).get("maxItems", 99):
        problems.append("bots: more than one element, the schema accepts only one")
    for b in bots:
        for key in sub.get("required", []):
            if key not in b:
                problems.append(f"bots[0]: required key missing: {key}")
        if sub.get("additionalProperties") is False:
            for key in b:
                if key not in sub.get("properties", {}):
                    problems.append(f"bots[0]: key refused by the schema: {key}")
        # the bot id follows the same definition as the app id
        ref = sub.get("properties", {}).get("botId", {}).get("$ref", "")
        if ref and not re.fullmatch(r"[0-9a-fA-F-]{36}", str(b.get("botId", ""))):
            problems.append("bots[0].botId: does not look like a GUID")

    # 4. the fields with a known pattern
    checks = {
        "id": r"[0-9a-fA-F-]{36}",
        "version": r"\d+\.\d+\.\d+",
        "accentColor": r"#[0-9a-fA-F]{6}",
    }
    for key, pattern in checks.items():
        value = manifest.get(key)
        if value is not None and not re.fullmatch(pattern, str(value)):
            problems.append(f"{key}: \"{value}\" does not respect {pattern}")

    # 5. the enumerated values
    for key in ("supportsChannelFeatures", "manifestVersion"):
        allowed = props.get(key, {}).get("enum")
        if allowed is not None and manifest.get(key) not in allowed:
            problems.append(f"{key}: \"{manifest.get(key)}\" outside {allowed}")

    # 6. the sub-objects with additionalProperties false
    for key in ("developer", "name", "description", "icons"):
        sub = props.get(key, {})
        value = manifest.get(key, {})
        for required in sub.get("required", []):
            if required not in value:
                problems.append(f"{key}: required key missing: {required}")
        if sub.get("additionalProperties") is False:
            for k in value:
                if k not in sub.get("properties", {}):
                    problems.append(f"{key}: key refused by the schema: {k}")

    return problems


def main():
    if len(sys.argv) < 3:
        raise SystemExit(__doc__)
    *sources, schema_path = sys.argv[1:]
    schema = json.load(open(schema_path, encoding="utf-8"))
    # A schema that defines no property validates nothing: an unrelated file, or an error page
    # that happens to be JSON, would let every manifest through.
    if not schema.get("properties"):
        print("this schema defines no property: it cannot validate a manifest")
        sys.exit(1)
    named = schema.get("$id") or schema.get("title") or schema_path
    failed = False
    for source in sources:
        # the markers become valid values: it is the FORM that is tested
        manifest = json.loads(manifest_text(source).replace("<bot id>", GUID))
        problems = validate(manifest, schema)
        for problem in problems:
            print(f"{source}: {problem}")
        if problems:
            failed = True
        else:
            print(f"{source}: {len(manifest)} keys, conforms to {named}")
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
