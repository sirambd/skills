# Working on this repository

This repository is a catalog of agent skills in the open [Agent Skills](https://agentskills.io)
format. It is read by Claude Code, Codex, Gemini CLI, Antigravity, Cursor, GitHub Copilot and any
agent that loads `SKILL.md` folders.

## Layout

```text
skills/<domain>/<skill-name>/SKILL.md     one skill, its folder name equals its `name`
skills/<domain>/<skill-name>/references/  detail files loaded on demand, linked from SKILL.md
templates/SKILL.md                        starting point for a new skill
scripts/install.sh                        installs skills into .agents/skills and .claude/skills
scripts/validate.py                       format checks, run by CI
.claude-plugin/marketplace.json           Claude Code plugins, one per domain
```

Domains are technology families: `kotlin`, `android` (Android and KMP app code), and later `ios`,
`web`, `backend`... A new domain is a new folder under `skills/` plus a plugin entry in
`marketplace.json`.

## Rules for a skill

- Generic: no reference to any of my apps (name, package, module, screen, business domain or
  workflow), no credential. Examples use neutral domains (articles, items, users). Project-specific rules belong in
  the project's own `AGENTS.md`.
- Version-aware: a skill starts by reading the project's versions and only uses what they support;
  it names the versions it was verified against and tells the agent to read the official changelog
  when the project is newer.
- Short `SKILL.md` (rules, decision tables, checklist); details in `references/`, one topic per file,
  linked with relative paths.
- `description` is quoted YAML, says when to use **and** when not to.
- A skill that overlaps an official one (Google's [android/skills](https://github.com/android/skills),
  JetBrains' [Kotlin/kotlin-agent-skills](https://github.com/Kotlin/kotlin-agent-skills)) says it
  complements it and which one wins on what.
- English, concise, imperative. Code samples compile on the versions they claim.

## Before committing

```bash
python3 scripts/validate.py
```

Then add the skill to `marketplace.json` and to the catalog in `README.md`.
