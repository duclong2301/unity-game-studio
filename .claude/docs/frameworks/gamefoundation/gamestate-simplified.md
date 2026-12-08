Zen Game Foundation - GameState & GameStateManager Architecture

## Table of contents

1. [System overview](#1-system-overview)
2. [GameState Enum](#2-gamestate-enum)
3. [GameStateManager](#3-gamestatemanager)
4. [State transition diagram](#4-state-transition-diagram)
5. [GameStateListeners](#5-gamestatelisteners)
6. [Subscriber Map](#6-subscriber-map)
7. [Summary](#7-summary)

---

## 1. System overview

This variant targets Unity projects where the **Game Foundation** layer manages the whole application lifecycle through `GameStateManager` — a static class that coordinates state at the application level.

| Component | Role |
|------------|---------|
| `GameState` (enum) | Defines every possible application state |
| `GameStateManager` (static class) | Coordinates state transitions and broadcasts events to the whole system |
| `GameStateListeners` (MonoBehaviour) | Lets you configure reactions to GameState from the Inspector |

### Design principles

- **Event-driven** — every component subscribes to `GameStateManager.OnGameStateChanged` to react when the state changes.
- **Static access** — `GameStateManager` is reachable from anywhere without a reference.
- **Data passing** — each state transition can carry an `object data` payload to give listeners context.

---

## 2. GameState Enum

> **Note:** In the project this was documented from, the source of the `GameState` enum and `GameStateManager` class **was not in the .cs files** under Assets — they were compiled straight into `Assembly-CSharp.dll`. This document was reconstructed from how they are actually used across the codebase.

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
| `None` | Initial default state | Right after app launch, before Bootstrap finishes loading MainScene |
| `Main` | On the main screen/lobby | Right after Bootstrap finishes loading MainScene, or when returning to the menu |
| `Init` | Loading GameplayScene, initializing game objects and systems | User clicks Play → `GameStateManager.Init()` → `GameplayController.InitGame()` |
| `Ready` | Scene loaded, player ready, countdown | After `Init` completes, before play is allowed |
| `Play` | Player is playing and pursuing the objective | After the countdown ends |
| `Restart` | Request to replay the current level | Player picks Restart on the result UI |
| `Complete` | Level won, win result UI shown | After a delay once `WaitComplete` has finished |
| `GameOver` | Level lost, lose result UI shown | After a delay once `WaitGameOver` has finished |
| `Next` | Move on to the next level | Player picks Next on the result screen |
| `WaitComplete` | Intermediate state — gameplay stops, result is computed | When the win condition triggers |
| `WaitGameOver` | Intermediate state — gameplay stops, result is computed | When the lose condition triggers |
| `Other` | Transitional loading state | While new game content is loading |
| `Revice` | Revive / continue after game over | Player watches an ad/pays to continue |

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
    public static void Ready(object data);        // → GameState.Ready (kèm data)
    public static void Play();                    // → GameState.Play
    public static void Play(object data);         // → GameState.Play (kèm data)
    public static void Restart();                 // → GameState.Restart
    public static void Complete();                // → GameState.Complete
    public static void Complete(object data);     // → GameState.Complete (kèm data)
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
- **Data passing** — most methods accept an `object data` argument so listeners get extra information.
- **Source not public** — the class lived in a compiled DLL, which shows it is **framework/engine code** in the Base layer.

### Usage

**Subscribing:**
```csharp
void Awake()
{
    GameStateManager.OnGameStateChanged += OnGameStateChanged;
}

void OnDestroy()
{
    GameStateManager.OnGameStateChanged -= OnGameStateChanged;
}

void OnGameStateChanged(GameState current, GameState last, object data)
{
    switch (current)
    {
        case GameState.Init:
            // Handle initialization
            break;
        case GameState.Play:
            // Start gameplay
            break;
        case GameState.Complete:
            // Show the win result
            break;
        case GameState.GameOver:
            // Show the lose result
            break;
    }
}
```

**Triggering transitions:**
```csharp
GameStateManager.Init();                    // Start initializing
GameStateManager.Ready();                   // Ready to play
GameStateManager.Play();                    // Start gameplay
GameStateManager.WaitComplete();            // Wait for completion processing
GameStateManager.Complete();                // Complete the level
GameStateManager.Main();                    // Return to the menu
```

---

## 4. State transition diagram

```
                    ┌─────────────────────────────────────┐
                    │              APP START               │
                    └─────────────┬───────────────────────┘
                                  │
                                  ▼
                         ┌─────────────────┐
                         │  GameState.None  │  ← Default (app just launched)
                         └────────┬────────┘
                                  │
                     Bootstrap loads MainScene
                                  │
                      GameStateManager.Main()
                                  │
                                  ▼
                    ┌─────────────────────────┐
                    │     GameState.Main       │  ← Main Menu / Lobby
                    └────────────┬────────────┘
                                 │
                    User clicks Play button
                    GameStateManager.Init()
                    + SceneManager.LoadScene("GameplayScene")
                                 │
                                 ▼
                    ┌─────────────────────────┐
                    │     GameState.Init       │  ← GameplayScene loads
                    │   (GameplayController    │     GameplayController.InitGame()
                    │     .InitGame runs)      │     spawn objects, load data, etc.
                    └────────────┬────────────┘
                                 │
                    InitGame complete
                    GameStateManager.Ready()
                                 │
                                 ▼
                    ┌─────────────────────────┐
                    │     GameState.Ready      │  ← UI shows "READY" / countdown
                    └────────────┬────────────┘
                                 │
                    Countdown done (default 1s)
                    GameStateManager.Play()
                                 │
                                 ▼
               ┌─────────────────────────────────────┐
               │          GameState.Play              │  ← GAMEPLAY ACTIVE
               └──┬──────────┬──────────┬───────┬────┘
                  │          │          │       │
              Win │      Lose │  Restart │       │ Load new level
        condition │ condition │          │       │
                  │          │          │       │
                  ▼          ▼          ▼       ▼
    ┌──────────────┐ ┌──────────────┐ ┌────┐ ┌──────────────┐
    │ WaitComplete │ │ WaitGameOver │ │Init│ │ GameState     │
    │ (stop game,  │ │ (stop game,  │ └──┬─┘ │   .Other      │
    │  calc result)│ │  calc result)│    │   │ (loading...)  │
    └──────┬───────┘ └──────┬───────┘    │   └──────┬───────┘
           │                │        InitGame   When loaded  
     delay │          delay │            │           │
           ▼                ▼            ▼           ▼
    ┌──────────────┐ ┌──────────────┐ ┌──────────┐ ┌──────────┐
    │  Complete    │ │  GameOver    │ │  Ready   │ │  Ready   │
    │ (show UI     │ │ (show UI     │ └────┬─────┘ └────┬─────┘
    │  win result) │ │  lose result)│      │Play()       │Play()
    └──┬───┬───────┘ └──┬────┬──────┘      ▼            ▼
       │   │            │    │          ┌──────┐    ┌──────┐
  Next │   │ Main   Revice  │ Main     │ Play │    │ Play │
       │   │            │    │          └──────┘    └──────┘
       ▼   │            ▼    │
 ┌─────────┤     ┌──────────┐│
 │  Next   │     │  Revice  ││
 │(next lv)│     │(continue)││
 └────┬────┘     └────┬─────┘│
      │               │Play() │
      │               ▼       │
      │          ┌────────┐   │
      │          │  Play  │   │
      │          └────────┘   │
      ▼                       ▼
 ┌──────────────────────────────────┐
 │         GameState.Main           │
 │     (lobby / main menu)          │
 └──────────────┬───────────────────┘
                │
        User clicks Play again
        GameStateManager.Init() ──→ (back to Init)
```

---

## 5. GameStateListeners

**File:** `Assets/Foundation/GameStateManager/GameStateListeners.cs`

A component that lets you **configure reactions to GameState from the Inspector** without writing code:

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

### How it works

1. `Awake()` — subscribes to `GameStateManager.OnGameStateChanged`.
2. When the GameState changes → finds the matching `GameStateEvent` in the `events` list.
3. If found → waits `GameStateEvent.delay` → executes the `UnityEvent action`.
4. Uses `DOTween.Kill(GetInstanceID())` to cancel a pending delay if the state keeps changing.
5. `actionOnEnable = true` → automatically triggers on `OnEnable` using the current `CurrentState` (for objects toggled per state).
6. `OnDestroy()` — unsubscribes the event.

### Use case

- Toggle UI panels on state changes.
- Trigger effects, sounds and cameras at specific moments.
- Designers configure reaction logic directly in the Inspector without programming.

---

## 6. Subscriber Map

The main components listening to `GameStateManager.OnGameStateChanged`:

| Subscriber | File | Main reaction |
|------------|------|----------------|
| `GameManager` | GameManager.cs | Scene loading, Init/Main/Next flow |
| `GameplayController` | GameplayController.cs | Gameplay state transitions |
| `GameStateListeners` | GameStateListeners.cs | Inspector-configured UnityEvents |
| `DataManager` | DataManager.cs | Data save/load |
| `LoadScene` | LoadScene.cs | Scene transitions |

---

## 7. Summary

This Game Foundation layer is built on:

1. **GameStateManager (static)** — coordinates the whole application lifecycle with 13 states. Main flow: `None` → `Main` (Bootstrap) → `Init` (user clicks Play, `GameplayController.InitGame()`) → `Ready` (countdown) → `Play` (gameplay) → `WaitComplete`/`WaitGameOver` → `Complete`/`GameOver`. This architecture fits any game genre: casual, puzzle, action, RPG, racing, etc.
2. **Event-driven architecture** — communication through the `OnGameStateChanged` event reduces coupling between components.
3. **GameStateListeners** — an Inspector-friendly component that lets designers configure state reactions without code.
4. **Data passing** — each transition can carry an `object data` payload to give listeners context.
