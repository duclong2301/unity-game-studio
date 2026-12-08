# Customization

Everything in the kit is plain markdown, YAML frontmatter and bash. This page
covers the common changes and how to keep the kit healthy while you make them.

## Adapting the kit to your project

| What | Where |
|---|---|
| Engine version, render pipeline, platforms | `CLAUDE.md` → *Technology Stack* (or run `/setup-engine`) |
| Naming conventions, performance budgets, allowed packages, specialist routing | `.claude/docs/technical-preferences.md` |
| C# style and Unity standards | `.claude/docs/coding-standards.md` and `.claude/rules/*.md` |
| Folder layout the skills expect | `.claude/docs/directory-structure.md` |
| How strict reviews are | `production/review-mode.txt` (`full` / `lean` / `solo`) |
| Personal preferences (not committed) | `CLAUDE.local.md`, `.claude/settings.local.json` |

### Point the rules at your folders

Rules apply by path. If your gameplay code lives in `Assets/_Game/Scripts/`
instead of `Assets/Scripts/`, edit the `paths:` list of each rule:

```yaml
---
paths:
  - "Assets/_Game/Scripts/**/*.cs"
---
```

Then run `python3 scripts/gen-catalog.py` (in this repository) if you want the
catalog in `docs/hooks-and-rules.md` to reflect the change.

## Adding an agent

1. Create `.claude/agents/<name>.md`:

   ```markdown
   ---
   name: monetization-designer
   description: "Designs ad placements, IAP catalogs and pricing for free-to-play games. Use when deciding where rewarded ads go, what to sell, or how to price it."
   tools: Read, Glob, Grep, Write, Edit, WebSearch
   model: sonnet
   maxTurns: 20
   ---
   You are the Monetization Designer for a Unity game project...

   ## Collaboration Protocol
   (copy the section from an existing agent — it keeps the
   Question → Options → Decision → Draft → Approval loop consistent)
   ```

2. Write a **specific** `description`: it is how Claude Code decides when to
   delegate to the agent. Say what the agent does *and* when to use it.
3. Pick the tier: Opus for directors that make binding cross-department
   decisions, Sonnet for leads and specialists, Haiku for read-only or
   formatting work.
4. Add it to [`.claude/docs/agent-roster.md`](../.claude/docs/agent-roster.md)
   and [`.claude/docs/agent-coordination-map.md`](../.claude/docs/agent-coordination-map.md)
   so other agents know who to consult and who it reports to.
5. Regenerate the catalog: `python3 scripts/gen-catalog.py`.

## Adding a skill

1. Create `.claude/skills/<name>/SKILL.md`:

   ```markdown
   ---
   name: ad-placement-review
   description: "Reviews every rewarded and interstitial ad placement against the design and store policies. Use before a release or after changing ad flows."
   argument-hint: "[path-or-scope] [--review full|lean|solo]"
   user-invocable: true
   allowed-tools: Read, Glob, Grep, Write, AskUserQuestion, Task
   model: sonnet
   ---

   # Ad Placement Review

   ## Phase 1: Gather context
   ...
   ## Phase 2: ...
   ```

2. Keep `SKILL.md` focused on the workflow; move long reference material into
   `references/*.md` and deterministic work into `scripts/`, and tell the
   skill when to read or run them.
3. If the skill is part of the phase pipeline, add a step to
   [`.claude/docs/workflow-catalog.yaml`](../.claude/docs/workflow-catalog.yaml)
   so `/help` can recommend it.
4. If it needs a director review, reference a gate ID from
   [`.claude/docs/director-gates.md`](../.claude/docs/director-gates.md)
   instead of writing a new review prompt inline.
5. Run `/skill-test` on it (the `validate-skill-change.sh` hook reminds you),
   then regenerate the catalog.

## Adding a rule

Create `.claude/rules/<name>.md` with a `paths:` frontmatter and a short list
of concrete, checkable rules. Prefer "MUST / NEVER + reason" over general
advice; rules are loaded into context whenever a matching file is touched, so
keep them short.

## Adding or changing a hook

1. Put the script in `.claude/hooks/` and make it executable.
2. Wire it in `.claude/settings.json` under the right event.
3. Read the event's JSON from stdin (prefer `jq`, fall back to `grep`, as the
   existing hooks do), print guidance to stdout, and use the exit code:
   `0` = allow, `2` = block the tool call and show stderr to Claude.
4. Keep hooks fast (the timeouts in `settings.json` are 5–15 s) and make them
   degrade gracefully when an optional tool is missing.

## Permissions

`.claude/settings.json` ships an allow-list of read-only commands and a
deny-list for destructive ones (`rm -rf`, force pushes, `git reset --hard`,
`git clean -f`, `sudo`, `chmod 777`, reading or writing `.env` files). Add
project-wide rules there; add personal ones to `.claude/settings.local.json`.

## Keeping the kit in sync across projects

The kit is meant to be copied into each Unity project. To pull updates from
this repository into a project later:

```bash
cd unity-game-studio && git pull
scripts/install.sh /path/to/YourUnityProject          # adds new files, keeps your edits
scripts/install.sh /path/to/YourUnityProject --force  # overwrites kit files with this version
```

If you customize kit files heavily, keep your project's `.claude/` under git
and review `git diff .claude/` after a `--force` install.

## Troubleshooting

| Symptom | Cause / fix |
|---|---|
| Hooks don't run, agents/skills not found | Claude Code was started outside the project root. Start it in the folder that contains `.claude/` |
| `permission denied` on a hook | `chmod +x .claude/hooks/*.sh` |
| Hooks print JSON parsing warnings | Install `jq` |
| `/help` recommends steps you already did | The artifact isn't where the catalog expects it. Check paths in `.claude/docs/workflow-catalog.yaml` and `.claude/docs/directory-structure.md`, or run `/adopt` |
| Too many review prompts | Switch to `lean` or `solo` in `production/review-mode.txt`, or pass `--review solo` |
| Agents use outdated Unity APIs | Run `/setup-engine unity [version]` so `docs/engine-reference/unity/VERSION.md` pins the version and its known API changes |
| `/unity-script-chameleon` Phase 1b fails | Set `ANTHROPIC_API_KEY`; the script falls back to an identity mapping for a batch when an API call fails |

## Known limitations

- Some skills still contain notes for Godot and Unreal inherited from the
  multi-engine upstream template (for example in `/setup-engine`,
  `/test-setup`, `/smoke-check`). They are harmless: the Unity branches are
  the ones that apply.
- `/unity-script-chameleon` documents Phase 2/3 details in
  `references/phase2_class_rename.md`, which is still a stub, and refers to a
  `phase0_scanner.py` that is not bundled; Phase 0 can be done with the Unity
  CLI branch described in `references/phase0_deep_scan.md`.
- `notify.sh` shows desktop notifications on macOS (`osascript`), Linux
  (`notify-send`, if installed) and Windows (PowerShell); elsewhere it only
  prints the message.
