# GameFoundation Framework

> **Unity Game Foundation** is a custom framework for Unity games that provides the core systems for building games quickly and maintainably.

## Overview

GameFoundation provides 3 main systems:

| System | Description | Reference |
|--------|-------|----------------|
| **DataManager** | Save/load system with binary serialization, supports multiple data collections | [datamanager-architecture.md](datamanager-architecture.md) |
| **GameStateManager** | Global state machine managing the application lifecycle | [gamestate-architecture.md](gamestate-architecture.md) |
| **UIManager** | UI layer management theo SOLID principles | [uimanager-architecture.md](uimanager-architecture.md) |

## Overall architecture

```
GameFoundation
├── DataManager          ← Persistence layer
│   ├── GameData         ← Main save container
│   ├── UserData         ← User profile
│   ├── GameConfig       ← Game configuration
│   └── Collections      ← Extensible data collections
│
├── GameStateManager     ← Application lifecycle
│   ├── GameState enum   ← 13 states (None → Revice)
│   └── Events           ← OnGameStateChanged
│
└── UIManager            ← Presentation layer
    ├── Scene Layer      ← Full-screen scenes
    ├── Popup Layer      ← Modal popups
    ├── Dialog Layer     ← Blocking dialogs
    ├── Toast Layer      ← Notifications
    └── Loading Layer    ← Loading screens
```

## Design principles

### 1. Event-Driven Architecture
All systems communicate through events, never through direct references:
- `GameStateManager.OnGameStateChanged` → UI react
- `DataManager` → Collections serialize/deserialize
- `UIBase.OnShow/OnHide` → Subclasses override

### 2. SOLID Principles
- **Single Responsibility**: one job per class
- **Open/Closed**: extend through inheritance, do not modify base classes
- **Liskov Substitution**: subclasses can replace their base classes
- **Interface Segregation**: small, focused interfaces (`IUIAnim`, `ISavableCollection`)
- **Dependency Inversion**: depend on abstractions, not on concretions

### 3. Separation of Concerns
- **DataManager**: knows NOTHING about UI or GameState
- **GameStateManager**: knows NOTHING about how UI or Data are implemented
- **UIManager**: only reacts to GameState, does NOT call DataManager directly

## Using it with Unity Game Studio

### When to use GameFoundation?

✅ **Use it when:**
- You need a non-trivial save/load system with many data types
- The game has many screens/scenes whose lifecycle must be managed
- You need a UI system with multiple layers (popup, dialog, toast)
- You want a clear architecture that is easy to test and maintain

❌ **Don't use it when:**
- It is a simple prototype with no persistence
- The game is very small (1 scene, no save/load)
- You already use another framework (Unity's Game Foundation, PlayFab)

### Integrating with Unity Game Studio

GameFoundation is designed to fit the Unity Game Studio architecture:

| Unity Game Studio | GameFoundation | Notes |
|-------------------|----------------|---------|
| `GameManager` (Engine layer) | `GameStateManager` | GameManager can use GameStateManager to manage state |
| `SceneController` | `UIManager.Scene Layer` | UIManager manages UI scenes, SceneController manages Unity scenes |
| `SaveSystem` | `DataManager` | DataManager provides the implementation of the SaveSystem interface |
| `ServiceLocator` | Registry pattern | DataManager/UIManager can register with the ServiceLocator |

## Naming conventions

When implementing GameFoundation in Unity Game Studio:

```
Assets/
├── Scripts/
│   ├── Core/                      ← Engine layer
│   │   ├── GameFoundation/
│   │   │   ├── DataManager/       ← DataManager system
│   │   │   │   ├── Core/
│   │   │   │   │   ├── SaveData.cs
│   │   │   │   │   ├── ISavableCollection.cs
│   │   │   │   │   └── DataManager.cs
│   │   │   │   └── Collections/   ← Game-specific collections
│   │   │   │       ├── PlayerInventoryCollection.cs
│   │   │   │       └── ProgressCollection.cs
│   │   │   │
│   │   │   ├── GameState/         ← GameStateManager
│   │   │   │   ├── GameState.cs
│   │   │   │   ├── GameStateManager.cs
│   │   │   │   └── GameStateListeners.cs
│   │   │   │
│   │   │   └── UI/                ← UIManager system
│   │   │       ├── Core/
│   │   │       │   ├── IUIAnim.cs
│   │   │       │   ├── UIBase.cs
│   │   │       │   ├── UISceneBase.cs
│   │   │       │   ├── UIPopupBase.cs
│   │   │       │   ├── UIDialogBase.cs
│   │   │       │   ├── UIToastBase.cs
│   │   │       │   ├── UILoadingBase.cs
│   │   │       │   └── UIManager.cs
│   │   │       └── Animations/
│   │   │           ├── UIAnim.cs
│   │   │           ├── UIAnimDO.cs (DOTween)
│   │   │           └── UIAnimator.cs
│   │   │
│   └── UI/                        ← Concrete UI implementations
│       ├── Scenes/
│       │   ├── SceneMain.cs       : UISceneBase
│       │   ├── ScenePlay.cs       : UISceneBase
│       │   └── SceneResult.cs     : UISceneBase
│       ├── Popups/
│       │   ├── PopupSettings.cs   : UIPopupBase
│       │   └── PopupShop.cs       : UIPopupBase
│       └── Dialogs/
│           └── DialogConfirm.cs   : UIDialogBase
│
└── Data/                          ← ScriptableObjects
    ├── GameConfig.asset           ← GameConfig instance
    └── Collections/
```

## Best Practices

### DataManager
- ✅ Each collection defines its own `SaveData` class
- ✅ Implement `ISavableCollection` interface
- ✅ Register collections through the Inspector list (no hardcoding)
- ✅ Use `BinaryFormatter` for polymorphic data
- ❌ Do NOT serialize Unity objects (GameObject, Component)
- ❌ Do NOT store references between collections

### GameStateManager
- ✅ Transition states qua `GameStateManager.Play()`, `Ready()`, etc.
- ✅ Listen to the `OnGameStateChanged` event
- ✅ Pass data through the `object data` parameter when context is needed
- ❌ Do NOT set `CurrentState` directly
- ❌ Do NOT skip states (follow the flow: Init → Ready → Play)

### UIManager
- ✅ Scene UIs inherit `UISceneBase` — only UIManager calls Show/Hide
- ✅ Popups inherit `UIPopupBase` — static `Show()` can be called from anywhere
- ✅ Implement `IUIAnim` for custom animations
- ✅ Override `OnShow(object data)` / `OnHide()` for logic
- ❌ Do NOT call `SceneMain.Show()` directly — use `GameStateManager.Main()`
- ❌ Do NOT nest scenes inside scenes

## Detailed references

- [Assembly Architecture](assembly-architecture.md) — assembly layers, the Manager contract (tier/priority), boot flow, EventSystem AOT constraints, logging conventions. **Read this before adding a new system.**
- [DataManager Architecture](datamanager-architecture.md) — Save/load system implementation
- [GameState Architecture](gamestate-architecture.md) — state machine with GameplayController
- [GameState Simplified](gamestate-simplified.md) — GameStateManager only (simpler)
- [UIManager Architecture](uimanager-architecture.md) — layered UI system built on SOLID

## Contact & support

This documentation was extracted from an internal production project. For clarification on a specific implementation detail, refer to the GameFoundation source code.

---

**Version:** 1.0  
**Last Updated:** April 14, 2026  
**Maintained by:** Unity Game Studio Team
