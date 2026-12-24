#!/usr/bin/env bash
# Install skills from this repository into a project or into the user profile.
#
# Usage:
#   scripts/install.sh [options] [SKILL|DOMAIN ...]
#
# Without SKILL/DOMAIN arguments, every skill is installed. A DOMAIN is a folder
# of skills/ (kotlin, android, ...); a SKILL is a skill folder name.
#
# Options:
#   -g, --global         install into the user profile (~/.agents/skills, ~/.claude/skills)
#   -p, --project DIR    install into DIR (default: current directory)
#   -a, --agent AGENT    agents | claude | all (default: all)
#                          agents: .agents/skills  (Codex, Gemini CLI, Antigravity, Cursor,
#                                  Copilot, OpenCode and every agent reading .agents/)
#                          claude: .claude/skills  (Claude Code)
#   -c, --copy           copy into .claude/skills instead of symlinking to .agents/skills
#   -l, --list           list available skills and exit
#   -h, --help           show this help
#
# Remote use:
#   curl -fsSL https://raw.githubusercontent.com/sirambd/skills/main/scripts/install.sh | bash -s -- kotlin
set -euo pipefail

REPO_URL="${SKILLS_REPO_URL:-https://github.com/sirambd/skills}"
scope="project"
target="$PWD"
agent="all"
copy_claude=false
list_only=false
selection=()

usage() { sed -n '2,24p' "$0" 2>/dev/null | sed 's/^# \{0,1\}//'; }

while (($#)); do
    case "$1" in
        -g|--global) scope="global" ;;
        -p|--project) target="$2"; shift ;;
        -a|--agent) agent="$2"; shift ;;
        -c|--copy) copy_claude=true ;;
        -l|--list) list_only=true ;;
        -h|--help) usage; exit 0 ;;
        -*) echo "Unknown option: $1" >&2; exit 2 ;;
        *) selection+=("$1") ;;
    esac
    shift
done

case "$agent" in agents|claude|all) ;; *) echo "Unknown agent: $agent" >&2; exit 2 ;; esac

# Locate the skills/ folder: next to this script, or a fresh shallow clone.
source_root=""
if [[ -n "${BASH_SOURCE[0]:-}" && -f "${BASH_SOURCE[0]}" ]]; then
    candidate="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
    [[ -d "$candidate/skills" ]] && source_root="$candidate"
fi
if [[ -z "$source_root" ]]; then
    tmp="$(mktemp -d)"
    trap 'rm -rf "$tmp"' EXIT
    git clone --quiet --depth 1 "$REPO_URL" "$tmp/skills-repo"
    source_root="$tmp/skills-repo"
fi

# Every skill folder: skills/<domain>/<skill>/SKILL.md
mapfile -t all_skills < <(find "$source_root/skills" -mindepth 3 -maxdepth 3 -name SKILL.md -exec dirname {} \; | sort)

if $list_only; then
    for dir in "${all_skills[@]}"; do
        printf '%-10s %s\n' "$(basename "$(dirname "$dir")")" "$(basename "$dir")"
    done
    exit 0
fi

selected=()
for dir in "${all_skills[@]}"; do
    name="$(basename "$dir")"
    domain="$(basename "$(dirname "$dir")")"
    if ((${#selection[@]} == 0)); then
        selected+=("$dir")
        continue
    fi
    for wanted in "${selection[@]}"; do
        if [[ "$wanted" == "$name" || "$wanted" == "$domain" ]]; then
            selected+=("$dir")
            break
        fi
    done
done

if ((${#selected[@]} == 0)); then
    echo "No skill matches: ${selection[*]}. Run with --list." >&2
    exit 1
fi

if [[ "$scope" == "global" ]]; then
    agents_dir="$HOME/.agents/skills"
    claude_dir="$HOME/.claude/skills"
else
    agents_dir="$target/.agents/skills"
    claude_dir="$target/.claude/skills"
fi

install_copy() { # source destination
    rm -rf "$2"
    mkdir -p "$(dirname "$2")"
    cp -R "$1" "$2"
}

for dir in "${selected[@]}"; do
    name="$(basename "$dir")"
    if [[ "$agent" == "agents" || "$agent" == "all" ]]; then
        install_copy "$dir" "$agents_dir/$name"
        echo "installed $name -> $agents_dir/$name"
    fi
    if [[ "$agent" == "claude" || "$agent" == "all" ]]; then
        if [[ "$agent" == "all" && "$copy_claude" == false ]]; then
            mkdir -p "$claude_dir"
            rm -rf "${claude_dir:?}/$name"
            if [[ "$scope" == "global" ]]; then
                ln -s "$agents_dir/$name" "$claude_dir/$name"
            else
                ln -s "../../.agents/skills/$name" "$claude_dir/$name"
            fi
            echo "linked    $name -> $claude_dir/$name"
        else
            install_copy "$dir" "$claude_dir/$name"
            echo "installed $name -> $claude_dir/$name"
        fi
    fi
done
