Zen Game Foundation - UIManager Architecture (SOLID)

## Table of contents

1. [Overview & SOLID principles](#1-overview--solid-principles)
2. [Class Hierarchy](#2-class-hierarchy)
3. [IUIAnim — Animation Interface](#3-iuianim--animation-interface)
4. [UIBase — Abstract Base Class](#4-uibase--abstract-base-class)
5. [Scene Layer (UISceneBase)](#5-scene-layer-uiscenebase)
6. [Popup Layer (UIPopupBase)](#6-popup-layer-uipopupbase)
7. [Dialog Layer (UIDialogBase)](#7-dialog-layer-uidialogbase)
8. [Toast Layer (UIToastBase)](#8-toast-layer-uitoastbase)
9. [Loading Layer (UILoadingBase)](#9-loading-layer-uiloadingbase)
10. [UIManager — Orchestrator](#10-uimanager--orchestrator)
11. [Integration with GameStateManager](#11-integration-with-gamestatemanager)
12. [Overall architecture diagram](#12-overall-architecture-diagram)
13. [Lifecycle & Rendering Order](#13-lifecycle--rendering-order)
14. [Design rules (SOLID checklist)](#14-design-rules-solid-checklist)

---

## 1. Overview & SOLID principles

UIManager is the system that manages the entire user interface, organized into **5 stacked layers** with a fixed render order. The architecture applies **SOLID** so it is easy to extend, easy to test and reusable for any game genre.

### SOLID in UIManager

| Principle | How it applies |
|------------|---------|
| **S** — Single Responsibility | One job per class: `UIBase` owns the lifecycle, `IUIAnim` owns animation, `UIManager` owns coordination, and each layer base owns that layer's display policy |
| **O** — Open/Closed | `UIBase` is an abstract class open for extension, closed for modification. A new layer = a new class inheriting `UIBase`, with no change to UIManager logic |
| **L** — Liskov Substitution | Every class inheriting `UIBase` works wherever a `UIBase` is expected. `SceneMain : UISceneBase` can replace `UISceneBase` without breaking UIManager |
| **I** — Interface Segregation | `IUIAnim` only has `Show`/`Hide`/`Status` — a small, focused interface. UI elements are not forced to implement animation when they don't need it (nullable) |
| **D** — Dependency Inversion | UIManager works with `UIBase`/`UISceneBase`/`UIPopupBase` and never knows concrete classes. `UIBase` discovers `IUIAnim` through `GetComponent` — no hard field dependency |

### Main components

| Component | Role |
|------------|---------|
| `IUIAnim` (interface) | Abstraction for show/hide animation — any implementation works (DOTween, Animator, custom) |
| `UIBase` (abstract MonoBehaviour) | Base class for **every** UI element — lifecycle, animation delegation, visibility state |
| `UISceneBase : UIBase` | Base for the Scene Layer — public Show/Hide calls are not allowed, only UIManager controls it |
| `UIPopupBase : UIBase` | Base for Popup Layer — singleton, static Show/Hide, stack-able |
| `UIDialogBase : UIBase` | Base for Dialog Layer — modal, block input, queue-based |
| `UIToastBase : UIBase` | Base for Toast Layer — non-blocking, auto-hide |
| `UILoadingBase : UIBase` | Base for Loading Layer — top-most, progress tracking |
| `UIManager` (singleton) | Orchestrator — listens to GameState, coordinates the Scene Layer, manages the registry |

### Core principles

- **Layer-based rendering** — 5 layers with fixed sort orders; a higher layer always covers a lower one.
- **State-driven Scene** — the Scene Layer changes **only** through `GameState`; direct calls are not allowed.
- **On-demand Popup/Dialog/Toast** — the other layers can be called from anywhere in code.
- **Interface-driven animation** — `IUIAnim` lets you swap the animation engine without touching UI logic.

---

## 2. Class Hierarchy

### Inheritance diagram

```
                        ┌─────────────┐
                        │  IUIAnim    │  (interface)
                        │ Show/Hide   │
                        │ Status      │
                        └──────┬──────┘
                               │ implements
                    ┌──────────┼──────────────┐
                    │          │              │
              ┌─────┴────┐ ┌──┴───────┐ ┌────┴──────┐
              │ UIAnim   │ │UIAnimDO  │ │UIAnimator │  (concrete)
              │ (legacy) │ │(DOTween) │ │(Animator) │
              └──────────┘ └──────────┘ └───────────┘

       ┌──────────────────────────────────────────────┐
       │  UIBase (abstract MonoBehaviour)              │
       │  ┌ IUIAnim (nullable, GetComponent detect)    │
       │  ┌ UILayer layer (enum)                      │
       │  ┌ bool IsVisible                            │
       │  ├ virtual OnShow(object data) / OnHide()    │
       │  ├ Show(object data) / Hide(Action onDone)   │
       │  └ virtual OnInitialize() / OnDispose()      │
       └──────────┬───────────────────────────────────┘
                  │ inherits
        ┌─────────┼──────────┬────────────┬──────────────┐
        │         │          │            │              │
  ┌─────┴──────┐ ┌┴────────┐ ┌┴──────────┐ ┌┴──────────┐ ┌┴───────────┐
  │UISceneBase │ │UIPopup  │ │UIDialog   │ │UIToast    │ │UILoading   │
  │            │ │  Base   │ │  Base     │ │  Base     │ │  Base      │
  │ protected  │ │ static  │ │ modal     │ │ auto-hide │ │ progress   │
  │ Show/Hide  │ │ Show()  │ │ queue     │ │ stack     │ │ singleton  │
  └─────┬──────┘ └───┬─────┘ └────┬──────┘ └────┬──────┘ └─────┬──────┘
        │            │            │              │              │
   SceneMain    PopupSettings  DialogConfirm   UIToast      UILoading
   ScenePlay    PopupReward    DialogPurchase  UIFloatToast   ...
   SceneResult  PopupShop      ...             ...
   ...          ...
```

### UILayer Enum

```csharp
public enum UILayer
{
    Scene   = 0,    // Sort order 0–99
    Popup   = 1,    // Sort order 100–199
    Dialog  = 2,    // Sort order 200–299
    Toast   = 3,    // Sort order 300–399
    Loading = 4,    // Sort order 400+
}
```

### Feature comparison

| Trait | UISceneBase | UIPopupBase | UIDialogBase | UIToastBase | UILoadingBase |
|----------|-------------|-------------|--------------|-------------|---------------|
| **Trigger** | GameState only | Code / Inspector | Code / Inspector | Code | Code / Inspector |
| **Show public** | ❌ protected | ✅ static | ✅ static | ✅ static | ✅ static |
| **Block input** | No | Optional | ✅ Always | No | ✅ Always |
| **Stacking** | ❌ 1 at a time | ✅ Yes | ✅ Queue | ✅ Multiple toasts | ❌ 1 at a time |
| **Auto-hide** | No | No | No | ✅ After duration | No |
| **Pause game** | No | Optional | ✅ TimeScale = 0 | No | No |
| **IUIAnim** | Optional | Recommended | Recommended | Optional | Optional |

---

## 3. IUIAnim — Animation Interface

> **Interface Segregation (I):** `IUIAnim` only defines show/hide animation. UI elements that need no animation **don't need the component at all** — `UIBase` falls back to `SetActive`.
>
> **Loose coupling:** `UIBase` does not import or reference `IUIAnim` directly. It uses `GetComponent<IUIAnim>()` at runtime — the component opts in, nothing is forced.

### Interface Definition

```csharp
public enum UIAnimStatus
{
    Initial,  // Initialized
    Hide,     // Fully hidden
    Hiding,   // Hide animation running
    Showing,  // Show animation running
    Show,     // Fully shown
}

/// <summary>
/// Abstraction for a UI element's show/hide animation.
/// Add a component implementing this interface to the same GameObject as UIBase
/// to enable animation. No component = immediate SetActive.
/// </summary>
public interface IUIAnim
{
    UIAnimStatus Status { get; }
    bool IsAnimating { get; }

    void Show(Action onStart = null, Action onDone = null);
    void Hide(Action onDone = null);

    event Action<UIAnimStatus> OnStatusChanged;
}
```

### Concrete Implementations

```csharp
// ─── Legacy implementation (already in the project) ───
public class UIAnim : MonoBehaviour, IUIAnim
{
    public UIAnimStatus Status => status;
    public bool IsAnimating => status == UIAnimStatus.IsShowing
                            || status == UIAnimStatus.IsHiding;
    // ... implementation existing
}

// ─── DOTween implementation ───
public class UIAnimDOTween : MonoBehaviour, IUIAnim
{
    [SerializeField] float showDuration = 0.3f;
    [SerializeField] float hideDuration = 0.2f;
    [SerializeField] Ease showEase = Ease.OutBack;
    [SerializeField] Ease hideEase = Ease.InBack;
    // ... DOTween sequences
}

// ─── Animator implementation ───
public class UIAnimAnimator : MonoBehaviour, IUIAnim
{
    [SerializeField] Animator animator;
    [SerializeField] string showTrigger = "Show";
    [SerializeField] string hideTrigger = "Hide";
    // ... Animator state machine
}
```

### Choosing an `IUIAnim` implementation

| Implementation | When to use |
|----------------|-------------|
| `UIAnim` (legacy) | Old code, backward compatibility |
| `UIAnimDOTween` | Smooth animation, custom easing |
| `UIAnimAnimator` | Complex UI, animation driven by an Animator Controller |
| *(none attached)* | Show/Hide = immediate `SetActive`, no extra class needed |

---

## 4. UIBase — Abstract Base Class

> **Single Responsibility (S):** `UIBase` only owns the lifecycle (init, show, hide, dispose). Animation is the responsibility of a separate component.
>
> **Open/Closed (O):** a new UI type = a class inheriting `UIBase` + overriding the extension points. `UIBase` is never modified.
>
> **Loose coupling:** `UIBase` does not hold `IUIAnim` as a typed field. It calls `GetComponent<IUIAnim>()` in `Awake` — the component opts in. No component = immediate show/hide.

### Implementation

```csharp
public abstract class UIBase : MonoBehaviour
{
    // ═══ SERIALIZED ═══
    [Header("UIBase")]
    [SerializeField] protected UILayer layer = UILayer.Scene;

    // ═══ RUNTIME ═══
    // IUIAnim is not declared as a field type — resolved through GetComponent to avoid coupling
    private Component animComponent;  // cached reference to avoid repeated GetComponent calls
    public UILayer Layer => layer;
    public bool IsVisible { get; protected set; }

    // ─── Lifecycle ───
    protected virtual void Awake()
    {
        // Discover IUIAnim if one is attached to the GameObject — optional
        animComponent = GetComponent(typeof(IUIAnim)) as Component;
        OnInitialize();
    }

    protected virtual void OnDestroy() => OnDispose();

    // ─── Template Method Pattern ───
    public virtual void Show(object data = null)
    {
        if (IsVisible) return;
        IsVisible = true;
        gameObject.SetActive(true);

        var anim = animComponent as IUIAnim;
        if (anim != null)
            anim.Show(() => OnShowStart(data), () => OnShowDone(data));
        else
        {
            // No IUIAnim component → show immediately
            OnShowStart(data);
            OnShowDone(data);
        }
    }

    public virtual void Hide(Action onDone = null)
    {
        if (!IsVisible) { onDone?.Invoke(); return; }
        IsVisible = false;

        var anim = animComponent as IUIAnim;
        if (anim != null)
            anim.Hide(() => { OnHide(); gameObject.SetActive(false); onDone?.Invoke(); });
        else
        {
            // No IUIAnim component → hide immediately
            OnHide();
            gameObject.SetActive(false);
            onDone?.Invoke();
        }
    }

    // ─── Extension Points (override in subclass) ───
    protected virtual void OnInitialize() { }
    protected virtual void OnDispose() { }
    protected virtual void OnShowStart(object data) { }
    protected virtual void OnShowDone(object data) { }
    protected virtual void OnHide() { }
}
```

### Usage rules

| Situation | What to do |
|------------|----------|
| Need animation | Attach `UIAnim` / `UIAnimDOTween` / `UIAnimAnimator` to the same GameObject |
| No animation needed | Leave it empty — `UIBase` uses `SetActive` immediately |
| Change animation engine | Swap the component on the GameObject, no code changes |
| Temporarily disable animation | Disable the `IUIAnim` component — `GetComponent` returns null |

### Design patterns explained

| Pattern | How it applies |
|---------|---------|
| **Template Method** | `Show()` / `Hide()` control the flow (check state → activate → animate → callback). Subclasses override `OnShowStart`/`OnShowDone`/`OnHide` for custom logic. |
| **Component** (Unity) | Animation is an independent component that opts in through `GetComponent`. UIBase never needs to know the concrete type. |
| **Null Object** | With no `IUIAnim` component, UIBase falls back to `SetActive` — no crash, no scattered null checks. |

---

## 5. Scene Layer (UISceneBase)

> **The most important rule:** the Scene Layer **depends entirely on GameState**. `Show()` / `Hide()` are inherited from `UIBase` but **sealed** — only `UIManager` calls them internally through `Activate`/`Deactivate`. Outside code that wants to change the Scene UI must go through `GameStateManager`.

### UISceneBase

```csharp
/// <summary>
/// Base for every Scene UI. Show/Hide are sealed and not exposed publicly.
/// Only UIManager may call them, through Activate/Deactivate.
/// 
/// SOLID:
/// - S: Only manages the lifecycle of one scene screen
/// - O: Extend by overriding OnShowStart/OnHide, never by modifying UISceneBase
/// - L: SceneMain, ScenePlay, SceneResult all work wherever a UISceneBase is expected
/// </summary>
public abstract class UISceneBase : UIBase
{
    public sealed override void Show(object data = null) => base.Show(data);
    public sealed override void Hide(Action onDone = null) => base.Hide(onDone);

    // ─── UIManager calls in through here ───
    internal void Activate(object data = null) => Show(data);
    internal void Deactivate(Action onDone = null) => Hide(onDone);
}
```

### Mapping GameState → Scene UI

| GameState | Scene UI | Description |
|-----------|----------|-------|
| `None` | (no UI) | App not initialized |
| `Init` | `SceneLoading` | Initializing the level |
| `Main` | `SceneMain` | Main screen / Lobby / Menu |
| `Ready` | `SceneReady` | Countdown, instructions before playing |
| `Play` | `ScenePlay` (HUD) | Gameplay UI: HP, score, minimap... |
| `WaitComplete` | `ScenePlay` (frozen) | Keep the HUD, stop input |
| `WaitGameOver` | `ScenePlay` (frozen) | Keep the HUD, stop input |
| `Complete` | `SceneResult` | Win result screen |
| `GameOver` | `SceneResult` | Lose result screen |
| `Revice` | `SceneRevice` | Revive / continue UI |
| `Restart` | transition → `Init` | Quick transition |
| `Next` | transition → `Init` | Move to the next level |
| `Other` | `SceneLoading` | Loading new content |

### Concrete class example

```csharp
public class SceneMain : UISceneBase
{
    [SerializeField] Button playButton;
    [SerializeField] Button settingsButton;

    protected override void OnInitialize()
    {
        playButton.onClick.AddListener(() => GameStateManager.Init());
        settingsButton.onClick.AddListener(() => PopupSettings.Show());
    }

    protected override void OnShowDone(object data)
    {
        // Refresh the UI data when the scene is shown
    }
}

public class ScenePlay : UISceneBase
{
    [SerializeField] Text scoreText;
    [SerializeField] Slider hpBar;

    protected override void OnShowStart(object data)
    {
        scoreText.text = "0";
        hpBar.value = 1f;
    }

    protected override void OnHide()
    {
        // Cleanup gameplay HUD state
    }
}
```

### Flow: `GameStateManager.Main()` → SceneMain

```
1. Code calls:        GameStateManager.Main()
2. GameStateManager:   CurrentState = Main
                       Fire OnGameStateChanged(Main, lastState, null)
3. UIManager receives the event:
   a) currentScene.Deactivate()    → ScenePlay.Hide() with IUIAnim
   b) CloseAllPopups()             → Hide every popup
   c) sceneMain.Activate(data)     → SceneMain.Show() with IUIAnim
4. Other subscribers:
   - GameManager    → Load main menu scene
   - DataManager    → Save data
   - AudioManager   → Switch the music
```

---

## 6. Popup Layer (UIPopupBase)

> Popups show extra content **on top of** the Scene Layer. They can be called directly through a static API.

### UIPopupBase

```csharp
/// <summary>
/// Base for every Popup. Generic Singleton + static Show/Hide.
/// 
/// SOLID:
/// - S: Manages one popup — show/hide + pause logic
/// - O: Override OnShowStart/OnHide for custom behavior
/// - L: Every PopupXxx : UIPopupBase works where a UIPopupBase is expected
/// - D: Depends on IUIAnim, not on a concrete animation
/// </summary>
public abstract class UIPopupBase<T> : UIBase where T : UIPopupBase<T>
{
    [Header("Popup Settings")]
    [SerializeField] protected bool pauseOnShow = false;
    [SerializeField] protected GameObject blockInputOverlay = null;

    protected static T instance;

    protected override void Awake()
    {
        base.Awake();
        instance = this as T;
        layer = UILayer.Popup;
    }

    // ─── Public Static API ───
    public static new void Show(object data = null) => instance?.ShowInternal(data);
    public static new void Hide(Action onDone = null) => instance?.HideInternal(onDone);
    public static bool IsShowing => instance != null && instance.IsVisible;

    private void ShowInternal(object data)
    {
        if (blockInputOverlay) blockInputOverlay.SetActive(true);
        if (pauseOnShow) Time.timeScale = 0f;
        UIManager.RegisterPopup(this);
        base.Show(data);
    }

    private void HideInternal(Action onDone)
    {
        base.Hide(() =>
        {
            if (blockInputOverlay) blockInputOverlay.SetActive(false);
            if (pauseOnShow) Time.timeScale = 1f;
            UIManager.UnregisterPopup(this);
            onDone?.Invoke();
        });
    }

    protected override void OnDispose()
    {
        if (instance == this as T) instance = null;
    }
}
```

### Concrete class example

```csharp
public class PopupSettings : UIPopupBase<PopupSettings>
{
    [SerializeField] Slider musicSlider;
    [SerializeField] Slider sfxSlider;

    protected override void OnShowStart(object data)
    {
        musicSlider.value = AudioManager.MusicVolume;
        sfxSlider.value = AudioManager.SFXVolume;
    }

    public void OnMusicChanged(float value) => AudioManager.MusicVolume = value;
    public void OnSFXChanged(float value) => AudioManager.SFXVolume = value;
}

// Usage:
PopupSettings.Show();
PopupSettings.Hide();
```

### Traits

- **Stackable** — several popups can be open at once, with increasing sort order.
- **Independent of GameState** — call `Show()` at any time.
- **Optional pause** — `pauseOnShow = true` automatically sets `Time.timeScale = 0`.
- **Self-registering** — `UIManager.RegisterPopup` / `UnregisterPopup` so UIManager knows what to close on a scene change.

---

## 7. Dialog Layer (UIDialogBase)

> A Dialog is a **confirmation box**. It always blocks input and requires a response before continuing. Queue-based.

### UIDialogBase

```csharp
/// <summary>
/// Base for every Dialog. Modal, blocks input, queue-based.
///
/// SOLID:
/// - S: Manages one dialog — content + user response
/// - I: IUIAnim is nullable — simple dialogs need no animation
/// </summary>
public abstract class UIDialogBase<T> : UIBase where T : UIDialogBase<T>
{
    [Header("Dialog")]
    [SerializeField] protected GameObject modalOverlay = null;

    protected static T instance;
    private static readonly Queue<Action> dialogQueue = new Queue<Action>();
    private static bool isShowingDialog = false;

    protected Action onConfirmCallback;
    protected Action onCancelCallback;

    protected override void Awake()
    {
        base.Awake();
        instance = this as T;
        layer = UILayer.Dialog;
    }

    protected static void Enqueue(Action showAction)
    {
        dialogQueue.Enqueue(showAction);
        if (!isShowingDialog) ProcessQueue();
    }

    private static void ProcessQueue()
    {
        if (dialogQueue.Count == 0) { isShowingDialog = false; return; }
        isShowingDialog = true;
        dialogQueue.Dequeue()?.Invoke();
    }

    protected virtual void ShowDialog()
    {
        if (modalOverlay) modalOverlay.SetActive(true);
        Time.timeScale = 0f;
        base.Show();
    }

    protected virtual void CloseDialog(Action callback)
    {
        if (modalOverlay) modalOverlay.SetActive(false);
        Time.timeScale = 1f;
        base.Hide(() => { callback?.Invoke(); ProcessQueue(); });
    }

    protected override void OnDispose()
    {
        if (instance == this as T) instance = null;
    }
}
```

### Concrete class example

```csharp
public class DialogConfirm : UIDialogBase<DialogConfirm>
{
    [SerializeField] Text titleText;
    [SerializeField] Text messageText;
    [SerializeField] Button confirmButton;
    [SerializeField] Button cancelButton;

    protected override void OnInitialize()
    {
        confirmButton.onClick.AddListener(() => CloseDialog(onConfirmCallback));
        cancelButton.onClick.AddListener(() => CloseDialog(onCancelCallback));
    }

    public static void Show(string title, string message,
                            Action onConfirm = null, Action onCancel = null)
    {
        Enqueue(() =>
        {
            if (instance == null) return;
            instance.titleText.text = title;
            instance.messageText.text = message;
            instance.onConfirmCallback = onConfirm;
            instance.onCancelCallback = onCancel;
            instance.ShowDialog();
        });
    }
}

// Usage:
DialogConfirm.Show("Quit the game?", "Your progress has not been saved.",
    onConfirm: () => GameStateManager.Main(),
    onCancel: () => { /* keep playing */ });
```

### Dialog vs Popup

| | UIPopupBase | UIDialogBase |
|-|-------------|--------------|
| **Purpose** | Show content | Ask for a decision |
| **Block input** | Optional (`pauseOnShow`) | ✅ Always (`modalOverlay`) |
| **Closing** | X button, back, tap outside | Only through a button action |
| **Queue** | No (stack) | ✅ Yes (sequential) |
| **Pause** | Optional | ✅ Always `Time.timeScale = 0` |
| **Examples** | Shop, Settings, Reward | "Are you sure?", "Buy this item?" |

---

## 8. Toast Layer (UIToastBase)

> A Toast is a **small notification** that does not block input and disappears after a duration.

### UIToastBase

```csharp
/// <summary>
/// Base for every Toast notification.
///
/// SOLID:
/// - S: Only shows temporary notifications
/// - O: A new toast type = inherit UIToastBase
/// - I: IUIAnim is optional — simple toasts use SetActive
/// </summary>
public abstract class UIToastBase<T> : UIBase where T : UIToastBase<T>
{
    [Header("Toast")]
    [SerializeField] protected float defaultDuration = 3f;

    protected static T instance;
    protected Coroutine autoHideCoroutine;

    protected override void Awake()
    {
        base.Awake();
        instance = this as T;
        layer = UILayer.Toast;
    }

    protected void ShowWithAutoHide(object data, float duration)
    {
        if (autoHideCoroutine != null) StopCoroutine(autoHideCoroutine);
        base.Show(data);
        autoHideCoroutine = StartCoroutine(AutoHideAfter(duration));
    }

    private IEnumerator AutoHideAfter(float duration)
    {
        yield return new WaitForSecondsRealtime(duration);
        base.Hide();
    }

    protected override void OnDispose()
    {
        if (instance == this as T) instance = null;
    }
}
```

### Concrete class example (compatible with the old API)

```csharp
public enum ToastType { Notice, Loading, Error }

public class UIToast : UIToastBase<UIToast>
{
    [SerializeField] Image icon;
    [SerializeField] Text message;
    [SerializeField] Sprite iconNotice, iconLoading, iconError;

    public static ToastType Type { get; private set; }

    public static void ShowNotice(string msg, float duration = 3f, Sprite customIcon = null)
    {
        if (instance == null) return;
        Type = ToastType.Notice;
        instance.message.text = msg;
        instance.icon.sprite = customIcon ?? instance.iconNotice;
        instance.ShowWithAutoHide(null, duration);
    }

    public static void ShowError(string msg, float duration = 3f, Sprite customIcon = null)
    {
        if (instance == null) return;
        Type = ToastType.Error;
        instance.message.text = msg;
        instance.icon.sprite = customIcon ?? instance.iconError;
        instance.ShowWithAutoHide(null, duration);
    }

    public static void ShowLoading(string msg, float duration = 3f, Sprite customIcon = null)
    {
        if (instance == null) return;
        Type = ToastType.Loading;
        instance.message.text = msg;
        instance.icon.sprite = customIcon ?? instance.iconLoading;
        instance.ShowWithAutoHide(null, duration);
    }
}

// Usage:
UIToast.ShowNotice("Saved successfully!");
UIToast.ShowError("Connection failed.");
UIToast.ShowLoading("Loading...", 5f);
```

---

## 9. Loading Layer (UILoadingBase)

> Loading is shown **full screen** and covers every other layer. Used for scene transitions.

### UILoadingBase

```csharp
/// <summary>
/// Base for Loading screen. Top-most layer, singleton.
///
/// SOLID:
/// - S: Only shows loading progress
/// - D: Depends on IUIAnim, no hard-coded animation engine
/// </summary>
public abstract class UILoadingBase<T> : UIBase where T : UILoadingBase<T>
{
    [Header("Loading")]
    [SerializeField] protected Slider progressSlider;
    [SerializeField] protected Text statusText;

    protected static T instance;

    protected override void Awake()
    {
        base.Awake();
        instance = this as T;
        layer = UILayer.Loading;
    }

    public static void ShowLoading(float targetValue = 1f, float duration = 1f, string status = null)
    {
        if (instance == null) return;
        instance.SetupLoading(targetValue, duration, status);
        instance.Show(null);
    }

    public static void HideLoading() => instance?.Hide();

    protected abstract void SetupLoading(float targetValue, float duration, string status);

    protected override void OnDispose()
    {
        if (instance == this as T) instance = null;
    }
}
```

### Concrete class example

```csharp
public class UILoading : UILoadingBase<UILoading>
{
    [SerializeField] string[] tipTricks;
    [SerializeField] Image background;
    [SerializeField] string[] backgroundSprites;
    private static int bgIndex = 0;

    protected override void SetupLoading(float targetValue, float duration, string status)
    {
        if (progressSlider) progressSlider.value = 0;
        if (statusText) statusText.text = string.IsNullOrEmpty(status)
            ? (tipTricks.Length > 0 ? tipTricks[Random.Range(0, tipTricks.Length)] : "Loading...")
            : status;

        if (backgroundSprites != null && backgroundSprites.Length > 0)
        {
            bgIndex = bgIndex % backgroundSprites.Length;
            background.sprite = Resources.Load<Sprite>(backgroundSprites[bgIndex++]);
        }

        if (progressSlider)
            StartCoroutine(AnimateProgress(targetValue, duration));
    }

    private IEnumerator AnimateProgress(float target, float duration)
    {
        float elapsed = 0, start = progressSlider.value;
        while (elapsed < duration)
        {
            elapsed += Time.unscaledDeltaTime;
            progressSlider.value = Mathf.Lerp(start, target, elapsed / duration);
            yield return null;
        }
        progressSlider.value = target;
    }
}
```

### Loading flow during scene transitions

```
GameStateManager.Init()
       │
       ▼
UIManager → UILoading.ShowLoading(0.5f, 2f)
       │
       ▼
GameManager → LoadScene async → progress → UILoading slider
       │
       └── Load complete → UILoading.HideLoading()
                               │
                               ▼
                    GameStateManager.Ready()
```

---

## 10. UIManager — Orchestrator

> **S:** UIManager only **coordinates** — listens to GameState, switches scenes, manages the registry.
>
> **D:** UIManager works with `UISceneBase`, `UIBase` — it knows no concrete classes.

### Implementation

```csharp
public class UIManager : MonoBehaviour
{
    // ═══ SINGLETON ═══
    protected static UIManager instance;
    public static UIManager Instance => instance;

    // ═══ SCENE REGISTRY (Inspector) ═══
    [Header("Scene UI Mapping")]
    [SerializeField] UISceneBase sceneMain;
    [SerializeField] UISceneBase sceneReady;
    [SerializeField] UISceneBase scenePlay;
    [SerializeField] UISceneBase sceneResult;
    [SerializeField] UISceneBase sceneRevice;
    [SerializeField] UISceneBase sceneLoading;

    // ═══ RUNTIME ═══
    private UISceneBase currentScene;
    private readonly List<UIBase> activePopups = new List<UIBase>();

    private void Awake()
    {
        instance = this;
        GameStateManager.OnGameStateChanged += OnGameStateChanged;
    }

    private void OnDestroy()
    {
        GameStateManager.OnGameStateChanged -= OnGameStateChanged;
    }

    // ═══ GAMESTATE → SCENE LAYER ═══
    private void OnGameStateChanged(GameState current, GameState last, object data)
    {
        switch (current)
        {
            case GameState.Main:     TransitionScene(sceneMain, data); break;
            case GameState.Init:
            case GameState.Other:    TransitionScene(sceneLoading, data); break;
            case GameState.Ready:    TransitionScene(sceneReady, data); break;
            case GameState.Play:     TransitionScene(scenePlay, data); break;
            case GameState.Complete:
            case GameState.GameOver: TransitionScene(sceneResult, data); break;
            case GameState.Revice:   TransitionScene(sceneRevice, data); break;
            case GameState.Restart:
            case GameState.Next:     CloseAllPopups(); break;
        }

        if (IsSceneTransition(current, last))
            CloseAllPopups();
    }

    private void TransitionScene(UISceneBase target, object data = null)
    {
        if (currentScene == target) return;
        currentScene?.Deactivate();
        currentScene = target;
        currentScene?.Activate(data);
    }

    // ═══ POPUP MANAGEMENT ═══
    public static void RegisterPopup(UIBase popup)   => instance?.activePopups.Add(popup);
    public static void UnregisterPopup(UIBase popup)  => instance?.activePopups.Remove(popup);

    public static void CloseAllPopups()
    {
        if (instance == null) return;
        for (int i = instance.activePopups.Count - 1; i >= 0; i--)
            instance.activePopups[i]?.Hide();
        instance.activePopups.Clear();
    }

    private bool IsSceneTransition(GameState current, GameState last)
    {
        return current == GameState.Main || current == GameState.Init
            || current == GameState.Restart || current == GameState.Next
            || current == GameState.Other;
    }
}
```

---

## 11. Integration with GameStateManager

### Integration diagram (SOLID)

```
┌──────────────────────┐
│   GameStateManager   │
│   (static class)     │
└──────────┬───────────┘
           │ OnGameStateChanged
           │
    ┌──────┴──────────────────────────────────┐
    │                                         │
    ▼                                         ▼
┌──────────────────────┐            ┌──────────────────┐
│    UIManager         │            │  GameManager     │
│    (Orchestrator)    │            │  DataManager     │
│                      │            │  AudioManager    │
│  Depends on:         │            │  ...             │
│  ├ UISceneBase (abs) │            └──────────────────┘
│  ├ UIPopupBase (abs) │
│  ├ UIBase      (abs) │
│  └ IUIAnim(interface)│
│                      │
│  Does NOT know:      │
│  ├ SceneMain         │
│  ├ PopupSettings     │
│  ├ UIAnimDOTween     │
│  └ Any concrete class│
└──────────────────────┘
```

### Layer × GameState interaction table

| GameState | Scene Layer | Popup Layer | Dialog Layer | Toast Layer | Loading Layer |
|-----------|-------------|-------------|--------------|-------------|---------------|
| `None` | — | — | — | — | — |
| `Init` | SceneLoading | Force close all | — | Unchanged | Show |
| `Main` | **SceneMain** | Force close all | — | Unchanged | Hide |
| `Ready` | SceneReady | Allowed | Allowed | Unchanged | Hide |
| `Play` | **ScenePlay** | Allowed | Allowed | Unchanged | Hide |
| `WaitComplete` | ScenePlay (freeze) | Block new | — | Unchanged | — |
| `WaitGameOver` | ScenePlay (freeze) | Block new | — | Unchanged | — |
| `Complete` | **SceneResult** | Allowed | Allowed | Unchanged | — |
| `GameOver` | **SceneResult** | Allowed | Allowed | Unchanged | — |
| `Revice` | SceneRevice | Block new | — | Unchanged | — |
| `Restart` | transition | Force close all | Force close | — | Show |
| `Next` | transition | Force close all | Force close | — | Show |
| `Other` | SceneLoading | Force close all | — | Unchanged | Show |

---

## 12. Overall architecture diagram

```
                         ┌─────────────────────────┐
                         │    GameStateManager      │
                         │    (static, event hub)   │
                         └────────────┬────────────┘
                                      │
                          OnGameStateChanged
                                      │
              ┌───────────────────────┼───────────────────────┐
              │                       │                       │
              ▼                       ▼                       ▼
    ┌─────────────────┐    ┌──────────────────┐    ┌──────────────────┐
    │    UIManager     │    │   GameManager    │    │   Other Systems  │
    │                  │    │                  │    │   (Audio, Data,  │
    │  ┌────────────┐  │    │  Scene loading   │    │    Camera...)    │
    │  │UISceneBase │◄─── GameState ONLY      │    └──────────────────┘
    │  │ (sort: 0+) │  │    │  Init game       │
    │  └────────────┘  │    └──────────────────┘
    │                  │
    │  ┌────────────┐  │     ┌──────────┐
    │  │UIPopupBase │◄────── │ IUIAnim  │ (interface)
    │  │(sort:100+) │  │     │          │
    │  └────────────┘  │     │ ┌────────┴───────────┐
    │                  │     │ │ UIAnim (legacy)     │
    │  ┌────────────┐  │     │ │ UIAnimDOTween       │
    │  │UIDialogBase│  │     │ │ UIAnimAnimator      │
    │  │(sort:200+) │  │     │ │ (no comp)=SetActive │
    │  └────────────┘  │     │ └────────────────────┘
    │                  │     │
    │  ┌────────────┐  │     │ Attach to the same GameObject
    │  │UIToastBase │  │     │ UIBase calls GetComponent
    │  │(sort:300+) │  │     └──────────┘
    │  └────────────┘  │
    │                  │
    │  ┌────────────┐  │
    │  │UILoadingBas│  │
    │  │(sort:400+) │  │
    │  └────────────┘  │
    └─────────────────┘

    ┌─────────────────────── Class Hierarchy ──────────────────┐
    │                                                          │
    │  UIBase (abstract)                                       │
    │  ├── UISceneBase (sealed Show/Hide, internal Activate)   │
    │  │   ├── SceneMain                                       │
    │  │   ├── ScenePlay                                       │
    │  │   ├── SceneResult                                     │
    │  │   └── ...                                             │
    │  ├── UIPopupBase<T> (static Show/Hide, singleton)        │
    │  │   ├── PopupSettings                                   │
    │  │   ├── PopupReward                                     │
    │  │   └── ...                                             │
    │  ├── UIDialogBase<T> (modal, queue-based)                │
    │  │   ├── DialogConfirm                                   │
    │  │   └── ...                                             │
    │  ├── UIToastBase<T> (auto-hide, non-blocking)            │
    │  │   ├── UIToast                                         │
    │  │   ├── UIFloatToast                                    │
    │  │   └── ...                                             │
    │  └── UILoadingBase<T> (progress, top-most)               │
    │      └── UILoading                                       │
    └──────────────────────────────────────────────────────────┘
```

---

## 13. Lifecycle & Rendering Order

### Canvas Sort Order

| Layer | Sort Order Range | Base Class | Meaning |
|-------|-----------------|------------|---------|
| Scene | 0 – 99 | `UISceneBase` | The foundation, always rendered first |
| Popup | 100 – 199 | `UIPopupBase<T>` | Popups stack on the scene, +1 per popup |
| Dialog | 200 – 299 | `UIDialogBase<T>` | Dialogs are always above popups |
| Toast | 300 – 399 | `UIToastBase<T>` | Toasts are shown above dialogs |
| Loading | 400+ | `UILoadingBase<T>` | Loading covers everything |

### Sample lifecycle: entering the game from the Main Menu

```
Time ───────────────────────────────────────────────────────►

[Main]                [Init]           [Ready]        [Play]
   │                    │                 │              │
   ▼                    ▼                 ▼              ▼

Scene:  SceneMain ──► (hide) ─────────► SceneReady ──► ScenePlay
Popup:  PopupStage     (force close)     —              —
Loading:  —            Show ──────────► Hide            —
Toast:    —              —               —             (available)
```

### Sample lifecycle: completing a level

```
[Play]          [WaitComplete]       [Complete]
  │                  │                   │
  ▼                  ▼                   ▼

Scene:  ScenePlay   ScenePlay(frozen)   SceneResult
Popup:    —         (block new)         PopupReward → (available)
Dialog:   —           —                 (available)
Toast:  (active)    (keep)              (keep)
```

---

## 14. Design rules (SOLID checklist)

### DO ✅

1. **Inherit the right base class** — Scene → `UISceneBase`, Popup → `UIPopupBase<T>`, Dialog → `UIDialogBase<T>`, Toast → `UIToastBase<T>`, Loading → `UILoadingBase<T>`.
2. **Override the extension points** — `OnInitialize()`, `OnShowStart()`, `OnShowDone()`, `OnHide()`, `OnDispose()`. Don't override `Awake/OnDestroy` directly (call `base.Awake()` if you must).
3. **Attach an `IUIAnim` component to the same GameObject** — pick `UIAnim`, `UIAnimDOTween` or `UIAnimAnimator` as needed. Leave it empty if no animation is needed.
4. **Scene UI always goes through GameState** — want to show SceneMain? Call `GameStateManager.Main()`.
5. **Toasts for light feedback** — small, self-hiding notifications that need no action.
6. **Dialogs for important decisions** — block input, require confirm/cancel.
7. **Popups/Dialogs use a generic singleton** — `UIPopupBase<T>` manages its own instance.

### DON'T ❌

1. **Don't call `SceneMain.Show()` directly** — the `sealed override` prevents it; go through `GameStateManager`.
2. **Don't depend on the concrete `UIAnim`** — use the `IUIAnim` interface. To change animation engine, just swap the component.
3. **Don't put UI logic in `UIManager`** — UIManager only coordinates. Specific logic belongs in each layer base / concrete class.
4. **Don't open Popups during WaitComplete/WaitGameOver** — the game is processing the result.
5. **Don't use a Dialog for a simple notification** — use a Toast instead.
6. **Don't set `Time.timeScale` from many places** — only `UIDialogBase` and `UIPopupBase` (with `pauseOnShow = true`) manage it.
7. **Don't create base classes beyond the 5 layers** — for a new UI, decide which layer it belongs to and inherit that base.

### SOLID checklist for a new class

```
When creating a new UI class:

1. [S] Does this class do only one thing?
   └── If it has both animation + data logic → move IUIAnim into its own component

2. [O] Do you need to modify a base class?
   └── If yes → wrong direction; override an extension point instead of editing the base

3. [L] Can it replace its base class everywhere?
   └── PopupShop must work wherever a UIPopupBase<PopupShop> is expected

4. [I] Is it forced to implement methods it doesn't need?
   └── IUIAnim has only 3 members → OK. If an interface has > 5 members → split it

5. [D] Does it depend on abstractions or concretions?
   └── Use IUIAnim, UIBase, UISceneBase — not UIAnim or SceneMain directly
```

### Choosing the right layer

```
Need to show UI?
    │
    ├── Depends on the game state? ──► UISceneBase
    │   (main menu, HUD, result...)
    │
    ├── Content to look at? ──► UIPopupBase<T>
    │   (shop, settings, reward...)
    │
    ├── Player must decide? ──► UIDialogBase<T>
    │   (confirm, buy, quit...)
    │
    ├── Small, self-hiding notice? ──► UIToastBase<T>
    │   (save OK, error, bonus...)
    │
    └── Cover everything while loading? ──► UILoadingBase<T>
        (scene transition, download...)
```
