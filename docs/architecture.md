# Architecture

Unity Game Studio is made of five kinds of building blocks, all plain files
under `.claude/` that Claude Code loads natively. Nothing here is a server or
a plugin runtime: you can read, diff and edit every piece.

```
                ┌──────────────────────── CLAUDE.md ─────────────────────────┐
                │ tech stack · imports coordination rules, coding standards  │
                └──────────────┬─────────────────────────────────────────────┘
                               │ always in context
     you ──► /skill ──► SKILL.md workflow ──► spawns agents ──► agents read/write project files
                               │                    │                       │
                        reads docs/templates   preloaded skills       rules/ load by path
                               │                    │                       │
                        hooks fire on events (session start/stop, tool use, compaction)
```

## 1. Agents (`.claude/agents/*.md`)

Each agent is a Claude Code **subagent**: a markdown file whose YAML
frontmatter declares its name, description, tools, model and limits, and whose
body is its system prompt.

```yaml
---
name: unity-specialist
description: "The Unity Engine Specialist is the authority on all Unity-specific patterns..."
tools: Read, Glob, Grep, Write, Edit, Bash, Task
model: sonnet
maxTurns: 20
skills: [...]          # optional: skills preloaded into the agent
memory: user           # optional: persistent per-agent memory
---
```

Claude Code chooses an agent when its `description` matches the task, or you
can name one explicitly. Agents are organized in three tiers:

| Tier | Model | Role | Examples |
|---|---|---|---|
| 1 — Directors | Opus | Binding decisions, conflict resolution, phase gates | `creative-director`, `technical-director`, `producer` |
| 2 — Leads | Sonnet | Own a department, review specialists' work | `game-designer`, `lead-programmer`, `art-director`, `qa-lead`, `release-manager` |
| 3 — Specialists | Sonnet / Haiku | Execute within a domain | `gameplay-programmer`, `systems-designer`, `technical-artist`, `qa-tester` |
| Unity | Sonnet | Engine authority and sub-systems | `unity-specialist` → `unity-dots-specialist`, `unity-shader-specialist`, `unity-addressables-specialist`, `unity-ui-specialist` |

### Coordination rules

Defined in [`.claude/docs/coordination-rules.md`](../.claude/docs/coordination-rules.md)
and [`.claude/docs/agent-coordination-map.md`](../.claude/docs/agent-coordination-map.md):

- **Vertical delegation** — directors delegate to leads, leads to specialists.
  Directors do not skip tiers for complex work.
- **Horizontal consultation** — agents on the same tier may consult each other
  but cannot make binding decisions outside their domain.
- **Conflict resolution** — design conflicts go to `creative-director`,
  technical conflicts to `technical-director`, scope conflicts to `producer`.
- **Change propagation** — a change that touches several departments is
  coordinated by `producer`.
- **No unilateral cross-domain changes** — an agent never edits files outside
  its domain without explicit delegation.

## 2. Skills (`.claude/skills/<name>/SKILL.md`)

Skills are slash commands. Each one is a folder with a `SKILL.md` (frontmatter
+ step-by-step workflow) and optional `references/`, `scripts/` and `templates/`.

```yaml
---
name: sprint-plan
description: "Generates a new sprint plan or updates an existing one..."
argument-hint: "[new|update|status] [--review full|lean|solo]"
user-invocable: true
allowed-tools: Read, Glob, Grep, Write, Edit, Task, AskUserQuestion
model: sonnet
---
```

Skills fall into a few families:

| Family | Purpose | Examples |
|---|---|---|
| Navigation | Find out where you are and what's next | `/start`, `/help`, `/project-stage-detect`, `/onboard` |
| Authoring | Produce a document from a template, section by section | `/brainstorm`, `/design-system`, `/art-bible`, `/create-architecture` |
| Review | Check artifacts against standards and each other | `/design-review`, `/architecture-review`, `/consistency-check`, `/gate-check` |
| Production | Plan and track work | `/sprint-plan`, `/create-epics`, `/create-stories`, `/dev-story`, `/story-done` |
| QA | Test planning and evidence | `/qa-plan`, `/smoke-check`, `/regression-suite`, `/soak-test`, `/test-flakiness` |
| Team orchestration | Run several agents on one feature in a fixed order | `/team-combat`, `/team-ui`, `/team-audio`, `/team-release`, `/team-polish` |
| Unity tooling | Drive the Unity Editor and project | `/unity-cli`, `/unity-local-controller`, `/unity-prefab-architect`, `/unity-script-chameleon` |
| Meta | Maintain the kit itself | `/skill-test`, `/skill-improve` |

### Director gates

Many authoring and planning skills call **gates**: named reviews by a director
or lead (for example `CD-PILLARS`, `TD-ARCHITECTURE`, `PR-SPRINT`). Gate
prompts live in one place, [`.claude/docs/director-gates.md`](../.claude/docs/director-gates.md),
so skills reference them by ID instead of embedding prompts. Gate intensity is
controlled by `production/review-mode.txt` (`full` / `lean` / `solo`) or a
per-run `--review` flag. Verdicts are advisory: the user always decides.

## 3. Hooks (`.claude/hooks/*.sh`)

Bash scripts wired to Claude Code events in `.claude/settings.json`:

| Event | Hooks | What they do |
|---|---|---|
| SessionStart | `session-start.sh`, `detect-gaps.sh` | Print branch, stage, active sprint; flag code without design docs |
| PreToolUse (Bash) | `validate-commit.sh`, `validate-push.sh` | Before `git commit`: block invalid JSON data files, warn on design docs missing required sections, hardcoded gameplay values and unassigned TODOs. Before `git push`: warn on pushes to protected branches |
| PostToolUse (Write/Edit) | `validate-assets.sh`, `validate-skill-change.sh` | Asset naming/JSON checks; suggest `/skill-test` after editing a skill |
| PreCompact / PostCompact | `pre-compact.sh`, `post-compact.sh` | Dump session state before compaction and restore it after |
| SubagentStart / SubagentStop | `log-agent.sh`, `log-agent-stop.sh` | Audit trail of which agents ran |
| Stop | `session-stop.sh` | Session summary log |
| Notification | `notify.sh` | Desktop notification (macOS, Linux, Windows) |
| statusLine | `statusline.sh` | Context %, model, production stage, current epic/story |

A hook that exits with code 2 blocks the tool call and shows its message to
Claude; exit 0 allows it. Full schemas: [`.claude/docs/hooks-reference.md`](../.claude/docs/hooks-reference.md).

## 4. Rules (`.claude/rules/*.md`)

Rules are coding standards with a `paths:` frontmatter. Claude Code loads a
rule only when it reads or edits a matching file, so gameplay code gets
gameplay rules and shaders get shader rules without bloating every session.

```yaml
---
paths:
  - "src/**/*.cs"
  - "Assets/Scripts/**/*.cs"
---
# Unity C# Gameplay Code Rules
- ALL gameplay values MUST come from ScriptableObjects or config files — NEVER hardcoded
...
```

Two rules have no `paths` and always apply: `agent-rules.md` (agents label
their role and action) and `multi-mode-architecture.md` (default to an
App Shell / Game Module / Sub-Mode structure with assembly definitions).
Full list: [hooks-and-rules.md](hooks-and-rules.md#path-scoped-rules).

## 5. Reference docs and templates (`.claude/docs/`) {#reference-docs}

| Document | Purpose |
|---|---|
| `coordination-rules.md`, `agent-coordination-map.md`, `agent-roster.md` | Who does what, who reports to whom, model tiers |
| `collaboration-protocol.md` | The Question → Options → Decision → Draft → Approval loop |
| `coding-standards.md`, `technical-preferences.md` | C# / Unity standards; per-project engine settings |
| `director-gates.md` | Every gate prompt, by ID |
| `context-management.md` | File-backed session state, compaction recovery |
| `directory-structure.md` | Expected project layout (`Assets/`, `design/`, `docs/`, `production/`, `tests/`) |
| `workflow-catalog.yaml` | Machine-readable phase/step catalog used by `/help` |
| `skills-reference.md`, `rules-reference.md`, `hooks-reference.md`, `quick-start.md` | Upstream reference guides |
| `templates/` | 30+ document templates: GDD, ADR, art bible, UX spec, sprint plan, release checklist, post-mortem... |
| `publish-process.md` | Mobile store publish: studio defaults, pre-flight, Ads QA, Android and iOS steps, gate card, release record |
| `ui-audit.md` | Per-item UI audit checklist (groups A-I), measuring method, severity S1-S4, routing |
| `frameworks/gamefoundation/` | Architecture docs for the GameFoundation Unity framework (below) |

Helper scripts used by these processes live in `.claude/scripts/`:

| Script | Purpose |
|---|---|
| `contrast.py` | WCAG contrast ratio for two hex colours; exit 0 if it passes 4.5:1 |
| `legal-links-check.sh` | Checks that privacy-policy / terms links exist in the project (and optionally match the store listing) |

## 6. Project state lives in files

Agents do not rely on conversation memory. Everything durable is a file in
the Unity project:

```
design/          GDDs, systems index, UX specs, narrative, economy
docs/            architecture, ADRs, engine reference (VERSION.md)
production/      stage.txt, review-mode.txt, sprints/, milestones/, epics/, stories/, qa/
production/session-state/active.md   ← the session checkpoint
```

`production/session-state/active.md` is the checkpoint the compaction hooks
read and write, so a session can be resumed after a crash, `/clear` or
compaction. This is why the kit works across many sessions and many agents.

## 7. GameFoundation (optional runtime framework)

The rules and some docs know about **GameFoundation**, a Unity runtime
framework with a layered assembly architecture (Core → DataSystem → UI →
Services), a tiered manager boot sequence, an AOT-safe event system, a
binary save system with pluggable collections, and a 5-layer UI manager
(Scene, Popup, Dialog, Toast, Loading).

You don't need GameFoundation to use the kit. If your project uses it, the
rules for `Assets/GameFoundation/**` and the docs in
[`.claude/docs/frameworks/gamefoundation/`](../.claude/docs/frameworks/gamefoundation/README.md)
give agents the architecture they must respect:

| Doc | Covers |
|---|---|
| `README.md` | Overview, design principles, naming conventions, when to use it |
| `assembly-architecture.md` | Assembly layers, the Manager contract (tier/priority), boot flow, AOT constraints, logging |
| `datamanager-architecture.md` | Binary save/load with Inspector-registered collections |
| `gamestate-architecture.md` | Two-layer state machine (GameStateManager + GameplayController) |
| `gamestate-simplified.md` | GameStateManager only |
| `uimanager-architecture.md` | The 5-layer SOLID UI system |
