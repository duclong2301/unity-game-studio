# Directory Structure — Unity Game Studio

```
CLAUDE.md                               # Master configuration
.claude/
  settings.json                         # Hooks, permissions, safety rules
  agents/                               # Agent definitions (markdown + YAML frontmatter)
  agent-memory/                         # Persistent per-agent memory (MEMORY.md per agent)
  skills/                               # Slash commands (one subdirectory per skill)
  hooks/                                # Hook scripts (bash)
  rules/                                # Path-scoped coding standards
  docs/
    coding-standards.md                 # C# and Unity coding standards
    coordination-rules.md               # Delegation, model tiers, parallel task protocol
    collaboration-protocol.md           # How agents interact with the user
    context-management.md               # File-backed state and context practices
    technical-preferences.md            # Engine, language, package preferences
    directory-structure.md              # This file
    director-gates.md                   # Named director review gates (CD-*, TD-*, LP-*, AD-*)
    agent-roster.md                     # Full agent catalog with model tiers
    agent-coordination-map.md           # Who consults whom
    workflow-catalog.yaml               # Machine-readable skill/phase catalog
    quick-start.md / skills-reference.md / rules-reference.md / hooks-reference.md
    templates/                          # Document templates (GDDs, ADRs, UX specs, etc.)

Assets/                                 # ACTUAL Unity project content (this repo)
  Scripts/                              # Game C# code (per-game modules)
  GameFoundation/                       # GameFoundation framework (Core, UISystem, Services…)
  Prefabs/ Scenes/ …                    # Unity assets

src/                                    # Logical source layout referenced by rules/docs
  Core/ Gameplay/ UI/ Network/ Audio/ Data/   # (maps to Assets/Scripts + Assets/GameFoundation)

design/                                 # Game Design Documents and references
  gdd/                                  # Game Design Documents (+ systems-index.md)
  registry/                             # entities.yaml — canonical entity registry
  quick-specs/                          # Lightweight specs (/quick-design)
  ux/                                   # UX specs, HUD design, interaction patterns
  narrative/                            # Story, characters, dialogue
  levels/                               # Level design documents and diagrams
  economy/                              # Economy model and balance documents
  assets/                               # Art bible outputs, per-asset specs (/asset-spec)
  pillars.md                            # Core game design pillars

docs/                                   # Technical documentation and ADRs
  architecture/                         # ADRs + tr-registry.yaml + control-manifest.md
  registry/                             # architecture.yaml — machine-readable architecture index
  engine-reference/
    unity/                              # Version-pinned Unity API reference
      VERSION.md                        # Unity version, packages, budgets, build targets
      current-best-practices.md / deprecated-apis.md / breaking-changes.md
      modules/ plugins/                 # Per-subsystem API notes
  WORKFLOW-GUIDE.md                     # End-to-end studio workflow
  COLLABORATIVE-DESIGN-PRINCIPLE.md     # Full collaboration protocol
  examples/                             # Worked example sessions

tests/                                  # Unity Test Framework tests
  EditMode/                             # Edit Mode tests (pure logic)
  PlayMode/                             # Play Mode tests (MonoBehaviour, physics)

tools/                                  # Build and pipeline tools
prototypes/                             # Throwaway prototypes (isolated from src/)
production/                             # Sprint plans, milestones, release tracking
  sprints/                              # Sprint plan documents (sprint-001.md, etc.)
  milestones/                           # Milestone documents (alpha.md, beta.md, etc.)
  epics/                                # Epic definitions (/create-epics)
  stories/                              # Story files (/create-stories, /dev-story)
  qa/                                   # Test plans, bugs, QA sign-offs
  stage.txt                             # Current development stage
  review-mode.txt                       # Director gate intensity: full | lean | solo
  session-state/                        # Agent session state (auto-generated)
  session-logs/                         # Session audit trail (agent audit, compaction log)
```

> **Unity note**: game code in this repo lives under `Assets/` (Unity layout).
> Path-scoped rules in `.claude/rules/` target both `Assets/**` and the logical
> `src/**` layout for compatibility with the studio pipeline docs.
