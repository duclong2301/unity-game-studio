# Unity Editor CLI — Argument Reference

Verified against the **Unity 6.4 (6000.4)** manual and **Test Framework 1.4**.
Flags introduced after the LLM knowledge cutoff must be re-checked against the
live docs before use — see [VERSION.md](../../../../docs/engine-reference/unity/VERSION.md).

Sources:
- [Unity Editor command line arguments (6000.4)](https://docs.unity3d.com/6000.4/Documentation/Manual/EditorCommandLineArguments.html)
- [Build a player from the command line (6000.4)](https://docs.unity3d.com/6000.4/Documentation/Manual/build-command-line.html)
- [Run tests from the command line (Test Framework 1.4)](https://docs.unity3d.com/Packages/com.unity.test-framework@1.4/manual/reference-command-line.html)
- [Manage your license through the command line (6000.4)](https://docs.unity3d.com/6000.4/Documentation/Manual/ManagingYourUnityLicense.html)

---

## Core execution

| Flag | Meaning |
|---|---|
| `-batchmode` | Runs Unity with no GUI and no human interaction. Modal dialogs fail instead of blocking. |
| `-quit` | Exits the Editor once the command completes. **Do not combine with `-runTests`.** With Accelerator, pair it with `-cacheServerWaitForUploadCompletion`. Async code started by `-executeMethod` may be cut off. |
| `-projectPath <path>` | Project to open. Absolute or relative. |
| `-executeMethod <Class.Method>` | Runs a `public static` Editor method after the project loads. Returns exit code **1** if the method throws, or the value passed to `EditorApplication.Exit`. The class must live under an `Editor` folder / Editor assembly. |
| `-nographics` | Skips graphics device initialization. Batchmode only. **Suppresses log output unless `-logFile` is given.** Cannot bake Global Illumination. |
| `-silent-crashes` | Suppresses the crash dialog — required for unattended runs. |
| `-forgetProjectPath` | Does not add the project to the Hub / launcher history. |

## Logging

| Flag | Meaning |
|---|---|
| `-logFile <path>` | Editor log destination. Use `-` to stream to stdout — always do this. |
| `-timestamps` | Prefixes each log line with a timestamp and thread id. |
| `-stackTraceLogType <None\|ScriptOnly\|Full>` | Stack trace verbosity. |
| `-cleanedLogFile <path>` | Log with Unity's own noise removed (where supported). |

## Build

| Flag | Meaning |
|---|---|
| `-buildTarget <name>` | Active build platform. Values: `android`, `ios`, `win64`, `linux64`, `osxuniversal`, `webgl`, and the console targets. |
| `-activeBuildProfile <path>` | Uses a saved Build Profile asset instead of `-buildTarget`. Carries the profile's scripting defines. Preferred when the project has profiles. |
| `-buildWindows64Player <path>` | Direct 64-bit Windows build, no build script needed. Ignores custom BuildPlayerOptions. |
| `-buildLinux64Player <path>` | Direct 64-bit Linux build. |
| `-buildOSXUniversalPlayer <path>` | Direct macOS universal build. |
| `-accept-apiupdate` | Lets the API Updater run in batchmode. **Omitting it turns updatable API into compiler errors.** |
| `-disable-assembly-updater [names]` | Skips the assembly updater for the listed assemblies (all, if none listed). |

> You cannot build more than one target in a single invocation. Loop the command.

## Testing (com.unity.test-framework)

| Flag | Meaning |
|---|---|
| `-runTests` | Runs the project's tests. |
| `-testPlatform <EditMode\|PlayMode\|<BuildTarget>>` | Where tests run. Defaults to EditMode. A build target runs them on a player. |
| `-testResults <path>` | NUnit XML output path. Defaults to the project root. |
| `-testFilter <a;b>` | Semicolon-separated test names, or a regex. |
| `-testCategory <a;b>` | Semicolon-separated categories; prefix `!` to exclude. Combined with `-testFilter`, both must match. |
| `-assemblyNames <a;b>` | Restricts the run to these test assemblies. |
| `-testSettingsFile <path>` | A `TestSettings.json` config. |
| `-playerHeartbeatTimeout <sec>` | How long the Editor waits for a player heartbeat. Default 600s. |
| `-runSynchronously` | Runs the whole suite inside one Editor update. **EditMode only.** |
| `-randomOrderSeed <n>` | Seeds test randomization. |
| `-retry <n>` | Retries each failing test up to n times. |
| `-repeat <n>` | Repeats each passing test up to n times. |
| `-orderedTestListFile <path>` | Text file naming tests in execution order. |

> **Exit codes**: the Test Framework docs state there is *no common definition
> for exit codes reported by individual Unity components under test*. Parse the
> results XML; use the exit code only as a coarse signal.

## Project management

| Flag | Meaning |
|---|---|
| `-createProject <path>` | Creates an empty project. |
| `-cloneFromTemplate <path>` | With `-createProject`, seeds from a template archive. |
| `-importPackage <path>` | Imports a `.unitypackage` with no dialog. |
| `-exportPackage <folders...> <file>` | Exports folders as a `.unitypackage`. |
| `-rebuildLibrary` | Deletes `Library/` and forces a full reimport. Slow — last resort for corrupt import state. |
| `-consistencyCheck` | Runs importer consistency verification on startup. |

## Licensing

| Flag | Meaning |
|---|---|
| `-serial <SB-XXXX-...>` | Activates a Plus/Pro serial. Requires `-batchmode` and `-quit`. Personal licenses have no serial. |
| `-username <email>` / `-password <pw>` | Unity account credentials for activation. |
| `-returnlicense` | Returns the active serial or named-user license. |
| `-manualLicenseFile <file.ulf>` | Offline activation with a pre-generated license file. |

> On headless CI, add `-nographics` to license commands or macOS/Linux runners
> throw a WindowServer error. Never log the serial or password.

## Cache server (Accelerator)

| Flag | Meaning |
|---|---|
| `-EnableCacheServer` | Turns on the Accelerator. Needs `-cacheServerEndpoint`. |
| `-cacheServerEndpoint <host:port>` | Accelerator address. |
| `-cacheServerNamespacePrefix <p>` | Partitions cache data per project/version. |
| `-cacheServerWaitForUploadCompletion` | Blocks exit until uploads finish. Pair with `-quit`. |

## Profiling and debugging

| Flag | Meaning |
|---|---|
| `-deepprofiling` | Enables Deep Profiling for the CPU profiler. |
| `-profiler-enable` | Profiles from startup. |
| `-profiler-log-file <path.raw>` | Streams profiler data to a file. |
| `-wait-for-managed-debugger` | Pauses until a debugger attaches. |
| `-disableManagedDebugger` | Disables the debugger listen socket. |

## Graphics API selection

`-force-d3d12`, `-force-vulkan`, `-force-glcore`, `-force-device-index <n>`.
Useful when a CI box picks the integrated GPU and PlayMode tests fail to render.
