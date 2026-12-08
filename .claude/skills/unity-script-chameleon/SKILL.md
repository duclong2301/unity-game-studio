---
name: unity-script-chameleon
description: >
  Full Unity project rename pipeline — renames C# classes, namespaces, methods, fields, params,
  and asset files across an entire Unity project for reskinning purposes. Use this skill whenever
  the user mentions: renaming Unity scripts, reskinning a Unity game, changing class names in Unity,
  refactoring Unity namespaces, auto-generating rename mappings, running phase0/phase1/phase2/phase3
  of a reskin pipeline, or any workflow involving scan_report.json / reskin_config.json /
  class_rename_mapping.md. Also trigger when the user asks about GUID-safe rename, FormerlySerializedAs
  automation, or bulk C# symbol rename in Unity. This skill orchestrates a multi-phase agentic pipeline:
  Phase 0 (deep scan) → Phase 1 (config + AI mapping) → Phase 2 (backup) → Phase 3 (apply rename).
---

# Unity Script Chameleon

Agentic pipeline that renames every C# symbol in a Unity project — namespaces, classes, methods,
fields, params, file names — without breaking GUIDs or serialized data.

---

## Pipeline overview

```
Phase 0: Deep Scan          → scan_report.json
Phase 1a: Claude Interview  → reskin_config.json
Phase 1b: AI Mapping        → class_rename_mapping.md
Phase 2: Backup + Git Tag   → safety checkpoint
Phase 3: Apply Rename       → project renamed
Phase 4+: Sprite / Scene... → (future phases)
```

**Invariants:**
- Phase 0 is read-only — it changes nothing, it only scans.
- GUIDs never change — only file contents + file names change.
- Serialized fields → `[FormerlySerializedAs]` must be added before renaming.
- `phase1_mapper.py` is a generic script — never edit it, only edit `reskin_config.json`.
- The Unity Editor must be closed before Phase 3.

---

## Phase Detection

When the user starts, work out which phase they are in:

| Signal | Phase to run |
|---|---|
| No `scan_report.json` yet | Start Phase 0 |
| Has `scan_report.json`, no `reskin_config.json` | Start Phase 1a |
| Has `reskin_config.json`, no `class_rename_mapping.md` | Phase 1b (run the script) |
| Has the mapping, no backup | Phase 2 |
| Has a backup, not renamed yet | Phase 3 |
| User asks about a specific phase | Jump straight to that phase |

---

## Phase 0 — Deep Scan

📖 **Full details:** `references/phase0_deep_scan.md`

**Summary:**
- Run `phase0_scanner.py` to scan the whole project via Python (file system)
- Run the Unity CLI (`-batchmode -executeMethod`) to verify from the Editor side — see `/unity-cli`
- Output: `scan_report.json` + `scan_human_review.txt`

**Data collected:**
- C# symbols: namespaces, classes, methods, fields, serialized fields, usings
- GUID mapping (from .meta files) — detects duplicates + orphans
- Sprite inventory (dimensions, sprite mode, frames)
- Dependency graph: scene/prefab → script GUID references
- Animation clips (.anim property paths, animator parameters)
- Assembly definitions (.asmdef names, rootNamespace, references)

**Done when:** `scan_report.json` exists, there are no critical warnings, and every GUID is tracked.

---

## Phase 1a — Claude Gen Config

📖 **Full details:** `references/phase1_mapping.md`

Claude asks the user 4 questions in order:

```
1. What is the new game's name?
2. Art style / theme visual?  (e.g., "pixel art, vibrant fantasy")
3. Rename strategy?           (semantic | prefix_swap | obfuscate)
4. Extra SDKs to exclude?     (leave empty if none)
```

Then:
- Read `scan_report.json` → auto-detect SDKs from `using` statements
- Merge the auto-detected SDKs + the SDKs the user entered + the base DLL list
- Gen `reskin_config.json`

**Output:** `reskin_config.json` (project-specific, small, easy to read)

---

## Phase 1b — AI Mapping Script

📖 **Full details:** `references/phase1_mapping.md` (section "Phase 1b")
📜 **Script:** `scripts/phase1_mapper.py`

```bash
python phase1_mapper.py \
  --config reskin_config.json \
  --scan   scan_report.json \
  --output class_rename_mapping.md
```

The script calls the Anthropic API in batches to generate mappings for:
- `namespace_map` — replace in namespace declarations + using statements
- `class_map` — word-boundary replace `\bOldName\b`, rename .cs + .meta when needed
- `method_map` — replace `\bOldMethod\b(?=\s*[\(<])`
- `field_map` — serialized=YES → add FormerlySerializedAs before renaming
- `param_map` — replace params in signatures + call sites

**Output:** `class_rename_mapping.md` + `class_rename_mapping_raw.json`

**Human review required:** the user must approve the mapping before moving on to Phase 2.

---

## Phase 2 — Backup + Git Tag

📖 **Details:** `references/phase2_class_rename.md` *(pending — file not provided yet)*

**Workflow summary:**
```bash
# Git approach (recommended)
git add -A && git commit -m "pre-reskin: backup before Phase 3"
git tag pre-reskin-backup

# Manual approach
cp -r UnityProject UnityProject_backup_$(date +%Y%m%d)
```

**Checklist:**
- [ ] Git tag or folder backup created
- [ ] `scan_report.json` backed up separately (used for verification in Phase 7)
- [ ] Unity Editor is CLOSED
- [ ] Confirmed with the user before running Phase 3

---

## Phase 3 — Apply Rename

📖 **Details:** `references/phase2_class_rename.md` *(pending)*

**Execution order (from `AGENT_EXECUTION_CHECKLIST` in the mapping file):**

```
PRE-CONDITIONS:
  [ ] scan_report.json exists
  [ ] Backup created
  [ ] Unity Editor is CLOSED

EXECUTION ORDER:
  [1] Load EXCLUDED_SYMBOLS → blacklist
  [2] Apply NAMESPACE_MAP   → replace in namespace + using
  [3] Apply CLASS_MAP       → Pass 1: replace in code
                           → Pass 2: rename .cs + .meta
  [4] Apply METHOD_MAP      → \bMethod\b replace
  [5] Apply FIELD_MAP       → serialized=YES: FormerlySerializedAs first
  [6] Apply PARAM_MAP       → replace in signatures + call sites
  [7] Log MANUAL_REVIEW_FLAGS → write to phase3_report.json, do not fix automatically

POST-CONDITIONS:
  [ ] Open the Unity Editor
  [ ] 0 compile errors
  [ ] 0 new missing scripts
  [ ] GUIDs unchanged (compare with scan_report.guid_map)
```

---

## Error Handling

| Problem | Solution |
|---|---|
| GUIDs don't match | Ctrl+R (Reimport) in Unity, then rescan |
| Missing scripts detected | Check the list, see which script was deleted |
| API call fails in Phase 1b | The script falls back to an identity mapping for that batch |
| Compile errors after Phase 3 | Restore from backup, check for mapping collisions |
| `[CRITICAL]` in validation | Fix the collision before running Phase 3 |

---

## Quick Reference

```bash
# Phase 0
python phase0_scanner.py --project-path /path/to/project --output scan_report.json

# Phase 1b  
python phase1_mapper.py  # reads reskin_config.json + scan_report.json automatically

# Verify sau Phase 3
python phase7_verify.py --original scan_report.json --current project/
```

**Files Claude creates:** `reskin_config.json`
**Files the scripts create:** `scan_report.json`, `class_rename_mapping.md`, `class_rename_mapping_raw.json`
**Files the user creates:** backup/git tag
