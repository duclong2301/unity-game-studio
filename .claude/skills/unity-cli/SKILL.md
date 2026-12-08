---
name: unity-cli
description: 'Drives the Unity Editor headlessly from the command line: batchmode builds, EditMode/PlayMode test runs, compile checks, package export/import, license activation, and Editor log parsing. Use for CI, automated builds, headless validation, or any Unity task that must run without a human in the Editor GUI.'
argument-hint: '[compile-check | test <EditMode|PlayMode> | build <target> | run <Class.Method> | export <path> | license <activate|return> | args <flag>]'
user-invocable: true
allowed-tools: Read, Glob, Grep, Write, Edit, Bash, AskUserQuestion
---

# Unity CLI

Runs Unity headlessly. Every operation is the same shape: resolve the Editor
binary, invoke it with `-batchmode`, stream the log to stdout, read the exit code.

Pinned against **Unity 6000.4.9f1 (Unity 6.4)** — see
[docs/engine-reference/unity/VERSION.md](../../../docs/engine-reference/unity/VERSION.md).

## Hard rules

1. **Close the Editor first.** Unity holds an exclusive lock on `Library/`. A
   batchmode run against an open project fails or silently blocks. Ask the user
   to close it; never kill the process yourself.
2. **Never resolve `Unity.exe` by hand.** Read the version from
   `ProjectSettings/ProjectVersion.txt`, then get the path from
   `/unity-local-controller path <version>`. Hardcoded Hub paths break on this
   machine (custom installs live under `E:\unity\`).
3. **Never pass `-quit` together with `-runTests`.** The test runner quits on its
   own; `-quit` races it and truncates the results XML.
4. **Always `-logFile -`.** Streams the Editor log to stdout so you can read it.
   Without it Unity writes to a per-user log file you then have to hunt for, and
   `-nographics` suppresses log output entirely.
5. **Always add `-accept-apiupdate`** in batchmode. Omitting it makes the API
   Updater refuse to run and the build fails with compiler errors instead.
6. **Read the exit code, not the log.** When piping to `tee`, the pipeline's code
   is `tee`'s — use `${PIPESTATUS[0]}` in bash, `$LASTEXITCODE` in PowerShell.
7. **One build target per invocation.** Unity cannot build several targets in a
   single batchmode run. Loop the command instead.

## Preamble — every operation starts here

```bash
PROJ="G:/Projects/UnityGameStudio/VehicleRecycle"      # or the target project
VER=$(sed -n 's/^m_EditorVersion: //p' "$PROJ/ProjectSettings/ProjectVersion.txt" | tr -d '\r')
UNITY=$(/unity-local-controller path "$VER")           # -> ...\Editor\Unity.exe
echo "Unity $VER -> $UNITY"
```

If `/unity-local-controller` reports the version is not installed, stop and
surface that — do not silently fall back to a different Editor version.

## Operations

| Argument | What it does |
|---|---|
| `compile-check` | Opens the project headlessly; exit 0 means every assembly compiled |
| `test EditMode` / `test PlayMode` | Runs the Test Framework, writes NUnit XML, reports counts |
| `build <target>` | Batchmode player build via `-executeMethod` + a build script |
| `run <Class.Method>` | Executes an arbitrary static Editor method |
| `export <path>` | Exports a `.unitypackage` |
| `license activate` / `license return` | Serial / named-user license management |
| `args <flag>` | Looks up a CLI flag in `references/arguments.md` |

Full command lines for each: **[references/recipes.md](references/recipes.md)**.
Complete flag reference: **[references/arguments.md](references/arguments.md)**.
Build script starting point: **[templates/CliBuild.cs](templates/CliBuild.cs)**.

### compile-check (the default sanity gate)

```bash
"$UNITY" -batchmode -quit -nographics \
  -projectPath "$PROJ" \
  -accept-apiupdate \
  -logFile - | tee "$PROJ/Logs/compile.log"
CODE=${PIPESTATUS[0]}; echo "exit=$CODE"
```

On non-zero, pull the actual failures out of the log — do not paste the whole
log back to the user:

```bash
grep -E "error CS[0-9]+|Compilation failed|Assembly.*failed" "$PROJ/Logs/compile.log"
```

### test

```bash
"$UNITY" -runTests -batchmode -nographics \
  -projectPath "$PROJ" \
  -testPlatform EditMode \
  -testResults "$PROJ/Logs/editmode-results.xml" \
  -logFile - | tee "$PROJ/Logs/test.log"
CODE=${PIPESTATUS[0]}; echo "exit=$CODE"
```

The Test Framework docs state there is **no common definition for exit codes**
across Unity components, so treat the exit code as a hint and the XML as truth:

```bash
grep -o 'total="[0-9]*"\|passed="[0-9]*"\|failed="[0-9]*"\|inconclusive="[0-9]*"' \
  "$PROJ/Logs/editmode-results.xml" | head -4
```

Report `passed/total` plus the name of every failed test case. `PlayMode` needs a
graphics device on some platforms — drop `-nographics` if PlayMode tests hang.

### build

Builds need a static Editor method; there is no flag that builds a player with
your scene list. Copy `templates/CliBuild.cs` into `Assets/Editor/`, then:

```bash
"$UNITY" -batchmode -quit -nographics \
  -projectPath "$PROJ" \
  -buildTarget Android \
  -executeMethod CliBuild.Android \
  -accept-apiupdate -silent-crashes \
  -logFile - | tee "$PROJ/Logs/build.log"
CODE=${PIPESTATUS[0]}; echo "exit=$CODE"
```

`-executeMethod` returns exit code 1 if the method throws, or whatever value the
method passes to `EditorApplication.Exit`. The template already maps
`BuildResult` onto the exit code, so a failed build is a non-zero run.

Prefer `-activeBuildProfile <path-to-.asset>` over `-buildTarget` when the
project has Build Profiles — the profile carries the scripting defines too.

## Interpreting a batchmode run

| Symptom | Cause |
|---|---|
| Hangs forever, no log output | Editor still open (lock), or a modal dialog in batchmode |
| `Multiple Unity instances cannot open the same project` | Rule 1 |
| Exit 0 but no player produced | Build script never called `BuildPipeline.BuildPlayer` |
| `error CS` after a version bump | Missing `-accept-apiupdate` |
| Test XML empty / truncated | `-quit` was passed alongside `-runTests` |
| `Failed to initialize graphics` on CI | Add `-nographics` |
| Licence errors on a fresh machine | Run `license activate` first (see recipes) |

## Project constraints that apply to generated Editor code

Build/scan scripts you write into `Assets/Editor/` are project code and follow
[CLAUDE.md](../../../CLAUDE.md):

- Runtime logging uses `GFLog`, not `Debug.Log`. Editor-only CLI scripts may use
  `Debug.Log` since they never ship in a player build — say so in a comment.
- Assembly dependencies only point downward; a CLI script in `Assets/Editor/`
  must not drag a Core assembly up to reference a module.
- No reflection on the EventSystem dispatch path (IL2CPP/AOT).

## Collaboration protocol

- Ask before writing any Editor script into the project ("May I write
  `Assets/Editor/CliBuild.cs`?").
- Ask before the first long batchmode run — a full build can take 10+ minutes and
  will fail outright if the Editor is open.
- Never run `license activate` without the user handing you the serial; never
  echo a serial or password back into the transcript or a log file.

## Delegation

- `devops-engineer` — CI wiring, pipeline scripting, cache server setup.
- `unity-specialist` — verify flags and Editor APIs against the pinned version.
- `release-manager` — build profiles, versioning, store submission builds.
