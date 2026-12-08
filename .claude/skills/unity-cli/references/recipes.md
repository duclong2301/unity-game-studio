# Unity CLI — Recipes

Every recipe assumes the preamble from [SKILL.md](../SKILL.md) has run and
`$UNITY` / `$PROJ` are set, and that **the Unity Editor is closed**.

On Windows the Bash tool is Git Bash, so `${PIPESTATUS[0]}` works. In PowerShell
use `$LASTEXITCODE` and drop the `tee` pipe (`-logFile` already writes a file if
you give it a path instead of `-`).

---

## 1. Compile check

The cheapest gate: open and close the project. If any assembly fails to compile,
the exit code is non-zero.

```bash
mkdir -p "$PROJ/Logs"
"$UNITY" -batchmode -quit -nographics \
  -projectPath "$PROJ" \
  -accept-apiupdate \
  -silent-crashes \
  -logFile - | tee "$PROJ/Logs/compile.log"
CODE=${PIPESTATUS[0]}; echo "exit=$CODE"

grep -E "error CS[0-9]+|Compilation failed" "$PROJ/Logs/compile.log" | sort -u
```

---

## 2. EditMode tests

```bash
"$UNITY" -runTests -batchmode -nographics \
  -projectPath "$PROJ" \
  -testPlatform EditMode \
  -testResults "$PROJ/Logs/editmode-results.xml" \
  -logFile - | tee "$PROJ/Logs/test-editmode.log"
CODE=${PIPESTATUS[0]}; echo "exit=$CODE"
```

Summary + failures:

```bash
grep -o 'total="[0-9]*"\|passed="[0-9]*"\|failed="[0-9]*"' "$PROJ/Logs/editmode-results.xml" | head -3
grep -o 'name="[^"]*" *fullname="[^"]*" *[^>]*result="Failed"' "$PROJ/Logs/editmode-results.xml"
```

### Scoping the run

```bash
# One assembly
  -assemblyNames GameFoundation.DataSystem.Tests
# One test / regex
  -testFilter "GameFoundation.Inventory.*"
# Exclude a category
  -testCategory "!Slow"
```

### This repo (GameFoundation framework)

The framework's EditMode assemblies are the `*.Tests` csproj files at the repo
root — `GameFoundation.DataSystem.Tests`, `GameFoundation.Inventory.Editor.Tests`,
`GameFoundation.Localization.EditMode.Tests`, `GameFoundation.HapticManagement.EditMode.Tests`,
`GameFoundation.EquipmentSystem.Editor.Tests`, `GameFoundation.StoreScreenshotTools.EditorTests`.
Run one of them alone with `-assemblyNames` when iterating on a single system;
run the whole EditMode platform before a commit that crosses assemblies.

---

## 3. PlayMode tests

```bash
"$UNITY" -runTests -batchmode \
  -projectPath "$PROJ" \
  -testPlatform PlayMode \
  -testResults "$PROJ/Logs/playmode-results.xml" \
  -logFile - | tee "$PROJ/Logs/test-playmode.log"
CODE=${PIPESTATUS[0]}; echo "exit=$CODE"
```

`-nographics` is deliberately absent: PlayMode tests that touch rendering,
Canvas layout, or screen capture hang or fail without a graphics device. Add it
back only if the suite is pure logic and the runner has no GPU.

Raise `-playerHeartbeatTimeout` past the default 600s for long suites.

---

## 4. Player build

Requires an Editor build script — see [../templates/CliBuild.cs](../templates/CliBuild.cs).

```bash
"$UNITY" -batchmode -quit -nographics \
  -projectPath "$PROJ" \
  -buildTarget Android \
  -executeMethod CliBuild.Android \
  -accept-apiupdate -silent-crashes \
  -logFile - | tee "$PROJ/Logs/build-android.log"
CODE=${PIPESTATUS[0]}; echo "exit=$CODE"
```

With a Build Profile (carries scripting defines, preferred once profiles exist):

```bash
"$UNITY" -batchmode -quit -nographics \
  -projectPath "$PROJ" \
  -activeBuildProfile "Assets/Settings/Build Profiles/Release-Android.asset" \
  -executeMethod CliBuild.FromActiveProfile \
  -logFile - | tee "$PROJ/Logs/build-android.log"
```

Multiple platforms = multiple invocations:

```bash
for t in Android StandaloneWindows64; do
  "$UNITY" -batchmode -quit -nographics -projectPath "$PROJ" \
    -buildTarget "$t" -executeMethod "CliBuild.$t" \
    -accept-apiupdate -logFile - | tee "$PROJ/Logs/build-$t.log"
  echo "$t exit=${PIPESTATUS[0]}"
done
```

---

## 5. Run an arbitrary Editor method

Any `public static` method in an Editor assembly. Useful for one-off maintenance
(regenerating Addressables groups, re-serializing assets, custom scans).

```bash
"$UNITY" -batchmode -quit -nographics \
  -projectPath "$PROJ" \
  -executeMethod Tools.AddressablesMaint.RebuildGroups \
  -accept-apiupdate \
  -logFile - | tee "$PROJ/Logs/run.log"
CODE=${PIPESTATUS[0]}; echo "exit=$CODE"
```

Make the method call `EditorApplication.Exit(nonZero)` on failure — an exception
alone also yields exit 1, but an explicit code lets you distinguish causes.

---

## 6. Export / import a package

```bash
# Export
"$UNITY" -batchmode -quit -nographics -projectPath "$PROJ" \
  -exportPackage Assets/GameFoundation "$PROJ/Builds/GameFoundation.unitypackage" \
  -logFile -

# Import
"$UNITY" -batchmode -quit -nographics -projectPath "$PROJ" \
  -importPackage "$PROJ/Assets/ImportQueue/DOTweenPro.unitypackage" \
  -logFile -
```

---

## 7. License

Ask the user for the serial; never store it in a file the repo tracks and never
echo it back.

```bash
# Activate (Plus/Pro only — Personal has no serial)
"$UNITY" -batchmode -quit -nographics \
  -serial "$UNITY_SERIAL" -username "$UNITY_EMAIL" -password "$UNITY_PASSWORD" \
  -logFile -

# Return, so the seat is free for another machine
"$UNITY" -batchmode -quit -nographics -returnlicense -logFile -

# Offline / air-gapped
"$UNITY" -batchmode -nographics -manualLicenseFile Unity_v6.x.ulf -logFile -
```

---

## 8. Accelerator (shared import cache)

```bash
"$UNITY" -batchmode -quit -nographics \
  -projectPath "$PROJ" \
  -EnableCacheServer \
  -cacheServerEndpoint "accelerator.local:10080" \
  -cacheServerNamespacePrefix "VehicleRecycle" \
  -cacheServerWaitForUploadCompletion \
  -logFile -
```

`-cacheServerWaitForUploadCompletion` matters: without it `-quit` can kill the
Editor mid-upload and the next machine gets a cache miss.

---

## 9. Recovering a corrupt import state

Last resort — deletes `Library/` and reimports everything (tens of minutes on a
large project). Confirm with the user first.

```bash
"$UNITY" -batchmode -quit -nographics -projectPath "$PROJ" \
  -rebuildLibrary -accept-apiupdate -logFile - | tee "$PROJ/Logs/rebuild.log"
```

---

## 10. Minimal CI shape

```bash
set -e
VER=$(sed -n 's/^m_EditorVersion: //p' "$PROJ/ProjectSettings/ProjectVersion.txt" | tr -d '\r')
UNITY=$(/unity-local-controller path "$VER")

run() {  # run <logname> <args...>
  local name="$1"; shift
  "$UNITY" -batchmode -nographics -projectPath "$PROJ" -logFile - "$@" \
    | tee "$PROJ/Logs/$name.log"
  local code=${PIPESTATUS[0]}
  echo "$name exit=$code"
  return $code
}

run compile -quit -accept-apiupdate
run tests   -runTests -testPlatform EditMode -testResults "$PROJ/Logs/results.xml"
run build   -quit -buildTarget Android -executeMethod CliBuild.Android -accept-apiupdate
```

Gate on compile before tests, and on tests before build — a build over broken
code wastes the longest step in the pipeline.
