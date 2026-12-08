# Workflows

The studio follows seven phases. Each phase produces documents that the next
phase consumes, and each ends with an optional phase gate (`/gate-check`).
`/help` reads [`.claude/docs/workflow-catalog.yaml`](../.claude/docs/workflow-catalog.yaml)
and the files in your project to tell you which step is next, so you never
have to memorize this page.

**Bold** = required step. Plain = optional. *Repeatable* = run once per system,
story, sprint, etc.

## The pipeline

```
Concept → Systems Design → Technical Setup → Pre-Production → Production → Polish → Release
   └ gate      └ gate            └ gate             └ gate          (loop)       └ gate    └ ship
```

### 1. Concept — develop the idea into a documented concept

| Step | Skill | Output |
|---|---|---|
| Explore ideas | `/brainstorm open` or `/brainstorm [hint]` | Candidate concepts |
| **Pin the engine** | `/setup-engine unity [version]` | `CLAUDE.md` tech stack, `technical-preferences.md`, `docs/engine-reference/unity/VERSION.md` |
| **Game concept** | `/brainstorm [concept]` | `design/gdd/game-concept.md`, `design/pillars.md` |
| Concept review | `/design-review design/gdd/game-concept.md` | Review notes |
| **Art bible** | `/art-bible` | Visual identity spec that gates asset production |
| **Systems map** | `/map-systems` | `design/gdd/systems-index.md` — every system and its dependencies |

### 2. Systems Design — one GDD per system

| Step | Skill | Output |
|---|---|---|
| **System GDDs** *(repeatable)* | `/design-system [system]` | `design/gdd/<system>.md` |
| **Per-system review** *(repeatable)* | `/design-review design/gdd/<system>.md` | Review verdict |
| **Cross-GDD review** | `/review-all-gdds` | Conflicts and gaps across all GDDs |
| Consistency check | `/consistency-check` | Entity/number consistency against `design/registry/` |

For small features you can skip the full GDD with `/quick-design`.

### 3. Technical Setup — architecture before code

| Step | Skill | Output |
|---|---|---|
| **Architecture document** | `/create-architecture` | `docs/architecture/architecture.md` |
| **ADRs** *(repeatable)* | `/architecture-decision [title]` | `docs/architecture/adr-NNN-*.md` |
| **Architecture review** | `/architecture-review` | Coverage and consistency against the GDDs |
| **Control manifest** | `/create-control-manifest` | `docs/architecture/control-manifest.md` — the rules programmers follow |

### 4. Pre-Production — prove it and break it down

| Step | Skill | Output |
|---|---|---|
| Asset specs | `/asset-spec` | Per-asset specifications |
| **UX design** | `/ux-design` → **`/ux-review`** | UX specs, HUD design |
| Prototype | `/prototype [mechanic]` | Throwaway code in `prototypes/` + a prototype report |
| **Epics** | `/create-epics` | `production/epics/` |
| **Stories** | `/create-stories` | `production/stories/` |
| Test setup | `/test-setup` | Unity Test Framework EditMode/PlayMode scaffolding + CI |
| **First sprint** | `/sprint-plan new` | `production/sprints/sprint-001.md` |
| Vertical slice | `/vertical-slice` | A polished, playable slice + report |

### 5. Production — the sprint loop

```
/sprint-plan new ─► /story-readiness ─► /dev-story ─► /code-review ─► /story-done ─┐
       ▲                                                                            │
       └──────────── /retrospective ◄── /sprint-status ◄── (next story) ◄───────────┘
```

| Step | Skill | Notes |
|---|---|---|
| **Plan the sprint** | `/sprint-plan new` | Uses capacity, milestone and backlog |
| Check a story is ready | `/story-readiness [story]` | Acceptance criteria, dependencies, design links |
| **Implement a story** | `/dev-story [story]` | Routes to the right programmer + Unity specialist |
| Code review | `/code-review [path]` | Standards, architecture, control manifest |
| **Close a story** | `/story-done [story]` | Verifies acceptance criteria and test evidence |
| QA plan | `/qa-plan` | Test plan for the sprint or milestone |
| Bugs | `/bug-report` → `/bug-triage` | Structured bug reports and prioritization |
| Scope | `/scope-check`, `/sprint-status`, `/estimate` | Keep the sprint honest |
| Retrospective | `/retrospective` | End-of-sprint lessons |

When a design changes mid-production, `/propagate-design-change` finds every
document and story the change affects.

### 6. Polish

| Step | Skill |
|---|---|
| Performance | `/perf-profile` |
| Balance | `/balance-check` |
| Asset audit | `/asset-audit` |
| **Playtest report** | `/playtest-report` |
| **Polish pass** | `/team-polish` |

Longer-running checks: `/soak-test` (stability over time), `/regression-suite`,
`/smoke-check` (quick build sanity), `/test-flakiness`.

**UI audit.** Before a screen ships, `ux-designer` runs the per-item UI audit in
[`.claude/docs/ui-audit.md`](../.claude/docs/ui-audit.md): hierarchy, states, touch
size and spacing, contrast, labels, icon + text, shape, placement and safe interaction.
`qa-tester` measures hit areas and contrast (`python3 .claude/scripts/contrast.py`),
failures are graded S1-S4 and routed to `ui-programmer` / `unity-ui-specialist`,
`art-director` or `accessibility-specialist`. Open S1 findings block release.

### 7. Release

| Step | Skill |
|---|---|
| **Release checklist** | `/release-checklist` |
| Patch notes / changelog | `/patch-notes`, `/changelog` |
| **Launch checklist** | `/launch-checklist` |
| After launch | `/day-one-patch`, `/hotfix`, `/team-live-ops` |

**Mobile store publish.** For Google Play and the App Store, `release-manager`
follows [`.claude/docs/publish-process.md`](../.claude/docs/publish-process.md):

1. Pre-flight — version bump, release lockdown line in the build log, clean tree,
   legal links (`bash .claude/scripts/legal-links-check.sh <project>`).
2. Ads QA — part A (test ads in every placement) and part B (real ads on the live
   version number), signed off by `qa-lead`.
3. Remote-config ad gate — `isRelease` and `liveVersionCode` stay on the build that is
   live now; raise them only once the new build is live.
4. Store draft — Android production release or iOS TestFlight → submission, using the
   studio defaults table.
5. Gate card — one approval per update; nothing is sent for review or rolled out without it.
6. Release record in `production/release/<version>.md` and the changelog.

## Team skills

`/team-*` skills run several agents on one feature in a fixed order, each
reviewing the previous one's output:

| Skill | Agents involved |
|---|---|
| `/team-combat` | game-designer → gameplay-programmer → ai-programmer → technical-artist → sound-designer → qa-tester |
| `/team-ui` | ux-designer → ui-programmer → art-director → accessibility-specialist |
| `/team-audio` | audio-director → sound-designer → technical-artist → gameplay-programmer |
| `/team-level` | narrative-director → world-builder → level-designer → systems-designer → art-director → accessibility-specialist → qa-tester |
| `/team-narrative` | narrative-director → writer → world-builder → art-director → level-designer → localization-lead |
| `/team-qa` | qa-lead → qa-tester |
| `/team-release` | release-manager → qa-lead → devops-engineer → security-engineer → analytics-engineer → community-manager → producer |
| `/team-live-ops` | live-ops-designer → economy-designer → analytics-engineer → community-manager → narrative-director → writer |
| `/team-polish` | performance-analyst → engine-programmer → technical-artist → sound-designer → tools-programmer → qa-tester |

Each `SKILL.md` lists its exact sequence.

## Unity tooling workflows

| Task | Skill |
|---|---|
| Find, validate and launch Unity Editor installations | `/unity-local-controller` |
| Headless builds, EditMode/PlayMode test runs, compile checks, log parsing | `/unity-cli` |
| Design or refactor prefab hierarchies | `/unity-prefab-architect` |
| Rename every C# symbol in a project (reskin) without breaking GUIDs or serialized data | `/unity-script-chameleon` |

`/unity-script-chameleon` is a multi-phase pipeline:

1. **Phase 0 — deep scan** (read-only): file-system scan + Unity CLI scan → `scan_report.json`
2. **Phase 1a** — Claude asks 4 questions → `reskin_config.json`
3. **Phase 1b** — `scripts/phase1_mapper.py` calls the Anthropic API (needs `ANTHROPIC_API_KEY`) → `class_rename_mapping.md`; a human approves it
4. **Phase 2** — backup (git tag or folder copy), Unity Editor closed
5. **Phase 3** — apply the rename in a fixed order, adding `[FormerlySerializedAs]` for serialized fields, then verify GUIDs and missing scripts

## Starting from an existing project

Run `/adopt`. It audits the artifacts you already have (GDDs, ADRs, stories,
infrastructure) against the templates the skills expect, classifies the gaps
by impact, and produces a migration plan. `/reverse-document` can generate
design or architecture documents from existing code.
