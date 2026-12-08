# Unity Game Studio

**A complete game-studio team for Claude Code, built for Unity.**

Unity Game Studio is a drop-in `.claude/` folder that turns
[Claude Code](https://docs.claude.com/en/docs/claude-code) into a structured
game-development studio. Instead of one general-purpose assistant, you get
39 specialized subagents (directors, leads and specialists), 78 slash-command
skills that cover the full lifecycle from concept to release, 13 hooks that
guard commits and keep session state, and 13 path-scoped rules that enforce
Unity C# standards in the right folders.

It is a Unity-only edition of
[Claude Code Game Studios](https://github.com/Donchitos/Claude-Code-Game-Studios)
(MIT), extended with Unity-specific skills (Unity CLI automation, prefab
architecture, project-wide rename/reskin) and documentation for the
GameFoundation runtime framework.

| | Count | Where | Catalog |
|---|---|---|---|
| Agents | 39 | `.claude/agents/` | [docs/agents.md](docs/agents.md) |
| Skills (slash commands) | 78 | `.claude/skills/` | [docs/skills.md](docs/skills.md) |
| Hooks | 13 | `.claude/hooks/` | [docs/hooks-and-rules.md](docs/hooks-and-rules.md) |
| Path-scoped rules | 13 | `.claude/rules/` | [docs/hooks-and-rules.md](docs/hooks-and-rules.md#path-scoped-rules) |
| Reference docs & templates | 60+ | `.claude/docs/` | [docs/architecture.md](docs/architecture.md#reference-docs) |

---

## Quick start

```bash
git clone <this-repo-url> unity-game-studio
unity-game-studio/scripts/install.sh /path/to/YourUnityProject
cd /path/to/YourUnityProject
claude
```

Then, inside Claude Code:

```
/start
```

`/start` asks where you are (no idea yet, a concept, a prototype, an existing
project) and routes you to the right workflow. At any later point, `/help`
reads your project's state and tells you what to do next.

Full instructions: **[docs/getting-started.md](docs/getting-started.md)**.

---

## What you get

### A studio hierarchy

```
Tier 1 — Directors (Opus)      creative-director · technical-director · producer
Tier 2 — Department leads      game-designer · lead-programmer · art-director · audio-director
                               narrative-director · qa-lead · release-manager · localization-lead
Tier 3 — Specialists           gameplay/engine/ai/network/ui/tools programmers, systems/level/economy
                               designers, technical-artist, sound-designer, writer, qa-tester, ...
Unity specialists              unity-specialist → dots · shader · addressables · ui
```

Agents delegate down, escalate up, and consult across departments following
the rules in [`.claude/docs/coordination-rules.md`](.claude/docs/coordination-rules.md).
See [docs/architecture.md](docs/architecture.md).

### A full lifecycle of skills

| Phase | Example skills |
|---|---|
| Concept | `/brainstorm`, `/setup-engine`, `/art-bible`, `/map-systems` |
| Systems design | `/design-system`, `/design-review`, `/review-all-gdds`, `/consistency-check` |
| Technical setup | `/create-architecture`, `/architecture-decision`, `/create-control-manifest` |
| Pre-production | `/prototype`, `/vertical-slice`, `/create-epics`, `/create-stories`, `/test-setup` |
| Production | `/sprint-plan`, `/dev-story`, `/story-done`, `/code-review`, `/bug-report` |
| Polish | `/perf-profile`, `/balance-check`, `/playtest-report`, `/team-polish` |
| Release | `/release-checklist`, `/launch-checklist`, `/patch-notes`, `/hotfix` |
| Unity tooling | `/unity-cli`, `/unity-local-controller`, `/unity-prefab-architect`, `/unity-script-chameleon` |

The full list with arguments is in [docs/skills.md](docs/skills.md); the
end-to-end flow is in [docs/workflows.md](docs/workflows.md).

### Guardrails

- **Collaborative, not autonomous** — every agent follows
  *Question → Options → Decision → Draft → Approval* and asks before writing files.
- **Director gates** — reviews by the creative/technical directors and the
  producer at key steps, with three intensities (`full`, `lean`, `solo`).
- **Hooks** — commit and push validation, asset naming checks, gap detection,
  and a session checkpoint that survives context compaction.
- **Path-scoped rules** — gameplay, engine, UI, AI, network, shader, test and
  prototype code each get their own standards, loaded only when relevant.
- **Safe defaults** — `settings.json` denies `rm -rf`, force pushes, hard
  resets, `sudo` and reading `.env` files.

---

## Repository layout

```
.claude/                 The kit itself — copy this into a Unity project
  agents/                39 subagent definitions
  skills/                78 skills (one folder each, SKILL.md + references/scripts)
  hooks/                 13 bash hooks wired in settings.json
  rules/                 13 path-scoped coding standards
  docs/                  Studio reference docs, templates, GameFoundation framework docs
  scripts/               Helper scripts for the publish and UI audit processes
  settings.json          Hooks, permissions, status line
templates/CLAUDE.md      Project-root CLAUDE.md template
scripts/install.sh       Installs the kit into a Unity project (merge or --force)
scripts/gen-catalog.py   Regenerates docs/agents.md, docs/skills.md, docs/hooks-and-rules.md
docs/                    Documentation for this repository (you are here)
```

## Documentation

| Document | What it covers |
|---|---|
| [Getting started](docs/getting-started.md) | Requirements, installation, first session, review modes |
| [Architecture](docs/architecture.md) | How agents, skills, hooks, rules and docs fit together |
| [Workflows](docs/workflows.md) | The concept → release pipeline and common day-to-day loops |
| [Customization](docs/customization.md) | Adding agents/skills/rules, adapting to your project, troubleshooting |
| [Agent catalog](docs/agents.md) | Every agent, its model tier and what it does |
| [Skill catalog](docs/skills.md) | Every slash command and its arguments |
| [Hooks & rules](docs/hooks-and-rules.md) | Every hook, its event, and every path-scoped rule |
| [Publish process](.claude/docs/publish-process.md) | Google Play / App Store release steps, Ads QA, ad gate, gate card |
| [UI audit](.claude/docs/ui-audit.md) | Button / UI item checklist, measuring, severity and routing |
| [GameFoundation](.claude/docs/frameworks/gamefoundation/README.md) | Optional Unity runtime framework the kit's rules know about |

## Requirements

- [Claude Code](https://docs.claude.com/en/docs/claude-code)
- Git and Bash (Git Bash on Windows)
- Unity (any recent LTS; Unity 6 recommended)
- Recommended: `jq` (used by several hooks) and Python 3 (data-file validation, catalog generator)

## License

MIT — see [LICENSE](LICENSE). Based on
[Claude Code Game Studios](https://github.com/Donchitos/Claude-Code-Game-Studios)
by Donchitos, also MIT; the original copyright notice is kept in `LICENSE`.
