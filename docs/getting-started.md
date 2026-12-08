# Getting started

This guide takes you from an empty folder (or an existing Unity project) to a
working studio session in Claude Code.

## 1. Requirements

| Tool | Required? | Why |
|---|---|---|
| [Claude Code](https://docs.claude.com/en/docs/claude-code) | Yes | Runs the agents, skills and hooks |
| Git | Yes | Version control; the commit/push hooks inspect git commands |
| Bash | Yes | Every hook is a bash script. On Windows use Git Bash |
| Unity | Yes | Any recent LTS. Unity 6 is recommended |
| `jq` | Recommended | Several hooks parse the JSON Claude Code sends them; without it they fall back to simpler parsing |
| Python 3 | Recommended | JSON validation in hooks, and `scripts/gen-catalog.py` |
| `rsync` | For `install.sh` | Preinstalled on macOS and most Linux distributions; on Windows use WSL or copy the folder by hand |

Every hook fails gracefully when an optional tool is missing: nothing breaks,
you only lose that check. Details: [`.claude/docs/setup-requirements.md`](../.claude/docs/setup-requirements.md).

## 2. Install the kit into a Unity project

### Option A — install script (recommended)

```bash
git clone <this-repo-url> unity-game-studio
unity-game-studio/scripts/install.sh /path/to/YourUnityProject
```

The script:

1. copies `.claude/` into the project **without overwriting files that already exist**
   (pass `--force` as a second argument to overwrite them);
2. copies `templates/CLAUDE.md` to the project root if there is no `CLAUDE.md` yet;
3. creates the working folders the skills use (`design/gdd`, `docs/architecture`,
   `production/...`, `tests/EditMode`, `tests/PlayMode`, `prototypes`);
4. adds personal and generated files to `.gitignore`
   (`.claude/settings.local.json`, `CLAUDE.local.md`, `production/session-logs/`,
   `production/session-state/`).

### Option B — copy by hand

1. Copy this repository's `.claude/` folder to the root of your Unity project
   (next to `Assets/` and `ProjectSettings/`).
2. Copy `templates/CLAUDE.md` to the project root as `CLAUDE.md`.
3. Make the hooks executable: `chmod +x .claude/hooks/*.sh`.

### Option C — start from scratch

Clone this repository, create a new Unity project inside the clone (or move the
clone's contents into a new Unity project folder), then copy
`templates/CLAUDE.md` to the root.

## 3. Configure the project

Open the project in Claude Code from the project root — hooks, permissions and
rules only load when Claude Code starts in the folder that contains `.claude/`:

```bash
cd /path/to/YourUnityProject
claude
```

Then pin the engine version:

```
/setup-engine unity 6000.0
```

This fills the **Technology Stack** section of `CLAUDE.md`, writes
`.claude/docs/technical-preferences.md` (naming conventions, performance
budgets, specialist routing) and creates `docs/engine-reference/unity/VERSION.md`
so agents know which Unity APIs are safe to use.

## 4. Your first session

Run:

```
/start
```

`/start` asks where you are and routes you:

| You have... | You are routed to |
|---|---|
| No idea yet | `/brainstorm` to explore concepts |
| A vague idea | `/brainstorm` seeded with your idea, then the concept phase |
| A clear concept | `/setup-engine` → `/art-bible` → `/map-systems` |
| An existing project | `/adopt` to audit existing artifacts and fill the gaps |

At any later point, run `/help`. It reads `.claude/docs/workflow-catalog.yaml`,
checks which artifacts exist in your project, and tells you which step comes next.

## 5. Choose a review mode

Director gates are reviews by `creative-director`, `technical-director`,
`producer` and other leads at key points of a workflow. Their intensity is set
in `production/review-mode.txt` (one word), and `/start` asks you for it:

| Mode | What runs | Good for |
|---|---|---|
| `full` | Every gate in every skill | Teams, learning the workflow, high-stakes work |
| `lean` | Only phase gates (`/gate-check`) | **Default** — solo developers and small teams |
| `solo` | No gates | Game jams, prototypes, maximum speed |

Any gate-using skill also accepts a per-run override:

```
/architecture-decision "Save system" --review full
/prototype grappling-hook --review solo
```

Gate definitions: [`.claude/docs/director-gates.md`](../.claude/docs/director-gates.md).

## 6. Talk to agents directly

You don't need a slash command to use an agent. Describe the task and Claude
Code delegates to the agent whose description fits, or name the agent:

```
Ask the unity-ui-specialist to review Assets/Scripts/UI/ShopScreen.cs
Have the economy-designer propose a soft-currency sink for the shop
Use the technical-director to choose between Addressables and Resources for our DLC
```

See the [agent catalog](agents.md) for every role.

## 7. Personal overrides

Two files let you customize without affecting teammates (both are gitignored):

- `CLAUDE.local.md` at the project root — personal preferences
  (template: [`.claude/docs/CLAUDE-local-template.md`](../.claude/docs/CLAUDE-local-template.md))
- `.claude/settings.local.json` — personal permissions and settings
  (template: [`.claude/docs/settings-local-template.md`](../.claude/docs/settings-local-template.md))

## Next steps

- [Workflows](workflows.md) — the concept → release pipeline
- [Architecture](architecture.md) — how the pieces fit together
- [Customization](customization.md) — adapting the kit, troubleshooting
