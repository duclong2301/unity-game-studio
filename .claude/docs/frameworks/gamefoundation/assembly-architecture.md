# GameFoundation — Assembly & Layer Architecture

> Written: 2026-09-04. Describes the state after the assembly-split refactor.
> Companion documents: [`README.md`](README.md), [`gamestate-architecture.md`](gamestate-architecture.md),
> [`uimanager-architecture.md`](uimanager-architecture.md), [`datamanager-architecture.md`](datamanager-architecture.md).

---

## 1. Why split into assemblies

Previously the whole framework (~42k lines, 254 files) lived in **one** `GameFoundation.asmdef`.
No boundary was checked by the compiler, so dependency cycles formed without anyone noticing:

| Cycle edge (now cut) | What it really was | How it was cut |
|---|---|---|
| `Core` → `UISystem` | unused `using` in `GameManager.cs` | removed the `using` |
| `Core` → `DataSystem` | unused `using` in `GameManager.cs` | removed the `using` |
| `GameModeSystem` → `UISystem` | unused `using` | removed the `using` |
| `DataSystem` → `Localization` | **Real** — `PlayerSettings.LanguageMode` | moved the `LanguageSelectionMode` enum into the `DataSystem` assembly, keeping the `GameFoundation.Localization` namespace so no call site had to change |
| `SceneSystem` → `UISystem` | **Real** — `LoadingEvent` was declared in `UISystem/Events/` | moved `LoadingEvent` down into the kernel (`EventSystem/Events/`) |
| `Managers` ↔ `Services` | **Real** — `SystemConfiguration` called `MobileSDKManager`, while `AdsIntegrationManager` called back the other way | moved `SystemConfiguration/` up into the `Services` assembly and renamed its namespace to `GameFoundation.Services.SystemConfig` |

The first three edges were just unused `using` directives. The last three were real dependencies, and each one exposed
a type living in the wrong layer:

- `LoadingEvent` is a **progress notification**, not a UI type. Its publishers
  (`SceneFlowManager`, `GameModeManager`) sit *below* the UI layer; the UI only renders it. Keeping it in
  `UISystem` forced the lower layers to depend upward on the UI assembly.
- `SystemConfiguration` is an **orchestrator** that pushes config down to the other managers, so it belongs
  at the top of the stack, not in the middle of `Managers/`.

> These two edges only show up when the compiler runs, not by reading `using` lines — they use fully-qualified names
> (`GameFoundation.Services.MobileSDK.MobileSDKManager.Instance`) or types in the same namespace.
> When auditing dependencies, always scan **fully-qualified references too**, not just `using` lines.

Splitting the assemblies **locks** that result in: from now on a `using` in the wrong direction is a compile error,
not silent technical debt.

---

## 2. Layer diagram

```
                        ┌───────────────────────────┐
      L0  kernel        │      GameFoundation       │
                        │  Core/ (Base, Utilities,  │
                        │  Diagnostics), Attributes/│
                        │  Extensions/, Components/,│
                        │  EventSystem/             │
                        └────────────┬──────────────┘
                                     │
         ┌──────────────┬────────────┼────────────┬──────────────┐
         │              │            │            │              │
   ┌─────▼─────┐  ┌─────▼─────┐ ┌────▼─────┐ ┌────▼────────┐     │
L1 │DataSystem │  │    UI     │ │SceneSystem│ │CommandSystem│     │
   └─────┬─────┘  └───────────┘ └────┬─────┘ └─────────────┘     │
         │                           │                           │
   ┌─────▼─────┐              ┌──────▼────────┐                  │
L2 │ Managers  │              │GameModeSystem │                  │
   └─────┬─────┘              └──────┬────────┘                  │
         │                           │                           │
         └───────────┬───────────────┴───────────────────────────┘
                     │
              ┌──────▼──────┐
L3            │  Services   │   (MobileSDK: Ads, Analytics,
              └─────────────┘    Consent, RemoteConfig, Permissions)
```

**Rule:** arrows only point down. No assembly references upward, and assemblies
on the same layer do not reference each other (except for the edges drawn explicitly above).

---

## 3. Assembly table

| Assembly | Folder | References GameFoundation.* |
|---|---|---|
| `GameFoundation` | `Core/`, `Attributes/`, `Extensions/`, `Components/`, `EventSystem/` | — |
| `GameFoundation.DataSystem` | `DataSystem/` | `GameFoundation` |
| `GameFoundation.UI` | `UISystem/` | `GameFoundation` |
| `GameFoundation.SceneSystem` | `SceneSystem/` | `GameFoundation` |
| `GameFoundation.CommandSystem` | `CommandSystem/` | `GameFoundation` |
| `GameFoundation.Managers` | `Managers/` (Audio, Haptic, Localization) | `GameFoundation`, `.DataSystem` |
| `GameFoundation.GameModeSystem` | `GameModeSystem/` | `GameFoundation`, `.SceneSystem` |
| `GameFoundation.Services` | `Services/` (MobileSDK, Permissions, SystemConfiguration) | `GameFoundation`, `.DataSystem`, `.Managers`, `.SceneSystem`, `.GameModeSystem` |

Auxiliary assemblies (roles unchanged): `GameFoundation.Editor`, `SDKInstallManager.Editor`,
`MessagePack.Unity`, and 3 test assemblies.

> **Note on `Editor/` folders nested inside a runtime assembly**
> (`DataSystem/Editor/`, `Managers/AudioManagement/Editor/`, `Core/Editor/`…):
> Unity's "a folder named Editor is editor-only" convention does **not** apply inside an asmdef.
> These files still compile into the runtime assembly and are only safe because every one of them is wrapped in
> `#if UNITY_EDITOR`. Keep that rule when adding new files to these folders.

---

## 4. The Manager contract

### 4.1 Tier decides first, Priority decides second

```csharp
[ManagerTier(ManagerTier.Secondary)]          // omitted ⇒ defaults to Core
public class AudioManager : SingletonMono<AudioManager>, IManager
{
    public int Priority => 10;
}
```

`ManagerInitializer` initializes **all** of the `Core` tier before moving on to the `Secondary` tier.
Priority only orders managers **within one tier** — Priority 10 in Secondary still runs after
Priority 90 in Core. Equal priorities are sorted by `Name` for stability.

| Tier | Lives in | Initialized when | DontDestroyOnLoad |
|---|---|---|---|
| `Core` | scene `0_Boot` | inside `Bootstrap.Awake()`, synchronously | Yes |
| `Secondary` | scene `1_Manager` | after that scene finishes loading additively | No |

The `Secondary` tier is **not** DDOL because scene `1_Manager` is never unloaded — keeping them
in place makes them inspectable in the Hierarchy.

### 4.2 Current Priority table

| Tier | Priority | Manager | Singleton kind |
|---|---|---|---|
| Core | 1 | `EventManager` | `SingletonMono` |
| Core | 5 | `DataManager` | `Singleton` (POCO) |
| Core | 6 | `SaveManager` | `Singleton` (POCO) |
| Core | 7 | `HapticManager` | `Singleton` (POCO) |
| Core | 8 | `LanguageManager` | `Singleton` (POCO), async |
| Core | 10 | `GameManager` | `SingletonMono` |
| Core | 12 | `SceneFlowManager` | `SingletonMono` |
| Core | 15 | `UIManager` | `SingletonMono` |
| Secondary | 1 | `PermissionManager` | `SingletonMono`, async |
| Secondary | 10 | `AudioManager` | `SingletonMono` |
| Secondary | 14 | `CommandManager` | `Singleton` (POCO) |
| Secondary | 14 | `GameModeManager` | `SingletonMono` |
| Secondary | 75 | `MobileSDKManager` | `SingletonMono`, async |
| Secondary | 90 | `AdsIntegrationManager` | `SingletonMono` |
| Secondary | 200 | `SystemConfiguration` | `SingletonMono` |

### 4.3 The two singleton kinds — how they differ

- **`SingletonMono<T>`** — has a GameObject and `[SerializeField]` config in the scene.
  `Instance` **returns `null`** (with a warning) if the type is in the `Secondary` tier and scene `1_Manager`
  has not finished loading. This is deliberate: auto-spawning there would create an empty object with no config, and then the
  real object would be destroyed in `Awake()` as a duplicate singleton — a silent failure. So **always use `?.`** when
  accessing a Secondary-tier manager.
- **`Singleton<T>`** — a plain POCO, `new T()`. It has no scene config, so it needs no
  tier guard. Putting `[ManagerTier(Secondary)]` on this kind only affects *init order*,
  not how the instance is created.

---

## 5. Boot flow

```
Bootstrap.Awake()
  ├─ SetupApplication()                    targetFrameRate, sleepTimeout
  ├─ ManagerInitializer.InitializeTier(Core)
  │     ├─ DiscoverManagerTypes()          reflection once, classify by tier
  │     │                                  does NOT touch the "Instance" property
  │     └─ resolve Instance + Initialize() theo Priority
  └─ LoadSecondaryManagersAsync()          coroutine
        ├─ SceneManager.LoadSceneAsync("1_Manager", Additive)
        │     (uses SceneManager directly, NOT SceneFlowManager —
        │      SceneFlowManager would unload this scene per its UnloadPolicy)
        └─ InitializeTier(Secondary)

BootLoadingController  waits for every IAsyncInitializable to finish
  └─ Bootstrap.NotifyAllManagersReady()
        └─ EventManager.Publish(BootCompleted)
              └─ GameManager.ChangeState(MainMenu)
                    └─ SceneFlowManager loads scenes per SceneStateMappingConfig
```

The key point: `DiscoverManagerTypes()` reads the tier from the **`Type`** via `ManagerTierAttribute`
before touching the static `Instance` property. Done the other way round, Secondary-tier managers would
be auto-spawned during the Core phase.

---

## 6. EventSystem — AOT constraints

`EventManager` **must not use reflection on the dispatch path**. Why:

Every framework event is a `struct` (`GameStateChangeEvent`, `BootCompleted`, …).
IL2CPP does not share generic code between value-type instantiations, so
`MethodInfo.MakeGenericMethod(structType)` has no AOT version available and **throws on
device** even though it works fine in the Editor (Mono). The old version dispatched with exactly that mechanism.

Current structure:

| Component | Role |
|---|---|
| `SubscriptionChannel` (non-generic) | Handle to the subscriber list of one event type. Lets `UnsubscribeAll`, `CleanDeadSubscribers` and diagnostics run through virtual calls instead of reflection. |
| `SubscriptionChannel<T>` | The real generic version; holds `List<TypedSubscription<T>>` plus a reusable dispatch buffer. |
| `IQueuedEvent` / `QueuedEvent<T>` | A queued event that knows how to dispatch itself. `QueuedEvent<T>` is pooled. |
| `SubscriptionBase` | Non-generic view of a subscription — editor tooling no longer needs reflection. |

**Allocation budget:** publishing and draining the queue allocate no heap memory on the normal path
(reused buffers + pooling). The re-entrant case — a handler publishing the same event type again —
falls back to a temporary copy, which is rare by design.

When adding a new API to `EventManager`: if you find yourself needing `MakeGenericMethod`, add an
abstract method to `SubscriptionChannel` instead of using reflection.

---

## 7. Logging

Runtime code uses `GFLog` (`GameFoundation.Core.Diagnostics`), **not** `Debug.Log`
directly.

```csharp
GFLog.Info($"[UIManager] Layer registered: {layer}");   // [Conditional] — stripped in release
GFLog.Warn($"[DataManager] Slot {id} is empty");       // [Conditional] — stripped in release
GFLog.Error($"[SaveManager] Write failed: {ex}");       // ALWAYS kept
```

`Info`/`Warn` mang `[Conditional("UNITY_EDITOR")]` + `[Conditional("DEVELOPMENT_BUILD")]`
(two attributes = OR). The compiler removes both the call **and the argument-building expression** in release —
that is the real point: `Debug.Log($"...")` still allocates and formats the string even when
`Debug.unityLogger.logEnabled = false`.

`Error`/`Exception` are deliberately **not** conditional — errors must still be reported from shipped builds.

Exception: code under `Editor/` and `Tests/` keeps using `Debug.*` as normal.

---

## 8. Rules for adding new code

1. **Adding a new system** → create its own folder + its own `.asmdef`, place it on the right layer, reference only downward.
2. **Needing a type from a higher layer** → that is a sign of a design mistake. Invert it with an event
   (`EventManager`) or an interface placed in the lower layer.
3. **A new manager** → implement `IManager`, pick its tier with `[ManagerTierAttribute]`, and register its
   Priority in the table in §4.2.
4. **Accessing a Secondary-tier manager** → always `?.`; `Instance` may be `null`.
5. **Runtime logging** → `GFLog`, not `Debug.Log`.
6. **`Editor/` folders inside a runtime assembly** → wrap in `#if UNITY_EDITOR`.

---

## 9. Remaining technical debt (deliberately not handled yet)

| Item | Notes |
|---|---|
| 11 utility types with no consumers | `GameConstants`, `LayerConstants`, `TagConstants`, `CollectionExtensions`, `TransformExtensions`, `VectorExtensions`, `ColorHelper`, `MathHelper`, `TimeHelper`, `IObserver`, `Subject`. Namespaces normalized but **not deleted** — keep-or-drop decision pending. |
| `EventSubscription.cs` | Marked `[Obsolete]`, unused. |
| `GameConstants.GameName = "BlockPuzzle3D"` | Leftover from another project. |
| `UIManager.cs` at 1327 lines | Handles screen + popup + modal + overlay navigation + cache + layers. Candidate for splitting. |
| `SingleEventsystem.cs` | No consumers. |
