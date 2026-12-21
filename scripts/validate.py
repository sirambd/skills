#!/usr/bin/env python3
"""Validate every skill against the Agent Skills format.

Checks, for each skills/<domain>/<skill>/SKILL.md:
- YAML frontmatter parses and has `name` and `description`;
- `name` is kebab-case, at most 64 characters, equal to the folder name and unique;
- `description` is at most 1024 characters;
- every relative Markdown link in the skill points to an existing file;
- every skill is listed in .claude-plugin/marketplace.json.
"""
import json
import re
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parent.parent
NAME = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
LINK = re.compile(r"\]\(([^)#\s]+)(?:#[^)]*)?\)")


def frontmatter(text: str) -> dict:
    if not text.startswith("---\n"):
        raise ValueError("missing frontmatter")
    end = text.index("\n---", 4)
    data = yaml.safe_load(text[4:end])
    if not isinstance(data, dict):
        raise ValueError("frontmatter is not a mapping")
    return data


def main() -> int:
    errors: list[str] = []
    names: dict[str, Path] = {}
    marketplace = json.loads((ROOT / ".claude-plugin/marketplace.json").read_text())
    listed = {
        (ROOT / path).resolve()
        for plugin in marketplace["plugins"]
        for path in plugin.get("skills", [])
    }

    skill_files = sorted((ROOT / "skills").glob("*/*/SKILL.md"))
    if not skill_files:
        errors.append("no skill found under skills/<domain>/<skill>/SKILL.md")

    for skill_md in skill_files:
        folder = skill_md.parent
        rel = folder.relative_to(ROOT)
        try:
            meta = frontmatter(skill_md.read_text())
        except Exception as error:  # report every broken file, not only the first
            errors.append(f"{rel}: {error}")
            continue

        name = meta.get("name")
        description = meta.get("description")
        if not isinstance(name, str) or not NAME.match(name) or len(name) > 64:
            errors.append(f"{rel}: invalid name {name!r}")
        elif name != folder.name:
            errors.append(f"{rel}: name {name!r} differs from folder {folder.name!r}")
        elif name in names:
            errors.append(f"{rel}: name {name!r} already used by {names[name]}")
        else:
            names[name] = rel
        if not isinstance(description, str) or not description.strip():
            errors.append(f"{rel}: missing description")
        elif len(description) > 1024:
            errors.append(f"{rel}: description longer than 1024 characters")

        if folder.resolve() not in listed:
            errors.append(f"{rel}: not listed in .claude-plugin/marketplace.json")

        for md in folder.rglob("*.md"):
            for target in LINK.findall(md.read_text()):
                if "://" in target or target.startswith("mailto:"):
                    continue
                if not (md.parent / target).exists():
                    errors.append(f"{md.relative_to(ROOT)}: broken link {target}")

    for path in listed:
        if not (path / "SKILL.md").exists():
            errors.append(f"marketplace.json lists a missing skill: {path.relative_to(ROOT)}")

    for error in errors:
        print(f"error: {error}")
    print(f"{len(skill_files)} skills checked, {len(errors)} errors")
    return 1 if errors else 0


if __name__ == "__main__":
    sys.exit(main())
