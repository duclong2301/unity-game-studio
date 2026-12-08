# Unity Game Studio — Project Configuration

This project is developed with the Unity Game Studio agent kit: a team of
Claude Code subagents, slash-command skills, hooks and path-scoped rules
organized like a real game studio. Each agent owns one domain.

## Technology Stack

- **Engine**: Unity [VERSION — e.g. 6000.0 LTS]
- **Language**: C#
- **Render Pipeline**: [URP / HDRP / Built-in]
- **Target Platforms**: [Android / iOS / PC / Console / WebGL]
- **Version Control**: Git with trunk-based development
- **Build System**: Unity Build Pipeline (batchmode via the Unity CLI)
- **Asset Pipeline**: [Addressables / Resources / Asset Bundles]

> Run `/setup-engine unity [version]` to fill this section and generate
> `.claude/docs/technical-preferences.md`.

## Project Structure

@.claude/docs/directory-structure.md

## Technical Preferences

@.claude/docs/technical-preferences.md

## Coordination Rules

@.claude/docs/coordination-rules.md

## Collaboration Protocol

**User-driven collaboration, not autonomous execution.**
Every task follows: **Question → Options → Decision → Draft → Approval**

- Agents ask "May I write this to [filepath]?" before using Write/Edit tools
- Agents show drafts or summaries before asking for approval
- Multi-file changes need explicit approval for the full changeset
- No commits without the user's instruction

Full protocol: @.claude/docs/collaboration-protocol.md

> **First session?** Run `/start` for guided onboarding, or `/help` to see
> what to do next at any point.

## Coding Standards

@.claude/docs/coding-standards.md

## Context Management

Read `.claude/docs/context-management.md` on demand. The one load-bearing
convention: **`production/session-state/active.md` is the session
checkpoint.** Read it first after any compaction, crash or `/clear`.
