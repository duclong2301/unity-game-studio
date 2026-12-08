# Game Foundation — GameState & GameStateManager Architecture

## Table of contents

1. [System overview](#1-system-overview)
2. [GameState Enum](#2-gamestate-enum)
3. [GameStateManager](#3-gamestatemanager)
4. [GameplayController & internal state](#4-gameplaycontroller--internal-state)
5. [State transition diagrams](#5-state-transition-diagrams)
6. [State listener system (Listeners)](#6-state-listener-system-listeners)
7. [GameState-driven triggers](#7-gamestate-driven-triggers)
8. [Integration with the Mission System](#8-integration-with-the-mission-system)
9. [Integration with the UI System](#9-integration-with-the-ui-system)
10. [Main game flow](#10-main-game-flow)
11. [Overall architecture & dependency map](#11-overall-architecture--dependency-map)

---

## 1. System overview

The reference project is an open-world racing/driving game built in Unity. It uses a **two-layer state machine** architecture to manage the whole game lifecycle:

| Layer | Class | Scope | Communication |
|-----|-------|---------|------------|
| **Global State** | `GameStateManager` (static) | Whole application lifecycle | Event-driven (`OnGameStateChanged`) |
| **Gameplay State** | `GameplayController` (singleton) | Inside the gameplay scene | Event-driven (`OnStateChanged`) |

### Design principles

- **GameStateManager** coordinates state at the **application level** — initialization, main menu, gameplay, end of level.
- **GameplayController** coordinates state at the **gameplay level** — accepting/declining missions, doing a mission, completed, failed.
- The two systems **talk in both directions**: `GameplayController` listens to `GameStateManager.OnGameStateChanged` and also calls back into `GameStateManager.Play()`, `GameStateManager.Complete()`, etc.

---

## 2. GameState Enum

> **Note:** In the reference project, the source of the `GameState` enum and `GameStateManager` class **was not in the .cs files** under Assets — they were compiled straight into `Assembly-CSharp.dll`. This document was reconstructed from how they are actually used across the codebase.

```csharp
public enum GameState
{
    None         = 0,   // Not initialized yet
    Init         = 1,   // Initializing the game/level
    Main         = 2,   // On the main screen (Main Menu / Lobby)
    Ready        = 3,   // Prepared, ready to play
    Play         = 4,   // Playing (gameplay active)
    Restart      = 5,   // Request to replay the level
    Complete     = 6,   // Level completed (result processed)
    GameOver     = 7,   // Level failed (result processed)
    Next         = 8,   // Move on to the next level
    WaitComplete = 9,   // Waiting for/processing the win result
    WaitGameOver = 10,  // Waiting for/processing the lose result
    Other        = 11,  // Intermediate state (loading a new mission)
    Revice       = 12,  // Revive / continue after failing
}
```

### Detailed description of each state

| GameState | Description | When it happens |
|-----------|-------|-----------------|
| `None` | Initial default state | Right after app launch |
| `Init` | Loading the gameplay scene, spawning the player, initializing traffic | `GameManager.InitGame()` called when entering the game |
| `Main` | On the main screen/lobby | When returning to the menu, car selection, garage |
| `Ready` | Scene loaded, player spawned, countdown | After `Init` completes, before play is allowed |
| `Play` | Player is driving and doing a mission | After the countdown ends |
| `Restart` | Request to replay the current mission | Player picks Restart on the result UI |
| `Complete` | Mission succeeded, win result UI shown | After a delay once `WaitComplete` has finished |
| `GameOver` | Mission failed, lose result UI shown | After a delay once `WaitGameOver` has finished |
| `Next` | Move on to the next mission | Player picks Next on the result screen |
| `WaitComplete` | Intermediate state — stop the player, compute the result | Completion zone trigger or mission complete |
| `WaitGameOver` | Intermediate state — stop the player, compute the result | Failure zone trigger or mission failed |
| `Other` | Transitional loading state | While a new mission prefab is loading (`RequestMission`) |
| `Revice` | Revive after game over | Player watches an ad/pays to continue |

---

## 3. GameStateManager

### API (inferred from the codebase)

```csharp
public static class GameStateManager
{
    // ─── Properties ───
    public static GameState CurrentState { get; }

    // ─── Event ───
    public delegate void OnGameStateChangedDelegate(GameState current, GameState last, object data);
    public static event OnGameStateChangedDelegate OnGameStateChanged;

    // ─── State Transition Methods ───
    public static void Main();                    // → GameState.Main
    public static void Init();                    // → GameState.Init
    public static void Init(object data);         // → GameState.Init (kèm data)
    public static void Ready();                   // → GameState.Ready
    public static void Ready(object data);        // → GameState.Ready (with data, usually GameplayController.State)
    public static void Play();                    // → GameState.Play
    public static void Play(object data);         // → GameState.Play (with data, usually GameplayController.State)
    public static void Restart();                 // → GameState.Restart
    public static void Complete();                // → GameState.Complete
    public static void Complete(object data);     // → GameState.Complete (kèm MissionResult)
    public static void GameOver();                // → GameState.GameOver
    public static void GameOver(object data);     // → GameState.GameOver (kèm data)
    public static void Next();                    // → GameState.Next
    public static void WaitComplete();            // → GameState.WaitComplete
    public static void WaitGameOver();            // → GameState.WaitGameOver
    public static void Other();                   // → GameState.Other
    public static void Revice();                  // → GameState.Revice
}
```

### Architectural traits

- **Static class** — reachable from anywhere without a reference.
- **Event-driven** — every subscriber registers through `OnGameStateChanged += handler`.
- **Data passing** — most methods accept an `object data` argument so listeners get extra information (e.g. `GameplayController.State`, `MissionResult`).
- **Source not public** — the class lived in a compiled DLL, which shows it is **framework/engine code** in the Base layer.

---

## 4. GameplayController & internal state

### File: `Assets/_FRG/Scripts/GameplayController.cs`

`GameplayController` is a **singleton** that manages all gameplay logic in the scene, running alongside `GameStateManager`.

### State Enum (Gameplay-level)

```csharp
public enum State
{
    None,              // Not initialized yet
    Init,              // Initializing gameplay
    FreeRun,           // Free driving (no mission)
    AcceptQuest,       // Mission accepted, preparing
    DoingQuest,        // Doing the mission
    MissionCompleted,  // Mission completed
    CaptureSpeed,      // Capturing speed (mini-game)
    MissionFailed,     // Mission failed
    QuitMission,       // Mission abandoned midway
}
```

### Mapping between GameState ↔ GameplayController.State

```
GameState.Init          → State.Init
GameState.Ready         → PlayerState.Ready (player controller)
GameState.Play          → State.DoingQuest or State.FreeRun (depending on context)
GameState.WaitComplete  → State.MissionCompleted
GameState.WaitGameOver  → State.MissionFailed
GameState.Restart       → RestartMainMission()
GameState.Next          → RequestMission() or GameStateManager.Main()
```

### Lifecycle

```
Awake() → Subscribe to OnGameStateChanged
Start() → InitGame() coroutine
    → Create QuestMapHolder
    → Spawn player (player.PrepareCar)
    → Initialize TrafficSystem
    → If first-time → RequestMission(FTUE_Level)
    → Otherwise → GameStateManager.Ready() → GameStateManager.Play()
OnDestroy() → Unsubscribe, cleanup
```

---

## 5. State transition diagrams

### 5.1 GameState — main flow

```
                    ┌─────────────────────────────────────┐
                    │              APP START               │
                    └─────────────┬───────────────────────┘
                                  │
                                  ▼
                         ┌────────────────┐
                         │  GameState.None │
                         └───────┬────────┘
                                 │
                    GameStateManager.Init()
                                 │
                                 ▼
                    ┌────────────────────────┐
                    │    GameState.Init       │  ← Load gameplay scene
                    │  (GameManager.InitGame) │    Spawn player, traffic
                    └───────────┬────────────┘
                                │
                   GameStateManager.Ready()
                                │
                                ▼
                    ┌────────────────────────┐
                    │   GameState.Ready      │  ← Countdown (3, 2, 1, GO!)
                    │   Player positioned    │
                    └───────────┬────────────┘
                                │
                   GameStateManager.Play()
                                │
                                ▼
               ┌────────────────────────────────────┐
               │         GameState.Play              │  ← GAMEPLAY ACTIVE
               │   (FreeRun / DoingQuest)            │
               └──┬──────────┬──────────┬──────┬────┘
                  │          │          │      │
          Mission │   Mission│    Quit  │      │ RequestMission
         Complete │   Failed │   Mission│      │
                  │          │          │      │
                  ▼          ▼          │      ▼
    ┌──────────────┐ ┌──────────────┐  │  ┌──────────────┐
    │ WaitComplete │ │ WaitGameOver │  │  │ GameState     │
    │ (stop player │ │ (stop player │  │  │   .Other      │
    │  calc result)│ │  calc result)│  │  │ (loading...)  │
    └──────┬───────┘ └──────┬───────┘  │  └──────┬───────┘
           │                │          │         │
     delay │          delay │          │    When loaded  
           ▼                ▼          │         │
    ┌──────────────┐ ┌──────────────┐  │         ▼
    │  Complete    │ │  GameOver    │  │    ┌──────────┐
    │ (show UI    │ │ (show UI     │  │    │  Ready   │
    │  win result)│ │  lose result)│  │    └────┬─────┘
    └──┬───┬──────┘ └──┬────┬──────┘  │         │
       │   │           │    │         │    Play()│
  Next │   │Main   Revice  │Main     │         ▼
       │   │           │    │         │    ┌─────────┐
       ▼   │           ▼    │         │    │  Play   │
 ┌─────────┤    ┌──────────┐│         │    └─────────┘
 │  Next   │    │  Revice  ││         │
 │(next lv)│    │(continue)││         │
 └────┬────┘    └────┬─────┘│         │
      │              │      │         │
      │         Play()│      │         │
      │              ▼      │         │
      │         ┌────────┐  │         │
      │         │  Play  │  │         │
      │         └────────┘  │         │
      │                     │         │
      ▼                     ▼         │
 ┌──────────────────────────────┐     │
 │        GameState.Main        │◄────┘
 │   (lobby / main menu)       │
 └──────────────┬───────────────┘
                │
           Init() ──→ (back to the start)
```

### 5.2 GameplayController.State — mission flow

```
    ┌──────────┐
    │  None    │
    └────┬─────┘
         │ Init
         ▼
    ┌──────────┐     Suggest quest / Player enters zone
    │  Init    │─────────────────────────────────────┐
    └────┬─────┘                                     │
         │ Ready + Play                              │
         ▼                                           │
    ┌──────────────┐    AcceptQuest                   │
    │   FreeRun    │◄────────────────┐               │
    │ (free driving│    QuitMission  │               │
    │  timeout →   ├────────────────►│               │
    │  SuggestQuest│                 │               │
    └──────┬───────┘                 │               │
           │                         │               │
    RequestMission()                 │               │
           │                         │               │
           ▼                         │               │
    ┌──────────────┐                 │               │
    │ AcceptQuest  │─────────────────┤               │
    │ (load map,   │                 │               │
    │  setup)      │                 │               │
    └──────┬───────┘                 │               │
           │ Play(DoingQuest)        │               │
           ▼                         │               │
    ┌──────────────┐                 │               │
    │  DoingQuest  │                 │               │
    │ (mission     │                 │               │
    │  active)     │                 │               │
    └──┬───────┬───┘                 │               │
       │       │                     │               │
  Completed  Failed              QuitMission         │
       │       │                     │               │
       ▼       ▼                     │               │
 ┌──────────┐ ┌──────────────┐  ┌────────────┐      │
 │ Mission  │ │ Mission      │  │ QuitMission│──────►│
 │ Completed│ │ Failed       │  └────────────┘       │
 └──────────┘ └──────────────┘                       │
```

---

## 6. State listener system (Listeners)

### 6.1 GameStateListeners

**File:** `Assets/Base/GameStateManager/GameStateListeners.cs`

This component lets you **configure reactions to GameState from the Inspector** (no code needed):

```csharp
public class GameStateListeners : MonoBehaviour
{
    public bool actionOnEnable = false;
    public List<GameStateEvent> events;          // Configured in the Inspector

    [Serializable]
    public class GameStateEvent
    {
        public GameState state = GameState.None; // State to listen for
        public float delay = 0.5f;               // Delay before executing
        public UnityEvent action = null;          // Action to execute (UnityEvent)
    }
}
```

**Mechanism:**
1. `Awake()` — subscribes to `GameStateManager.OnGameStateChanged`.
2. When the GameState changes → finds the matching event in the list → delay → executes the `UnityEvent`.
3. Supports `actionOnEnable` — triggers automatically on `OnEnable` (for objects enabled/disabled per state).

**Use case:** toggle UI panels, effects, sounds and cameras on state changes without writing code.

### 6.2 GameplayStateListenner

**File:** `Assets/_FRG/Scripts/GameplayStateListenner.cs`

Like `GameStateListeners`, but listens to **GameplayController.State** (gameplay level):

```csharp
public class GameplayStateListenner : MonoBehaviour
{
    public List<Data> listeners;

    [Serializable]
    public class Data
    {
        public GameplayController.State state;
        public UnityEvent<GameplayController.State> trigger;
    }
}
```

---

## 7. GameState-driven triggers

Triggers are **collider-based components** placed in the scene; when the player enters one, it fires a state transition.

### Base Class: TriggerGameState

**File:** `Assets/_FRG/Scripts/Elements/TriggerGameState.cs`

```
TriggerGameState (abstract base)
├── TriggerWaitComplete    → GameStateManager.WaitComplete()
├── TriggerWaitGameOver    → GameStateManager.WaitGameOver()
└── TriggerCheckingResult  → IMissionSummery.EndMission()
```

**How it works:**
1. A collider (`isTrigger = true`) detects the player entering.
2. Checks `GameStateManager.CurrentState == GameState.Play` (only active during play).
3. Verifies the `"Player"` tag and the `PlayerControllerBase` component.
4. Runs the `IECheck()` coroutine (with a `timeDetect` delay).
5. Subclasses override `IECheck()` to call the matching transition.

### TriggerWaitComplete
When the player drives into the completion zone → `GameStateManager.WaitComplete()`.

### TriggerWaitGameOver  
When the player drives into the failure zone → `GameStateManager.WaitGameOver()`.

### TriggerCheckingResult
Handles more complex logic — calls `IMissionSummery.EndMission()` so the mission decides the result itself.

---

## 8. Integration with the Mission System

### MissionState Enum

**File:** `Assets/_FRG/Scripts/MissionSystem/Core/MissionState.cs`

```csharp
public enum MissionState
{
    NotStarted,  // Mission created but not started
    Active,      // In progress
    Paused,      // Paused
    Completed,   // Completed
    Failed,      // Failed
    Cancelled,   // Cancelled by the player
}
```

### Mission ↔ GameState flow

```
RequestMission(StageLevel)
    │
    ├── GameStateManager.Other()           // Switch to the loading state
    ├── Create MissionData for the GameMode
    ├── MissionManager.RequestMission()
    │
    ▼ OnMissionRequested (callback)
    │
    ├── currentState = State.AcceptQuest
    ├── Load QuestMap prefab
    ├── Setup player position
    ├── GameStateManager.Ready()
    ├── UICountdown (3, 2, 1, GO!)
    └── GameStateManager.Play(State.DoingQuest)
         │
         ├── MissionManager.StartMission()
         │
    ┌────┴────────────────────────────────┐
    │                                      │
    ▼ OnMissionCompleted                   ▼ OnMissionFailed
    │                                      │
    GameStateManager.WaitComplete()        GameStateManager.WaitGameOver()
    │                                      │
    State.MissionCompleted                 State.MissionFailed
    │                                      │
    StopMissionUpdateComponent()           StopMissionUpdateComponent()
    │                                      │
    delay (2s)                             delay (2s)
    │                                      │
    GameStateManager.Complete()            GameStateManager.GameOver()
```

### GameMode — play modes

```csharp
public enum GameMode
{
    Time        = 0,   // Race against the clock
    Destroy     = 1,   // Destroy targets
    Trial       = 2,   // Hill-climb challenge
    JumpDistance = 3,   // Long jump
    Pvp         = 4,   // PvP race against bots
    Free        = 5,   // Free driving
    Megaramp    = 6,   // Mega ramp (giant ramp jumps)
    Parking     = 7,   // Parking
    EscapePolice= 8,   // Escape the police
    SpeedCapture= 9,   // Speed camera
    Drift       = 10,  // Drift
    AirTime     = 11,  // Air time
    JumpCrash   = 12,  // Jump & crash
    Taxi        = 13,  // Taxi passengers
    All         = 999, // All modes
}
```

---

## 9. Integration with the UI System

### UIResultBase — result screen

**File:** `Assets/Samples/Scripts/UIResultBase.cs`

Handles showing the win/lose result and what to navigate to next:

| Button Action | Calls | Result |
|---------------|------|---------|
| `Restart()` | `GameStateManager.Restart()` | Replay the mission |
| `Home()` | `GameStateManager.Main()` | Back to the main menu |
| `NextStateAction(Next)` | `GameStateManager.Next()` | Go to the next level |
| `NextStateAction(Main)` | `GameStateManager.Main()` | Back to the main menu |
| `NextStateAction(Play)` | `GameStateManager.Ready(State.QuitMission)` | Back to FreeRun |

### UIReviceBase — revive

**File:** `Assets/Samples/Scripts/UIReviceBase.cs`

- Shown on `GameState.GameOver` or `WaitGameOver`.
- A countdown timer allows reviving.
- Free revives (limited by `reviceFree`) or watch an ad.
- Calls `GameStateManager.Revice()` on accept.
- On decline → the normal GameOver flow continues.

---

## 10. Main game flow

### 10.1 App startup

```
App Launch
    │
    ▼
GameManager.Awake()
    ├── DontDestroyOnLoad
    ├── Subscribe to OnGameStateChanged
    └── Subscribe to OnQualityChanged
    │
    ▼
GameManager.Start()
    ├── Load GameConfig
    ├── Setup StageLevelParent
    └── Check FTUE (First Time User Experience)
    │
    ▼
GameStateManager.Init()        ← Start initializing the game
    │
    ▼
GameManager.IEInitGame()
    ├── Show the loading screen
    ├── Load gameplay scene (SceneHelper.DOLoadScene)
    ├── Wait for the scene to be ready
    ├── Show an Interstitial Ad (if needed)
    └── Hide the loading screen
```

### 10.2 Entering the gameplay scene

```
GameplayController.Awake()
    ├── Check DataManager → if null → reload scene 0
    ├── instance = this
    └── Subscribe to OnGameStateChanged
    │
    ▼
GameplayController.Start()
    └── StartCoroutine(InitGame())
        ├── Setup QuestMapHolder
        ├── player.PrepareCar(levelMap)
        ├── Initialize TrafficSystem
        ├── If first-time → RequestMission(FTUE_Level)
        └── Otherwise:
            ├── GameStateManager.Ready()
            └── GameStateManager.Play()    ← Player starts FreeRun
```

### 10.3 FreeRun → accepting a mission

```
FreeRun (free driving around the city)
    │
    ├── Timeout → SuggestQuest() → UIRequestMission shown
    │   └── Player accepts → RequestMission(quest)
    │
    ├── Player drives into a QuestZone
    │   └── Trigger → RequestMission(quest)
    │
    └── Player picks a mission from the UI
        └── RequestMission(quest)
```

### 10.4 Returning to the main menu

```
GameStateManager.Main()
    │
    ▼
GameManager.OnGameStateChanged(Main)
    ├── Set current stage = BigCity (list[0])
    └── GoToMain()
        ├── Show loading
        ├── GameplayController.SaveData()
        ├── Load idle scene
        ├── Hide loading
        └── Check FTUE → GameStateManager.Init()
```

---

## 11. Overall architecture & dependency map

### Main components and their relationships

```
┌─────────────────────────────────────────────────────────────────┐
│                        BASE LAYER (Framework)                    │
│                                                                  │
│  ┌──────────────────┐  ┌──────────────┐  ┌──────────────────┐  │
│  │ GameStateManager │  │ DataManager  │  │ CurrencyManager  │  │
│  │ (static, DLL)    │  │ (singleton)  │  │                  │  │
│  │                  │  │              │  │                  │  │
│  │ • CurrentState   │  │ • GameConfig │  │                  │  │
│  │ • OnGameState    │  │ • UserData   │  │                  │  │
│  │   Changed        │  │ • StageDatas │  │                  │  │
│  │ • Main/Init/     │  │ • Vehicles   │  │                  │  │
│  │   Ready/Play/... │  │ • Characters │  │                  │  │
│  └────────┬─────────┘  └──────────────┘  └──────────────────┘  │
│           │                                                      │
└───────────┼──────────────────────────────────────────────────────┘
            │ OnGameStateChanged event
            │
┌───────────┼──────────────────────────────────────────────────────┐
│           │          APPLICATION LAYER                            │
│           │                                                      │
│  ┌────────▼─────────┐                                            │
│  │   GameManager    │  ← Scene loading, Ads, FTUE                │
│  │   (singleton,    │                                            │
│  │    DontDestroy)  │                                            │
│  └──────────────────┘                                            │
│                                                                  │
└──────────────────────────────────────────────────────────────────┘
            │
┌───────────┼──────────────────────────────────────────────────────┐
│           │          GAMEPLAY LAYER                               │
│           │                                                      │
│  ┌────────▼──────────────┐     ┌────────────────────┐            │
│  │  GameplayController   │────►│   MissionManager   │            │
│  │  (singleton, per-scene│     │   (mission lifecycle│            │
│  │   • State machine     │     │    request/start/   │            │
│  │   • Mission flow      │     │    complete/fail)   │            │
│  │   • Player management │     └────────────────────┘            │
│  └───────────────────────┘                                       │
│           │                                                      │
│  ┌────────▼──────────┐  ┌────────────────┐  ┌────────────────┐  │
│  │      Player       │  │ RacingManager  │  │ TrafficSystem  │  │
│  │  • controller     │  │ • QuestZones   │  │ • NPC vehicles │  │
│  │  • vehicleBase    │  │ • Bot racing   │  │ • Pathfinding  │  │
│  └───────────────────┘  └────────────────┘  └────────────────┘  │
│                                                                  │
│  ┌───────────────────────────────────────────────────────────┐   │
│  │              TRIGGER SYSTEM (Scene Objects)                │   │
│  │  TriggerWaitComplete │ TriggerWaitGameOver │ TriggerCheck │   │
│  └───────────────────────────────────────────────────────────┘   │
│                                                                  │
│  ┌───────────────────────────────────────────────────────────┐   │
│  │              LISTENER SYSTEM (Inspector-configurable)      │   │
│  │  GameStateListeners  │  GameplayStateListenner            │   │
│  └───────────────────────────────────────────────────────────┘   │
│                                                                  │
└──────────────────────────────────────────────────────────────────┘
            │
┌───────────┼──────────────────────────────────────────────────────┐
│           │          UI LAYER                                    │
│           │                                                      │
│  ┌────────▼──────────┐  ┌────────────────┐  ┌────────────────┐  │
│  │   UIResultBase    │  │  UIReviceBase  │  │ UIRequestMission│  │
│  │  (win/lose screen)│  │  (revive popup)│  │ (quest suggest) │  │
│  └───────────────────┘  └────────────────┘  └────────────────┘  │
│                                                                  │
└──────────────────────────────────────────────────────────────────┘
```

### Subscriber map — who listens to GameState?

| Subscriber | File | Main reaction |
|------------|------|----------------|
| `GameManager` | Samples/GameManager/GameManager.cs | Scene loading, Init/Main/Next flow |
| `GameplayController` | _FRG/Scripts/GameplayController.cs | Gameplay state transitions, Mission management |
| `GameStateListeners` | Base/GameStateManager/GameStateListeners.cs | Inspector-configured UnityEvents |
| `DataManager` | Base/DataManager/DataManager.cs | Data save/load |
| `RCC_Camera` | RealisticCarControllerV3/Scripts/RCC_Camera.cs | Camera behavior per state |
| `LoadScene` | _FRG/Scripts/LoadScene.cs | Scene transitions |
| `UIResultBase` | Samples/Scripts/UIResultBase.cs | Result screen actions |
| `UIReviceBase` | Samples/Scripts/UIReviceBase.cs | Revive popup |

---

## Summary

The reference project's Game Foundation architecture is built on:

1. **Two nested state machines** — `GameStateManager` (global) coordinates the app lifecycle, `GameplayController` (per scene) coordinates gameplay logic.
2. **Event-driven architecture** — communication through C# events (`OnGameStateChanged`, `OnStateChanged`) reduces coupling between components.
3. **Inspector-friendly listener system** — `GameStateListeners` and `GameplayStateListenner` let designers configure reactions without code.
4. **Trigger-based progression** — collider triggers in the scene (`TriggerWaitComplete`, `TriggerWaitGameOver`) let level design decide when a mission ends.
5. **Separate Mission System** — `MissionManager` handles the mission lifecycle with its own `MissionState` and talks back to `GameStateManager` through callback events.
6. **Data-driven flow** — `DataManager` provides `GameConfig`, `UserData`, `StageDatas` for every logic decision (FTUE, ad timing, revive limits, etc.).
