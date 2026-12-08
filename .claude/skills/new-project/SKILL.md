---
name: new-project
description: "Creates a new Unity project with GameFoundation framework pre-integrated. Prompts for project name, storage path, and Unity version (detected from local installs), then scaffolds LoadingScene/MainScene/GameplayScene with Ready→Play flow."
argument-hint: "[optional: project name]"
user-invocable: true
allowed-tools: Read, Glob, Grep, Write, Edit, Bash, Task, AskUserQuestion
---

When this skill is invoked, orchestrate the full GameFoundation project bootstrap flow.

## Phase 1 — Detect local Unity installs

Invoke the `unity-local-controller` skill to detect all installed Unity versions:

```bash
/unity-local-controller
```

This presents an interactive menu of detected installations. The skill scans (in order):
1. `E:\unity\<version>\Editor\Unity.exe` (custom location detected on this machine)
2. `C:\Program Files\Unity\Hub\Editor\<version>\Editor\Unity.exe` (Unity Hub default)
3. Any path listed in `%APPDATA%\UnityHub\secondaryInstallPath.json` (secondary installations)

When invoked, the skill displays:
- Unity version (e.g., `2023.2.20f1`)
- Installation path
- Install type (Custom / Hub Default / Secondary)

The detection results are used in Phase 2 to present version options to the user via AskUserQuestion.

## Phase 2 — Collect user input (use AskUserQuestion)

Ask sequentially:
1. **Project name** — PascalCase (e.g. `MyNewGame`). Validate: `^[A-Z][A-Za-z0-9]+$`.
2. **Storage path** — absolute path (e.g. `E:\Projects\MyNewGame`). Verify parent exists, target does not.
3. **Unity version** — present the detected versions from Phase 1 as options.
4. **Render pipeline** — URP (recommended) / HDRP. Passed to `/setup-engine`.

If any answer is invalid, ask again before continuing.

## Phase 3 — Create the Unity project

```bash
"<UnityEditorPath>" -batchmode -quit -createProject "<StoragePath>" -logFile -
```

Wait for exit code 0. Verify `<StoragePath>/ProjectSettings/ProjectVersion.txt` exists. If create fails, stop and surface the log.

## Phase 3.5 — Copy studio configuration into the new project

Copy the studio's `.claude/`, `.github/`, and `docs/` directories from the current working directory (Unity Game Studio AI repo root) into `<StoragePath>/`, at the same level as the `Assets/` folder Unity just created.

```bash
cp -r ".claude"  "<StoragePath>/.claude"
cp -r ".github"  "<StoragePath>/.github"
cp -r "docs"     "<StoragePath>/docs"
# Remove start-packs from the project copy — the new project won't run /new-project itself
rm -rf "<StoragePath>/.claude/skills/new-project/start-packs"
```

Also copy `CLAUDE.md` to the project root:

```bash
cp "CLAUDE.md" "<StoragePath>/CLAUDE.md"
```

> **Why**: Every new product starts with the full set of Claude Code skills, agent definitions, hooks, coding standards, GitHub Copilot instructions, and architecture docs already in place. The team can run `/sprint-plan`, `/code-review`, and all other agent skills from day one without manual setup.

## Phase 4 — Patch `Packages/manifest.json`

Merge these dependencies into `<StoragePath>/Packages/manifest.json` (use `Read` + `Edit`).
Use the version table below — do **not** use `"latest"` (UPM does not support it).

| Package | Unity 2022.x LTS | Unity 6 (6000.x) |
|---|---|---|
| `com.unity.render-pipelines.universal` | `14.0.11` | `17.0.3` |
| `com.unity.render-pipelines.high-definition` | `14.0.11` | `17.0.3` |
| `com.unity.inputsystem` | `1.7.0` | `1.9.0` |
| `com.unity.addressables` | `1.21.21` | `2.3.1` |
| `com.unity.textmeshpro` | `3.0.9` | `3.0.9` |
| `com.unity.cinemachine` | `2.9.7` | `3.1.1` |
| `com.unity.test-framework` | `1.1.33` | `1.4.6` |

Add only URP **or** HDRP (based on Phase 2 selection).

> **Why Test Framework**: Phase 9 validates the scaffold headlessly with
> `Unity.exe -runTests`. Without `com.unity.test-framework` in the manifest
> that CLI validation step has nothing to run.

## Phase 4.5 — Copy start-packs to ImportQueue

Copy every `.unitypackage` file from `.claude/skills/new-project/start-packs/` into `<StoragePath>/Assets/ImportQueue/` (create the folder if needed). Use `cp` with quoted paths to handle filenames with spaces.

```bash
mkdir -p "<StoragePath>/Assets/ImportQueue"
shopt -s nullglob
packages=(".claude/skills/new-project/start-packs/"*.unitypackage)
if [ ${#packages[@]} -gt 0 ]; then
  cp "${packages[@]}" "<StoragePath>/Assets/ImportQueue/"
  echo "Copied ${#packages[@]} start-pack(s) to ImportQueue"
else
  echo "No start-packs found — ImportQueue will be empty"
fi
```

These packages are auto-imported by `ProjectScaffolder` on the domain reload triggered by Phase 5 file copy (see Phase 7). Currently bundled:
- **DOTween Pro** — tweening library

> **Why here**: start-packs must exist in `Assets/ImportQueue/` **before** `ProjectScaffolder.cs` is compiled so they are available when it runs.

## Phase 4.6 — Launch Unity Editor + wait for package import

Use the `/unity-local-controller` skill to automatically open the newly created project in Unity Editor:

```bash
/unity-local-controller launch <StoragePath>
```

This command:
- Detects the Unity version specified in `<StoragePath>/ProjectSettings/ProjectVersion.txt`
- Finds the matching Unity Editor executable from the local installations
- Launches Unity Editor with the project path
- Unity resolves and imports all packages listed in `manifest.json` (URP/HDRP, InputSystem, Addressables, TextMeshPro, Cinemachine, Test Framework)

The skill returns immediately after launching Unity — the import process runs in the background.

Inform the user:
> "Unity Editor is launching with your new project at `<StoragePath>`. Initial import includes all manifest packages (URP, TMP, Addressables…). This takes 5–15 minutes. **Please wait until Unity shows 'Compilation finished' in the Console before continuing.**"

Wait for user confirmation that Unity has finished importing before proceeding to Phase 5.

> **Why here**: by opening Unity before copying GameFoundation templates, all package dependencies (TMP, DOTween, etc.) are fully installed before Unity tries to compile the game code. This prevents compile errors on first open.

## Phase 5 — Copy GameFoundation code templates

Copy every file under `.claude/skills/new-project/templates/Assets/` into `<StoragePath>/Assets/`, preserving directory structure. Replace the token `{{PROJECT_NAMESPACE}}` inside every `.cs` and `.asmdef` file with the project name from Phase 2 using:

```bash
find "<StoragePath>/Assets" \( -name "*.cs" -o -name "*.asmdef" \) | while read f; do
  sed -i "s/\[{{PROJECT_NAMESPACE}}\]/<ProjectName>/g;
          s/{{PROJECT_NAMESPACE}}/<ProjectName>/g" "$f"
done
```

Both patterns must be replaced: `[{{PROJECT_NAMESPACE}}]` (used in namespaces, menu paths, MarkerKey) and `{{PROJECT_NAMESPACE}}` (used in string literals and log messages).

Files produced under `Assets/Scripts/Core/GameFoundation/`:
- `DataManager/` — `SaveData.cs`, `ISavableCollection.cs`, `CollectionDataSave.cs`, `GameData.cs`, `GameConfig.cs`, `UserData.cs`, `DataManager.cs`
- `GameState/` — `GameState.cs`, `GameStateManager.cs`
- `UI/` — `UILayer.cs`, `IUIAnim.cs`, `UIBase.cs`, `UISceneBase.cs`, `UIPopupBase.cs`, `UILoadingBase.cs`, `UIManager.cs`
- `Bootstrap/` — `Bootstrap.cs`, `BootstrapConfig.cs`, `BootstrapContext.cs`, `BootstrapPipeline.cs`, `IBootstrapModule.cs`
- `MusicManager/` — `MusicManager.cs` (DOTween fade, DontDestroyOnLoad singleton, PlayerPrefs volume)
- `SoundManager/` — `SoundManager.cs`, `SoundFX.cs` (pooled one-shot SFX, AudioMixerGroup support)
- `Vibration/` — `HapticFeedback.cs`, `AndroidHapticController.cs`, `iOSHapticController.cs` (cross-platform haptics)
- Each folder gets its own `.asmdef`.

Files produced under `Assets/Editor/`:
- `ProjectScaffolder.cs` — first-run scaffolder; uses `[InitializeOnLoad]` + `EditorApplication.delayCall` to create the three starter scenes, register them in Build Settings, import TMP Essential Resources, and import start-packs from `Assets/ImportQueue/`. Runs once on the domain reload triggered by this file copy; re-runnable via **`<ProjectName>/Rebuild Starter Scenes`** menu.

> The `Bootstrap` system is module-driven: `BootstrapConfig` is a serialized
> list of `ModuleProvider` entries (prefab or ScriptableObject modules) plus
> `firstSceneName`, `minLoadingTime`, and retry options. `BootstrapPipeline`
> runs `IBootstrapModule.InitializeAsync` in priority order; each module
> first calls `FindObjectOfType<T>()` and falls back to instantiating from a
> prefab field if not found (singleton-safe). See
> `Assets/GameFoundation/Bootstrap/SINGLETON_MANAGERS.md` for the pattern.

## Phase 6 — Copy scene-specific UI scripts

Copy `templates/Assets/Scripts/UI/` containing:
- `Scenes/UILoadingScene.cs`, `UIMainScene.cs`, `UIGameplayScene.cs`
- `Popups/PopupSettings.cs`
- `Gameplay/GameplayController.cs`

## Phase 7 — Scene scaffolding (runs on domain reload after Phase 5 compile)

Scenes are NOT authored as raw `.unity` YAML by the skill — shipping YAML with correct MonoScript GUIDs is fragile. Instead, `Assets/Editor/ProjectScaffolder.cs` (copied in Phase 5) uses `[InitializeOnLoad]` + `EditorPrefs` marker to run once on the domain reload triggered by Unity compiling the Phase 5 templates. It programmatically:

**Scene creation** (hierarchies verified against the live project):

`Assets/Scenes/LoadingScene.unity`
```
EventSystem                           (EventSystem + StandaloneInputModule)
LoadingCanvas                         (Canvas ScreenSpaceOverlay, 1920×1080, match 0.5)
└── UILoadingScene                    (RectTransform + UILoadingScene)
    ├── Background                    (Image, color ≈ 0.05,0.05,0.1)
    └── LoadingLabel                  (TextMeshProUGUI "Loading...", size 48)
[SystemBootstrap]                     (Bootstrap — drives BootstrapPipeline)
MusicManager                          (MusicManager + AudioSource, DontDestroyOnLoad)
SoundManager                          (SoundManager + AudioSource)
HapticFeedback                        (HapticFeedback — cross-platform vibration)
```
> `[UIManager]` and `DataManager` are **not** authored into the scene by
> the scaffolder — they are registered as modules in `BootstrapConfig`
> (`[UIManager]` from `Assets/GameFoundation/UI/[UIManager].prefab`,
> `DataManager` from a scene instance or prefab). The user can still add
> `DataManager` to LoadingScene manually and Bootstrap will reuse it
> (`FindObjectOfType` → `useExistingInstance = true`).

`Assets/Scenes/MainScene.unity`
```
EventSystem
MainCanvas
└── UIMainScene                       (RectTransform + UIMainScene)
    ├── Background                    (Image, color ≈ 0.15,0.15,0.2)
    ├── Title                         (TMP "MAIN MENU", size 72)
    ├── PlayButton                    (Image+Button, wired via reflection)
    └── SettingsButton                (Image+Button, wired via reflection)
```

`Assets/Scenes/GameplayScene.unity`
```
EventSystem
GameplayCanvas
└── UIGameplayScene                   (RectTransform + UIGameplayScene)
    ├── Background                    (Image, color ≈ 0.1,0.2,0.1)
    └── StateLabel                    (TMP "READY", size 120, wired via reflection)
[GameplayController]                  (GameplayController)
```

Then registers all three in `EditorBuildSettings.scenes` in the correct order
(Loading → Main → Gameplay).

**TextMeshPro Essential Resources import:**
After scene creation, imports TMP Essential Resources (fonts, shaders, atlases) via:
```csharp
EditorApplication.ExecuteMenuItem("Window/TextMeshPro/Import TMP Essential Resources");
```
This ensures TMP components work correctly without manual import.

**Start-pack import:**
After TMP import, scans `Assets/ImportQueue/` for `.unitypackage` files and calls:
```csharp
AssetDatabase.ImportPackage(pkgPath, false);  // false = non-interactive
```
for each package found. This auto-imports DOTween Pro (and any future start-packs) silently.

A menu `{{PROJECT_NAMESPACE}}/Rebuild Starter Scenes` lets the user re-run scene scaffolding if needed.

## Phase 8 — Run `/setup-engine`

Change to the new project directory before invoking:

```bash
cd "<StoragePath>"
/setup-engine unity <version>
```

This produces `docs/engine-reference/unity/VERSION.md`, the Unity `.gitignore`, and the standard folder structure (`src/`, `design/`, `tests/`, `production/`) inside `<StoragePath>`.

After setup-engine completes, return to the studio root:

```bash
cd "<StudioRoot>"
```

## Phase 9 — CLI Validation

After Unity finishes compiling the GameFoundation templates (second compilation),
validate the scaffold headlessly with the Unity CLI. Full argument reference:
`/unity-cli`.

**Step 1 — Close the Editor**

Batchmode cannot open a project another Editor instance holds a lock on. Prompt:

> "Please close the Unity Editor — validation runs headless via the CLI.
> Tell me when it is closed."

Resolve the Editor binary once and reuse it:

```bash
UNITY=$(/unity-local-controller path <version>)   # returns the Unity.exe path
PROJ="<StoragePath>"
```

**Step 2 — Compile check**

A no-op batchmode open compiles every assembly. Exit code 0 means the scaffold builds.

```bash
"$UNITY" -batchmode -quit -nographics \
  -projectPath "$PROJ" \
  -accept-apiupdate \
  -logFile - | tee compile.log
echo "exit=${PIPESTATUS[0]}"
```

If the exit code is non-zero, extract the failures:

```bash
grep -E "error CS[0-9]+|Compilation failed" compile.log
```

For each `error CS` line, apply the **auto-fix protocol** below and re-run Step 2.
Repeat until the exit code is 0. Log each fix: "Fixed `<file>`: `<description>`".

**Step 3 — EditMode tests**

```bash
"$UNITY" -runTests -batchmode -nographics \
  -projectPath "$PROJ" \
  -testPlatform EditMode \
  -testResults "$PROJ/editmode-results.xml" \
  -logFile - | tee test.log
echo "exit=${PIPESTATUS[0]}"
```

Parse the NUnit XML for the run summary:

```bash
grep -o 'total="[0-9]*"\|passed="[0-9]*"\|failed="[0-9]*"' "$PROJ/editmode-results.xml" | head -3
```

A freshly scaffolded project has no tests yet — an empty run that exits 0 still
proves the Test Framework is wired up. Report the counts either way.

> **Do not pass `-quit` with `-runTests`.** The test runner exits on its own;
> `-quit` races it and can truncate the results file.

**Step 4 — Ready→Play flow (manual)**

The `READY → 1s → PLAY` transition needs a running player, so it stays a manual
check unless the project ships a PlayMode smoke test. Ask the user to:

1. Open `Assets/Scenes/GameplayScene.unity`
2. Press Play
3. Confirm `StateLabel` reads `READY`, then flips to `PLAY` after ~1 second

If it fails, ask for the Console output and fix `GameplayController.cs` or
`UIGameplayScene.cs` via the auto-fix protocol.

**Auto-fix protocol:**
When fixing a file:
1. Fix `<StoragePath>/Assets/<path>` first (project file)
2. Fix `.claude/skills/new-project/templates/Assets/<path>` (template — prevents same bug in future runs)
3. Log the fix to the summary report

## Phase 10 — Report

Print a summary:
```
✅ Project "{Name}" created at {path}
   Unity: {version}
   Pipeline: {URP|HDRP}
   Packages: URP/HDRP + InputSystem + Addressables + TextMeshPro + Cinemachine + Test Framework
   Start-packs imported: DOTween Pro
   Unity Editor: Launched automatically
   Validation: ✅ compile clean (exit 0) + EditMode test run OK

Next steps:
  1. Open Assets/Scenes/LoadingScene.unity in Unity
  2. Press Play — watch: Loading → Main → (click Play) → Gameplay (READY → 1s → PLAY)
  3. Wire up Canvas/Button/Text references in the Inspector if any are missing
```

Remind the user:
- Git is NOT initialized automatically. Run `git init` when ready.
- Settings popup is a placeholder (shows/hides only).
- GameFoundation templates are minimal; extend by adding `ISavableCollection` implementations for your data.
- Headless builds and test runs go through `/unity-cli`; the Editor must be closed first (batchmode cannot take a locked project).

## Collaboration protocol

- Before any Write/Edit call, ask the user "May I write/patch {file}?" per project collaboration rules.
- If any phase fails, stop and surface the error. Do not proceed with partial scaffold.
- For Phase 5/6 bulk copy, show a single summary ("I will copy 18 files under Assets/…, proceed?") rather than per-file prompts.

## Delegation

- `engine-programmer` — validate GameFoundation code templates match the architecture docs before copying.
- `unity-specialist` — validate `manifest.json` patch and package versions against the selected Unity version.
- `ui-programmer` — validate scene scripts + scene wiring.
- `producer` — coordinate the flow if anything is blocked.
