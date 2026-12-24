# skills

My agent skills, generic enough for any project. They follow the open
[Agent Skills](https://agentskills.io) format (`SKILL.md` folders), so the same files work in
**Claude Code, Codex, Gemini CLI, Antigravity, Cursor, GitHub Copilot, OpenCode** and every agent
that reads `.agents/skills/`.

Every skill reads the project first (Kotlin / library versions, targets, existing conventions) and
adapts to it: it uses the newest stable features the project supports, never an API the project
lacks, and points the agent to the official changelog when the project is newer than the skill.

## Catalog

### Kotlin (`skills/kotlin`)

| Skill | Use it for |
|---|---|
| [kotlin-coroutines](skills/kotlin/kotlin-coroutines/SKILL.md) | Coroutines and Flow: scopes, cancellation, errors, dispatchers, StateFlow/SharedFlow, channels, callback bridges, lifecycle/Compose collection, tests. Version matrix up to Kotlin 2.5 / kotlinx.coroutines 1.12. |
| [kotlin-optimization](skills/kotlin/kotlin-optimization/SKILL.md) | Lean modern Kotlin: no intermediate collections, no useless allocation, boxing or code; newest Kotlin features by version, chosen only when at least as cheap. |
| [kotlin-code-quality](skills/kotlin/kotlin-code-quality/SKILL.md) | File organization, visibility, imports, pure testable logic, delivery gate for maintenance and release PRs. |

### Android and Kotlin Multiplatform (`skills/android`)

These skills **complement Google's official Android skills**:
[github.com/android/skills](https://github.com/android/skills). Install both. Google's skills
cover platform facts and measured performance (Compose performance, adaptive layouts, Navigation 3,
edge-to-edge, R8, ANR, AGP 9, profiling, testing...); mine add structure and conventions on top.
For Kotlin tooling (AGP 9 + KMP, Kotlin/Native build performance, Swift export), also see
JetBrains' [Kotlin/kotlin-agent-skills](https://github.com/Kotlin/kotlin-agent-skills).

| Skill | Use it for |
|---|---|
| [compose-craft](skills/android/compose-craft/SKILL.md) | Jetpack Compose and Compose Multiplatform structure: Screen + private Content, one component per file with co-located previews, grouped design system, deferred state reads, phase skipping. |
| [offline-first-sync](skills/android/offline-first-sync/SKILL.md) | Local database as source of truth, remote and realtime reconciliation, pending vs empty, offline / auth / backend error states, foreground session restore, account switches. |

### Coming next

`ios`, `web`, `backend`... Each new technology gets its own folder under `skills/` (see
[Repository layout](#repository-layout)).

## Install

### Any agent, with the `skills` CLI (recommended)

[`skills`](https://github.com/vercel-labs/skills) detects your agents and installs into the right
folders (`.agents/skills/` for Codex, Gemini CLI, Antigravity, Cursor, Copilot...; `.claude/skills/`
for Claude Code).

```bash
# Every skill, into the current project
npx skills add sirambd/skills

# One skill, one agent
npx skills add sirambd/skills --skill kotlin-coroutines -a claude-code

# User-wide, for all projects
npx skills add sirambd/skills -g

# Google's Android skills next to mine
npx skills add android/skills
```

### Claude Code plugins

```text
/plugin marketplace add sirambd/skills
/plugin install kotlin@sirambd-skills
/plugin install android@sirambd-skills
```

One plugin per domain: `kotlin` (coroutines, optimization, code quality) and `android` (compose
craft, offline-first sync).

### Install script (no Node.js)

```bash
# Every skill into the current project: copies to .agents/skills, links .claude/skills
curl -fsSL https://raw.githubusercontent.com/sirambd/skills/main/scripts/install.sh | bash

# Only a domain or some skills
curl -fsSL https://raw.githubusercontent.com/sirambd/skills/main/scripts/install.sh | bash -s -- kotlin compose-craft

# User-wide (~/.agents/skills and ~/.claude/skills)
curl -fsSL https://raw.githubusercontent.com/sirambd/skills/main/scripts/install.sh | bash -s -- -g
```

From a clone: `scripts/install.sh --list`, `scripts/install.sh -p ../my-app android`. Options:
`-a agents|claude|all`, `-c` to copy instead of symlinking `.claude/skills` (Windows without
symlinks).

### Manually

Copy a skill folder (for example `skills/kotlin/kotlin-coroutines/`) to one of:

| Agent | Project | User-wide |
|---|---|---|
| Codex, Cursor, Copilot, OpenCode and most agents | `.agents/skills/<name>/` | `~/.agents/skills/<name>/` |
| Gemini CLI | `.agents/skills/` or `.gemini/skills/` | `~/.agents/skills/` or `~/.gemini/skills/` |
| Antigravity | `.agents/skills/` | `~/.gemini/config/skills/` |
| Claude Code | `.claude/skills/<name>/` | `~/.claude/skills/<name>/` |

Keep one copy in `.agents/skills/` and symlink it from `.claude/skills/` so every agent reads the
same files.

### Point the agent at the skills

Agents load a skill when its description matches the task. In a project, reinforce it in
`AGENTS.md` (and `CLAUDE.md` with `@AGENTS.md`):

```markdown
Before changing code, load the matching skill:
- Coroutines / Flow: `.agents/skills/kotlin-coroutines/SKILL.md`
- Any Kotlin code: `.agents/skills/kotlin-optimization/SKILL.md`
- Compose UI: `.agents/skills/compose-craft/SKILL.md` + `.agents/skills/jetpack-compose-performance/SKILL.md`
- Repositories and sync: `.agents/skills/offline-first-sync/SKILL.md`
```

Project-specific rules (business workflows, module boundaries, backend schema) stay in the
project's own `AGENTS.md` or in a project skill; these skills stay generic.

## Updating

```bash
npx skills update          # skills CLI
/plugin marketplace update # Claude Code
```

Or re-run the install script: it replaces the installed folders.

## Repository layout

```text
skills/
  kotlin/                 language-level skills, any Kotlin project
    kotlin-coroutines/
      SKILL.md            rules, decision tables, checklist
      references/         one topic per file, loaded on demand
    kotlin-optimization/
    kotlin-code-quality/
  android/                Android and KMP app skills, complementing android/skills
    compose-craft/
    offline-first-sync/
  <domain>/               ios, web, backend... when they arrive
templates/SKILL.md        starting point for a new skill
scripts/install.sh        installer for .agents/skills and .claude/skills
scripts/validate.py       format checks (frontmatter, names, links, marketplace)
.claude-plugin/           Claude Code marketplace, one plugin per domain
AGENTS.md                 rules for writing skills in this repository
```

## Adding a skill

1. Copy `templates/SKILL.md` to `skills/<domain>/<skill-name>/SKILL.md` (folder name = `name`).
2. Keep `SKILL.md` short; put details in `references/`.
3. Add it to `.claude-plugin/marketplace.json` and to the catalog above.
4. Run `python3 scripts/validate.py` (CI runs it on every PR).

## License

[Apache 2.0](LICENSE).
