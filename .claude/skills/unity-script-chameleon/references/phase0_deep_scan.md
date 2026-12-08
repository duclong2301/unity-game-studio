# Phase 0: Deep Scan (qua Unity CLI + Python)

## Overview

Deep-scan and analyze the whole project to build a detailed map before touching anything. The output is a single JSON report holding everything the later phases need.

**Risk:** None — it only reads files and changes nothing.
**Time:** 2-5 minutes depending on project size.
**Does Unity need to be open?** No — the second scan branch runs headless through the Unity CLI, and the Editor must be closed.

---

## Why two scan sources?

### 1. Python scan (file system)
- **Speed:** fast, scans files directly
- **Completeness:** gets every .cs file's content, .meta GUIDs, image dimensions
- **Used for:** analyzing code patterns, finding substrings that need regex replacement

### 2. Unity CLI scan (batchmode, through the Editor API)
- **Accurate:** Unity has finished compiling and knows each symbol's real type
- **Runtime info:** knows which script is attached to which GameObject and which sprites are in use
- **Used for:** verifying compile errors, detecting missing scripts, type checking

---

## Data to collect

### A. C# Symbols
```json
{
  "scripts": [
    {
      "filepath": "Assets/Scripts/Player/PlayerController.cs",
      "filename": "PlayerController.cs",
      "guid": "a1b2c3d4e5f6...",
      "namespaces": ["OldGame.Gameplay"],
      "classes": ["PlayerController", "PlayerState"],
      "methods": ["Awake", "Start", "Update", "Move", "Jump"],
      "fields": ["moveSpeed", "jumpForce", "isGrounded"],
      "serialized_fields": ["moveSpeed", "jumpForce"],
      "usings": ["UnityEngine", "OldGame.Core"]
    }
  ]
}
```

**Collect:**
- ✅ File name, path, GUID
- ✅ Namespace declarations
- ✅ Class/struct/enum names
- ✅ Method names (including Unity lifecycle methods)
- ✅ Field names, property names
- ✅ Serialized fields (distinguish public vs [SerializeField])
- ✅ Using statements
- ✅ Partial classes (every part)

---

### B. GUID Mapping
```json
{
  "guid_map": {
    "a1b2c3d4e5f6...": "Assets/Scripts/Player/PlayerController.cs",
    "b2c3d4e5f6a1...": "Assets/Sprites/hero_idle.png",
    "c3d4e5f6a1b2...": "Assets/Prefabs/enemy.prefab"
  },
  "duplicate_guids": []
}
```

**Collect:**
- ✅ The GUID from each .meta file
- ✅ GUID ↔ file path mapping
- ✅ Warnings for duplicate GUIDs (if any)
- ✅ Orphan .meta files (.meta files with no matching asset)

---

### C. Sprite Inventory
```json
{
  "sprites": [
    {
      "filepath": "Assets/Sprites/hero_idle.png",
      "filename": "hero_idle.png",
      "guid": "b2c3d4e5f6a1...",
      "width": 256,
      "height": 256,
      "format": "png",
      "sprite_mode": 1,
      "color_mode": "RGBA",
      "frames": null
    },
    {
      "filepath": "Assets/Sprites/character_sheet.png",
      "filename": "character_sheet.png",
      "guid": "c3d4e5f6a1b2...",
      "width": 512,
      "height": 512,
      "format": "png",
      "sprite_mode": 2,
      "color_mode": "RGBA",
      "frames": [
        {"name": "idle_0", "rect": [0, 0, 64, 64]},
        {"name": "idle_1", "rect": [64, 0, 64, 64]},
        {"name": "walk_0", "rect": [128, 0, 64, 64]}
      ]
    }
  ]
}
```

**Collect:**
- ✅ Path, file name, GUID, dimensions
- ✅ Format (PNG, JPG, TGA, etc.)
- ✅ Sprite mode (1=Single, 2=Multiple/sheet, 3=Polygon)
- ✅ Color mode (RGBA, RGB, etc.)
- ✅ For sprite sheets: each frame's rect and name
- ✅ Warnings: sprites using NineSlice, sprite atlas references

---

### D. Dependency Graph
```json
{
  "scene_references": {
    "Assets/Scenes/MainMenu.unity": [
      {
        "gameobject": "Canvas",
        "script_guid": "a1b2c3d4e5f6...",
        "script_name": "PlayerController",
        "serialized_values": {
          "moveSpeed": 5.5,
          "jumpForce": 10.0
        }
      }
    ]
  },
  "prefab_references": {
    "Assets/Prefabs/enemy.prefab": [
      {
        "script_guid": "d4e5f6a1b2c3...",
        "script_name": "EnemyAI"
      }
    ]
  },
  "sprite_usage": {
    "b2c3d4e5f6a1...": [
      {"file": "Assets/Scenes/MainMenu.unity", "component": "SpriteRenderer", "gameobject": "PlayerSprite"}
    ]
  }
}
```

**Collect:**
- ✅ Which scripts each scene/prefab uses (via GUID)
- ✅ Serialized field values in scenes/prefabs
- ✅ Where each sprite is used

---

### E. Animation & Animator Clips
```json
{
  "animation_clips": [
    {
      "filepath": "Assets/Animations/player_idle.anim",
      "properties": ["transform.position.x", "playerSpeed", "isJumping"]
    }
  ],
  "animators": [
    {
      "filepath": "Assets/Animations/player.controller",
      "states": ["Idle", "Walk", "Jump"],
      "parameters": ["speed", "isGrounded"]
    }
  ]
}
```

**Collect:**
- ✅ Which property paths .anim files reference (important for field renames)
- ✅ Animator parameters (parameter names)
- ✅ Animation states (may reference script field names)

---

### F. Assembly Definitions
```json
{
  "asmdef_files": [
    {
      "filepath": "Assets/Scripts/Runtime.asmdef",
      "name": "OldGame.Runtime",
      "rootNamespace": "OldGame.Core",
      "references": ["OldGame.Data"],
      "guid": "e5f6a1b2c3d4..."
    }
  ]
}
```

**Collect:**
- ✅ .asmdef file names, paths, GUIDs
- ✅ name field (needs renaming)
- ✅ rootNamespace (needs updating)
- ✅ references between asmdefs

---

## Running the scan

### Step 1: Run the Python scanner
```bash
python3 phase0_scanner.py \
  --project-path /path/to/UnityProject \
  --output scan_report.json \
  --verbose
```

**Output:** `scan_report.json` (500KB - 10MB depending on the project)

### Step 2: Run the Unity CLI scan
In the Editor project, create the following script under `Assets/Editor/`:

```csharp
using System.Collections.Generic;
using System.IO;
using UnityEditor;
using UnityEngine;

public static class ReskinCliScanner
{
    // Run through the CLI:
    //   Unity.exe -batchmode -quit -nographics -projectPath <proj> \
    //     -executeMethod ReskinCliScanner.Scan -logFile -
    public static void Scan()
    {
        var report = new Dictionary<string, object>();

        // Symbols: TypeCache sees the real types once Unity has finished compiling
        var monos = new List<string>();
        foreach (var t in TypeCache.GetTypesDerivedFrom<MonoBehaviour>())
            monos.Add(t.FullName);
        report["monobehaviours"] = monos;

        // Missing scripts in every loaded scene/prefab
        var missing = new List<string>();
        foreach (var go in Resources.FindObjectsOfTypeAll<GameObject>())
            foreach (var c in go.GetComponents<Component>())
                if (c == null) missing.Add(go.name);
        report["missing_scripts"] = missing;

        File.WriteAllText("cli_scan_report.json", JsonUtility.ToJson(new Wrapper
        {
            monobehaviours = monos.ToArray(),
            missing_scripts = missing.ToArray()
        }, true));

        // Non-zero exit code so CI catches the failure
        EditorApplication.Exit(missing.Count > 0 ? 1 : 0);
    }

    [System.Serializable]
    private class Wrapper
    {
        public string[] monobehaviours;
        public string[] missing_scripts;
    }
}
```

Run it (the Editor must be closed — batchmode cannot open a project that is locked):

```bash
"$UNITY" -batchmode -quit -nographics \
  -projectPath "$PROJ" \
  -executeMethod ReskinCliScanner.Scan \
  -logFile - | tee cli_scan.log
echo "exit=${PIPESTATUS[0]}"
```

Argument details: see the `/unity-cli` skill.

### Step 3: Review the scan report

Open `scan_report.json` and check:

- [ ] Every .cs file was detected
- [ ] No namespace, class or method was missed
- [ ] GUID mapping is complete (no duplicate GUIDs)
- [ ] Sprite inventory is accurate (correct dimensions)
- [ ] Dependency graph is valid (no broken references)

---

## Phase 0 output

### File: `scan_report.json`
```json
{
  "scan_timestamp": "2025-04-20T10:30:00Z",
  "project_path": "/path/to/UnityProject",
  "summary": {
    "total_scripts": 45,
    "total_sprites": 87,
    "total_scenes": 5,
    "total_prefabs": 23,
    "total_guids_tracked": 180,
    "duplicate_guids": 0,
    "orphan_meta_files": 0
  },
  "scripts": [...],
  "sprites": [...],
  "guid_map": {...},
  "scene_references": {...},
  "animation_clips": [...],
  "asmdef_files": [...],
  "warnings": [
    "SpriteRenderer in Assets/Prefabs/player.prefab references deleted sprite",
    "PlayerController.cs has 1247 lines (recommend split into multiple files)"
  ]
}
```

### File: `scan_human_review.txt`
A human-readable text report for review:

```
===== RESKIN SCAN REPORT =====

Project: MyUnityGame
Scanned: 2025-04-20 10:30:00

[SUMMARY]
Scripts: 45
Sprites: 87
Scenes: 5
Prefabs: 23
Total GUIDs: 180

[CRITICAL WARNINGS]
- None

[WARNINGS]
- Orphan .meta: 0
- Duplicate GUIDs: 0
- Missing sprites: 0

[TOP 10 LARGEST SCRIPTS]
1. GameManager.cs (1247 lines) ← Consider split
2. PlayerController.cs (945 lines)
3. EnemyAI.cs (823 lines)
...

[NAMESPACES FOUND]
- OldGame
- OldGame.Core
- OldGame.UI
- OldGame.Gameplay

[CLASSES TO RENAME] (45 total)
PlayerController → HeroController
GameManager → GameController
EnemyAI → HostileNPC
...

[SERIALIZED FIELDS TO PROTECT]
Must add FormerlySerializedAs for:
- moveSpeed (in PlayerController)
- jumpForce (in PlayerController)
- enemyDamage (in EnemyAI)
...

[SPRITE SHEETS DETECTED]
- character_sheet.png (4 frames: idle_0, idle_1, walk_0, walk_1)
- ui_icons.png (16 frames)
→ These require special handling in Phase 6
```

---

## Phase 0 completion check

- [ ] `scan_report.json` created successfully
- [ ] No parse errors
- [ ] Every GUID is tracked
- [ ] Verify: `len(guid_map) == total_guids_tracked`
- [ ] Warnings reviewed, no critical issues
- [ ] `scan_report.json` backed up (used for verification in Phase 7)

---

## Troubleshooting

### Problem: GUIDs don't match
**Solution:** Run `Ctrl+R` (Reimport) in Unity, then scan again

### Problem: Missing scripts detected
**Solution:** Look at the list and check whether any script was deleted

### Problem: Sprite dimensions can't be read
**Solution:** Check the image file, it may be corrupt. Restore from backup or re-export

---

## Next Step
Once Phase 0 is complete ✅, move on to **Phase 1: Auto-generate mapping**