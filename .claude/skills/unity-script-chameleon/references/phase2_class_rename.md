# Phase 2 — Class Rename

> ⚠️ This file has not been provided yet. `Phase2ClassRename.md` is needed to complete the skill.

## Planned content

Phase 2 covers:
1. **Backup** — git tag or manual folder copy before applying the rename
2. **Apply Rename** — read `class_rename_mapping.md` and follow the exact order in `AGENT_EXECUTION_CHECKLIST`
3. **Verify** — compare GUIDs, check compile errors, detect new missing scripts

## Apply order (from AGENT_EXECUTION_CHECKLIST in the Phase 1 output)

```
[1] Load EXCLUDED_SYMBOLS → blacklist
[2] Apply NAMESPACE_MAP   → replace in namespace + using, all .cs files
[3] Apply CLASS_MAP       → Pass 1: replace in code
                         → Pass 2: rename .cs + .meta (Rename File = YES)
[4] Apply METHOD_MAP      → replace \bMethod\b
[5] Apply FIELD_MAP       → serialized=YES: add FormerlySerializedAs first
                         → then rename the field
[6] Apply PARAM_MAP       → replace params in signatures + call sites
[7] Log MANUAL_REVIEW_FLAGS → write to phase3_report.json, do not fix automatically
```

## TODO

Provide `Phase2ClassRename.md` and run `/skill-creator unity-script-chameleon` again to update the skill.
