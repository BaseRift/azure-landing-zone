"""Check that docs/policies.md lists the policy assignments that 30-governance deploys.

The tables in docs/policies.md are written by hand, so they can drift from the
archetypes in examples/demo/platform/30-governance/lib/. This script rebuilds each management
group's assignment list from the archetypes, and compares it with the group's
table and with the "At a glance" counts.

The root_lite archetype overrides the ALZ library's root archetype, which
terraform init downloads to examples/demo/platform/30-governance/.alzlib/. Without that
folder, the script skips the alz group and says so.

Run it from the repository root:

    python scripts/check-policy-docs.py

It exits with 1 when the docs and the archetypes differ. It needs PyYAML:
pip install pyyaml.
"""

import json
import re
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
LIB = ROOT / "examples" / "demo" / "platform" / "30-governance" / "lib"
ALZLIB = ROOT / "examples" / "demo" / "platform" / "30-governance" / ".alzlib"
DOC = ROOT / "docs" / "policies.md"


def load_yaml(path):
    with open(path, encoding="utf-8") as f:
        return yaml.safe_load(f)


def library_archetype(name):
    """Return the downloaded ALZ library's archetype, or None without .alzlib."""
    matches = sorted(ALZLIB.glob(f"*/*/archetype_definitions/{name}.alz_archetype_definition.json"))
    if not matches:
        return None
    with open(matches[0], encoding="utf-8") as f:
        return json.load(f)


def archetype_assignments(name):
    """Return the set of assignment names an archetype deploys, or None if unknown."""
    definition = LIB / f"{name}.alz_archetype_definition.yaml"
    if definition.exists():
        return set(load_yaml(definition).get("policy_assignments") or [])

    override = LIB / f"{name}.alz_archetype_override.yaml"
    if override.exists():
        data = load_yaml(override)
        base = library_archetype(data["base_archetype"])
        if base is None:
            return None
        names = set(base.get("policy_assignments") or [])
        names |= set(data.get("policy_assignments_to_add") or [])
        names -= set(data.get("policy_assignments_to_remove") or [])
        return names

    raise SystemExit(f"No archetype named {name} in {LIB}.")


def expected_by_group():
    architecture = next(LIB.glob("*.alz_architecture_definition.yaml"))
    groups = {}
    for group in load_yaml(architecture)["management_groups"]:
        names = set()
        for archetype in group["archetypes"]:
            found = archetype_assignments(archetype)
            if found is None:
                names = None
                break
            names |= found
        groups[group["id"]] = names
    return groups


def documented_by_group(text):
    """Return {group: set of names} from the "### `group`" tables."""
    groups = {}
    current = None
    for line in text.splitlines():
        heading = re.match(r"^###\s+`(alz[\w-]*)`\s*$", line)
        if heading:
            current = heading.group(1)
            groups[current] = set()
            continue
        if line.startswith("## ") or (line.startswith("### ") and not heading):
            current = None
            continue
        if current and line.startswith("| `"):
            first_cell = line.split("|")[1]
            name = re.match(r"\s*`([^`]+)`", first_cell)
            if name:
                groups[current].add(name.group(1))
    return groups


def documented_counts(text):
    """Return ({group: count}, total) from the "At a glance" table."""
    counts, total = {}, None
    for line in text.splitlines():
        row = re.match(r"^\|\s*`(alz[\w-]*)`\s*\|\s*(\d+)", line)
        if row:
            counts[row.group(1)] = int(row.group(2))
        total_row = re.match(r"^\|\s*\*\*Total\*\*\s*\|\s*\*\*(\d+)\*\*", line)
        if total_row:
            total = int(total_row.group(1))
    return counts, total


def main():
    text = DOC.read_text(encoding="utf-8")
    expected = expected_by_group()
    documented = documented_by_group(text)
    counts, total = documented_counts(text)
    problems = []

    for group, names in expected.items():
        if names is None:
            print(f"Skipped {group}: run terraform init in examples/demo/platform/30-governance to download the ALZ library.")
            continue
        listed = documented.get(group)
        if listed is None:
            problems.append(f"{group}: no '### `{group}`' section.")
            continue
        for name in sorted(names - listed):
            problems.append(f"{group}: deploys {name}, but the table doesn't list it.")
        for name in sorted(listed - names):
            problems.append(f"{group}: the table lists {name}, but no archetype deploys it.")
        if counts.get(group) != len(names):
            problems.append(f"{group}: 'At a glance' says {counts.get(group)}, but it deploys {len(names)}.")

    if all(names is not None for names in expected.values()):
        real_total = sum(len(names) for names in expected.values())
        if total != real_total:
            problems.append(f"'At a glance' total says {total}, but the groups deploy {real_total}.")

    if problems:
        print(f"{DOC.relative_to(ROOT)} doesn't match examples/demo/platform/30-governance/lib/:")
        for problem in problems:
            print(f"  - {problem}")
        return 1

    print(f"{DOC.relative_to(ROOT)} matches the archetypes in examples/demo/platform/30-governance/lib/.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
