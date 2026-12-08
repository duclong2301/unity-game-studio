# DataManager Collection System  Implementation Blueprint

> **Version:** 3.0  
> **Target:** Unity projects that need a flexible save/load system for many data collections
> **Goal:** DataManager only manages `UserData` + `GameConfig`. Every other data collection registers through an Inspector list and can be added/removed without code changes.
> **Serialization:** Binary (`BinaryFormatter`) — polymorphic, no JSON, no `[SerializeReference]`

---

## FILE STRUCTURE

```
Assets/Foundation/DataManager/
├── Core/
│   ├── SaveData.cs                    // Abstract base class
│   ├── ISavableCollection.cs          // Interface for collections
│   ├── CollectionDataSave.cs          // Save wrapper + entry classes
│   ├── GameData.cs                    // Main save data container
│   ├── GameConfig.cs                  // Game configuration
│   └── UserData.cs                    // User profile data
├── Manager/
│   └── DataManager.cs                 // Singleton manager
├── Editor/
│   └── DataManagerEditor.cs           // Custom Inspector (optional)
└── Demo/
    ├── Collections/
    │   ├── AchievementTrackerCollection.cs
    │   ├── PlayerInventoryCollection.cs
    │   ├── StageProgressCollection.cs
    │   ├── ShopCollection.cs
    │   └── SettingsDataCollection.cs
    ├── Items/
    │   ├── AchievementData.cs
    │   ├── InventoryItemData.cs
    │   ├── StageData.cs
    │   ├── ShopItemData.cs
    │   └── SettingsEntryData.cs
    └── Tests/
        ├── ComprehensiveDataManagerTest.cs
        ├── SaveLoadTestRunner.cs
        └── PersistenceTestRunner.cs
```

---

## TABLE OF CONTENTS

1. [Architecture](#1-architecture)
2. [Infrastructure files](#2-infrastructure-files)
3. [GameData](#3-gamedata)
4. [DataManager](#4-datamanager)
5. [Implement ISavableCollection](#5-implement-isavablecollection)
6. [Adding a new collection](#6-adding-a-new-collection)
7. [Implementation order](#7-implementation-order)
8. [DataManagerEditor](#8-datamanagereditor-optional-enhancement)
9. [Demo Collections](#9-demo-collections)
10. [Best Practices](#10-best-practices)
11. [Troubleshooting](#11-troubleshooting)
12. [Summary](#12-summary)

---

## 1. Architecture

### Principles

- DataManager only knows about: `UserData` + `GameConfig`
- Every data collection registers through a `List<DataCollectionEntry>` in the Inspector
- `GameData` holds the core data + a `List<CollectionDataSave>` (key + typed `SaveData` object)
- Each collection defines its own concrete `XxxSave : SaveData` + implements `ISavableCollection`
- `BinaryFormatter` serializes the whole object graph → stores type info in the binary stream, so polymorphism is native
- **No** JSON string wrapper needed, **no** `[SerializeReference]` needed

### Diagram

```
DataManager (MonoBehaviour Singleton)
 ├─ GameConfig               Fixed
 ├─ UserData                 Fixed
 └─ List<DataCollectionEntry>   Inspector, add/remove freely
      key:"xxx"  SO_A (ISavableCollection)
      key:"yyy"  SO_B (ISavableCollection)
      key:"zzz"  SO_C (ISavableCollection)
            
        Save()/Load()
            
GameData [Serializable]  .bin file
 GameConfig
 UserData
 List<CollectionDataSave>
      { key:"xxx", data: MyASave { items:[...] } }    typed object
      { key:"yyy", data: MyBSave { items:[...] } }
      { key:"zzz", data: MyCSave { count:5, ... } }
```

### Comparison with the JSON approach

| | JSON (`JsonUtility`) | Binary (`BinaryFormatter`) |
|---|---|---|
| **Polymorphism** | No — needs a wrapper string | Yes — type info in the binary stream |
| **Type safety** | No | Yes — `is` pattern cast |
| **Boilerplate** | Wrapper class in every method | Only define `XxxSave : SaveData` |
| **File readable** | Yes (easy to debug) | No |
| **File size** | Larger | Smaller |
| **Rename class** | Safe | ⚠️ Renaming `XxxSave` → old saves are lost |

---

## 2. Infrastructure files

### 2.1 `SaveData.cs`

**Location:** `Assets/Foundation/DataManager/Core/SaveData.cs`

```csharp
using System;

/// <summary>
/// Abstract base class for all collection save data.
/// Each collection defines its own concrete subclass.
/// BinaryFormatter serializes/deserializes the correct concrete type — no [SerializeReference] needed.
/// </summary>
[Serializable]
public abstract class SaveData { }
```

### 2.2 `ISavableCollection.cs`

**Location:** `Assets/Foundation/DataManager/Core/ISavableCollection.cs`

```csharp
/// <summary>
/// Interface for ScriptableObject collections that can be saved/loaded through DataManager.
/// ExportSaveData() returns a typed SaveData object — BinaryFormatter handles the binary side.
/// </summary>
public interface ISavableCollection
{
    string CollectionKey { get; }
    SaveData ExportSaveData();
    void ImportSaveData(SaveData data);
    void UnlockAll();
    void ResetData();
}
```

### 2.3 `CollectionDataSave.cs`

**Location:** `Assets/Foundation/DataManager/Core/CollectionDataSave.cs`

```csharp
using System;
using UnityEngine;

[Serializable]
public class CollectionDataSave
{
    public string key;
    public SaveData data;  // BinaryFormatter keeps type info — automatic polymorphism
}

[Serializable]
public class DataCollectionEntry
{
    [Tooltip("Unique key, must match ISavableCollection.CollectionKey")]
    public string key;

    [Tooltip("ScriptableObject source — must implement ISavableCollection")]
    public ScriptableObject source;

    [NonSerialized] public ScriptableObject runtimeInstance;

    public ISavableCollection Savable => runtimeInstance as ISavableCollection;
}
```

---

## 3. GameData

**Location:** `Assets/Foundation/DataManager/Core/GameData.cs`

```csharp
using System;
using System.Collections.Generic;

[Serializable]
public class GameData
{
    public GameConfig gameConfig = new GameConfig();
    public UserData userData = new UserData { name = "YOU" };
    public List<CollectionDataSave> collections = new List<CollectionDataSave>();

    public GameData Clone() => new GameData
    {
        gameConfig = new GameConfig
        {
            bundleVersion            = gameConfig.bundleVersion,
            forceVersion             = gameConfig.forceVersion,
            inAppUpdate             = gameConfig.inAppUpdate,
            FTUE_Play               = gameConfig.FTUE_Play,
            FTUE_Data               = gameConfig.FTUE_Data,
            timePlayToShowAd       = gameConfig.timePlayToShowAd,
            timePlayToShowAdReduce= gameConfig.timePlayToShowAdReduce,
            timeToWaitOpenAd       = gameConfig.timeToWaitOpenAd,
            timePlayToShowOpenAd   = gameConfig.timePlayToShowOpenAd,
            adShowFromLevel        = gameConfig.adShowFromLevel,
            adInterOnStart         = gameConfig.adInterOnStart,
            adInterOnComplete      = gameConfig.adInterOnComplete,
            adShowInterFTUE         = gameConfig.adShowInterFTUE,
            adUseBackup             = gameConfig.adUseBackup,
            adUseBackupRewardInter  = gameConfig.adUseBackupRewardInter,
            adUseBackupBannerInter = gameConfig.adUseBackupBannerInter,
            adUseOpenBackup         = gameConfig.adUseOpenBackup,
            adUseNative             = gameConfig.adUseNative,
            adUseNativeClickReLoad= gameConfig.adUseNativeClickReLoad,
            adUseNativeTimeReLoad = gameConfig.adUseNativeTimeReLoad,
            adUseInPlay             = gameConfig.adUseInPlay,
            forceInterToReward      = gameConfig.forceInterToReward,
            rewardLevel            = gameConfig.rewardLevel,
            rewardByAd             = gameConfig.rewardByAd,
            rewardLevelScale       = gameConfig.rewardLevelScale,
            reviceCountDown        = gameConfig.reviceCountDown,
            reviceCountMax         = gameConfig.reviceCountMax,
            reviceNoThankCountDown = gameConfig.reviceNoThankCountDown,
        },
        userData = new UserData
        {
            name                 = userData.name,
            totalScore           = userData.totalScore,
            playCount            = userData.playCount,
            lastPlayedTimestamp  = userData.lastPlayedTimestamp,
        },
        // collections are not copied from the inspector defaults — they always start empty
        collections = new List<CollectionDataSave>(),
    };

    public CollectionDataSave GetCollection(string key)
        => collections.Find(c => c.key == key);

    public void SetCollection(string key, SaveData data)
    {
        var existing = collections.Find(c => c.key == key);
        if (existing != null)
            existing.data = data;
        else
            collections.Add(new CollectionDataSave { key = key, data = data });
    }
}
```

### GameConfig & UserData

**GameConfig** (`Assets/Foundation/DataManager/Core/GameConfig.cs`):
```csharp
using System;
using UnityEngine;

[Serializable]
public class GameConfig
{
    public string bundleVersion = "1.0.0";
    public string forceVersion = "0.0.0";
    public bool inAppUpdate = true;
    public bool FTUE_Play = true;
    public string FTUE_Data = "";

    [Header("ADS Time Config")]
    public float timePlayToShowAd = 15f;
    public float timePlayToShowAdReduce = 15f;
    public float timeToWaitOpenAd = 8.6f;
    public float timePlayToShowOpenAd = 8.6f;
    public int adShowFromLevel;
    public bool adInterOnStart = true;
    public bool adInterOnComplete = true;
    public int adShowInterFTUE = 1;
    public bool adUseBackup;
    public bool adUseBackupRewardInter;
    public bool adUseBackupBannerInter;
    public bool adUseOpenBackup;
    public bool adUseNative;
    public bool adUseNativeClickReLoad = true;
    public float adUseNativeTimeReLoad = 15f;
    public bool adUseInPlay;
    public bool forceInterToReward;
    public int rewardLevel = 50;
    public int rewardByAd = 500;
    public float rewardLevelScale = 0.05f;
    public int reviceCountDown = 5;
    public int reviceCountMax = 3;
    public int reviceNoThankCountDown = 2;
}
```

**UserData** (`Assets/Foundation/DataManager/Core/UserData.cs`):
```csharp
using System;

[Serializable]
public class UserData
{
    public string name = "YOU";
    public int totalScore = 0;
    public int playCount = 0;
    public long lastPlayedTimestamp = 0L;
}
```

> **Note:** `GameConfig` and `UserData` must be `[Serializable]` so `BinaryFormatter` can serialize them.

---

## 4. DataManager

**Location:** `Assets/Foundation/DataManager/Manager/DataManager.cs`

```csharp
using System;
using System.Collections;
using System.Collections.Generic;
using System.IO;
using System.Runtime.Serialization.Formatters.Binary;
using UnityEngine;
using UnityEngine.Events;

#pragma warning disable SYSLIB0011

public class DataManager : MonoBehaviour
{
    protected static DataManager instance;
    public static bool IsLoaded = false;

    public delegate void LoadedDelegate();
    public static event LoadedDelegate OnLoaded;
    [SerializeField] protected UnityEvent onLoadCompleted;

    [SerializeField] protected GameData gameData = new GameData();
    public static GameData GameData;
    public static GameConfig GameConfig;
    public static UserData UserData;

    [Header("Data Collections")]
    [SerializeField]
    protected List<DataCollectionEntry> dataCollections = new List<DataCollectionEntry>();

    protected virtual void Awake()
    {
        if (instance == null)
        {
            instance = this;
            DontDestroyOnLoad(gameObject);
        }
        else
        {
            Destroy(gameObject);
        }
    }

    protected virtual void Start()
    {
        if (!IsLoaded)
            StartCoroutine(IELoad());
    }

    public static T GetCollection<T>(string key) where T : ScriptableObject
    {
        if (instance == null) return null;
        var entry = instance.dataCollections.Find(e => e.key == key);
        return entry?.runtimeInstance as T;
    }

    private static string SavePath => Path.Combine(Application.persistentDataPath, "savedata.bin");

    private static void WriteSave(GameData data)
    {
        var formatter = new BinaryFormatter();
        using var stream = new FileStream(SavePath, FileMode.Create);
        formatter.Serialize(stream, data);
        Debug.Log($"[DataManager] Saved to {SavePath}");
    }

    private static GameData ReadSave()
    {
        if (!File.Exists(SavePath)) return null;
        try
        {
            var formatter = new BinaryFormatter();
            using var stream = new FileStream(SavePath, FileMode.Open);
            return formatter.Deserialize(stream) as GameData;
        }
        catch (Exception ex)
        {
            Debug.LogWarning($"[DataManager] Save file corrupted. Starting fresh.\\n{ex.Message}");
            return null;
        }
    }

    public static void Load()
    {
        if (instance != null)
            instance.StartCoroutine(instance.IELoad());
        else
            Debug.LogError("[DataManager] No instance found to load data.");
    }

    protected IEnumerator IELoad()
    {
        if (IsLoaded)
        {
            OnLoaded?.Invoke();
            onLoadCompleted?.Invoke();
            yield break;
        }

        GameData = gameData.Clone();
        GameConfig = GameData.gameConfig;
        UserData = GameData.userData;

        foreach (var entry in dataCollections)
        {
            if (entry.source != null)
                entry.runtimeInstance = Instantiate(entry.source);
        }

        var saveData = ReadSave();
        if (saveData != null)
        {
            GameData = saveData;
            GameConfig = GameData.gameConfig;
            UserData = GameData.userData;

            foreach (var entry in dataCollections)
            {
                if (entry.Savable == null) continue;
                var saved = GameData.GetCollection(entry.key);
                if (saved?.data != null)
                    entry.Savable.ImportSaveData(saved.data);
            }
        }

        OnAfterDataLoaded();

        IsLoaded = true;
        OnLoaded?.Invoke();
        onLoadCompleted?.Invoke();
        yield return null;
    }

    protected virtual void OnAfterDataLoaded() { }

    public static void Save()
    {
        if (instance == null || !IsLoaded) return;

        GameData.gameConfig = GameConfig;
        GameData.userData = UserData;
        GameData.collections.Clear();

        foreach (var entry in instance.dataCollections)
        {
            if (entry.Savable != null)
                GameData.SetCollection(entry.key, entry.Savable.ExportSaveData());
        }

        WriteSave(GameData);
    }

    public void UnlockAll()
    {
        foreach (var entry in dataCollections)
            entry.Savable?.UnlockAll();
        Save();
    }

    public void ResetData()
    {
        foreach (var entry in dataCollections)
        {
            entry.Savable?.ResetData();
#if UNITY_EDITOR
            if (entry.source != null)
                UnityEditor.EditorUtility.SetDirty(entry.source);
#endif
        }

        if (File.Exists(SavePath))
            File.Delete(SavePath);

        IsLoaded = false;
        Debug.Log("[DataManager] ResetData DONE — save file deleted. Reloading...");
        StartCoroutine(IELoad());
    }
}

#pragma warning restore SYSLIB0011
```

### Key points

| Feature | Details |
|---|---|
| **Auto Load** | `Start()` automatically calls `IELoad()` if not loaded yet |
| **Manual Load** | static `DataManager.Load()` method to load from code |
| **Coroutine** | `IELoad()` is protected and can be overridden in a subclass |
| **Reset** | `ResetData()` deletes the save + reloads the default data |
| **Warning Suppression** | `#pragma warning disable SYSLIB0011` for BinaryFormatter |
| **Event** | `OnLoaded` event + `onLoadCompleted` UnityEvent |
| **Hook** | `OnAfterDataLoaded()` virtual method for extension |

> **Optional — static accessor for backward compatibility:**
> ```csharp
> public static MyDatas MyDatas => GetCollection<MyDatas>("myKey");
> ```

---

## 5. Implement ISavableCollection

Each collection: (1) defines `[Serializable] XxxSave : SaveData`, (2) adds `: ISavableCollection`, (3) implements 2 methods. No existing logic changes.

### Pattern A — Collection with a deep copy in ExportSaveData

**Example:** `AchievementTrackerCollection` from the Demo

**Location:** `Assets/Foundation/DataManager/Demo/Collections/AchievementTrackerCollection.cs`

```csharp
// WARNING: Do not rename this class once save files exist
[Serializable]
public class AchievementTrackerSave : SaveData
{
    public List<AchievementData> achievements = new List<AchievementData>();
    public int totalUnlocked;
    public long lastUnlockTimestamp;
}

[CreateAssetMenu(menuName = "DataAsset/Demo/AchievementTracker")]
public class AchievementTrackerCollection : ScriptableObject, ISavableCollection
{
    public string CollectionKey => "achievementTracker";

    public List<AchievementData> achievements = new List<AchievementData>
    {
        new AchievementData { achievementId = "first_win",   displayName = "First Victory", targetProgress = 1   },
        new AchievementData { achievementId = "kills_10",    displayName = "Warrior",       targetProgress = 10  },
        new AchievementData { achievementId = "kills_100",   displayName = "Veteran",       targetProgress = 100 },
        new AchievementData { achievementId = "stage_clear", displayName = "Explorer",      targetProgress = 3   },
        new AchievementData { achievementId = "all_items",   displayName = "Collector",     targetProgress = 5   },
    };

    public int totalUnlocked;
    public long lastUnlockTimestamp;

    public SaveData ExportSaveData()
    {
        // Deep copy — avoids a shared reference when achievements are dirtied after export
        var copy = achievements.ConvertAll(a => new AchievementData
        {
            achievementId      = a.achievementId,
            displayName        = a.displayName,
            isUnlocked         = a.isUnlocked,
            currentProgress    = a.currentProgress,
            targetProgress     = a.targetProgress,
            unlockedTimestamp  = a.unlockedTimestamp,
        });
        return new AchievementTrackerSave
        {
            achievements        = copy,
            totalUnlocked       = totalUnlocked,
            lastUnlockTimestamp = lastUnlockTimestamp,
        };
    }

    public void ImportSaveData(SaveData data)
    {
        if (data is AchievementTrackerSave save)
        {
            if (save.achievements != null) achievements = save.achievements;
            totalUnlocked = save.totalUnlocked;
            lastUnlockTimestamp = save.lastUnlockTimestamp;
        }
    }

    public void UnlockAll()
    {
        var now = DateTimeOffset.UtcNow.ToUnixTimeSeconds();
        foreach (var ach in achievements)
        {
            if (!ach.isUnlocked)
            {
                ach.isUnlocked = true;
                ach.currentProgress = ach.targetProgress;
                ach.unlockedTimestamp = now;
                totalUnlocked++;
            }
        }
        lastUnlockTimestamp = now;
    }

    public void ResetData()
    {
        foreach (var ach in achievements)
        {
            ach.isUnlocked = false;
            ach.currentProgress = 0;
            ach.unlockedTimestamp = 0;
        }
        totalUnlocked = 0;
        lastUnlockTimestamp = 0;
    }
}
```

### Pattern B — Simple collection with a direct copy

**Example:** `PlayerInventoryCollection` from the Demo

**Location:** `Assets/Foundation/DataManager/Demo/Collections/PlayerInventoryCollection.cs`

```csharp
// WARNING: Do not rename this class once save files exist
[Serializable]
public class PlayerInventorySave : SaveData
{
    public List<InventoryItemData> items = new List<InventoryItemData>();
}

[CreateAssetMenu(menuName = "DataAsset/Demo/PlayerInventory")]
public class PlayerInventoryCollection : ScriptableObject, ISavableCollection
{
    public string CollectionKey => "playerInventory";

    [Header("Default items (set in asset)")]
    public List<InventoryItemData> items = new List<InventoryItemData>
    {
        new InventoryItemData { itemId = "sword_01",     count = 1, isOwned = false },
        new InventoryItemData { itemId = "potion_small", count = 5, isOwned = true  },
        new InventoryItemData { itemId = "shield_01",    count = 1, isOwned = false },
        new InventoryItemData { itemId = "bow_01",       count = 1, isOwned = false },
        new InventoryItemData { itemId = "potion_large", count = 0, isOwned = false },
    };

    public SaveData ExportSaveData()
    {
        // Deep copy — avoids a shared reference when items are dirtied after export
        var copy = items.ConvertAll(i => new InventoryItemData
        {
            itemId  = i.itemId,
            count   = i.count,
            isOwned = i.isOwned,
        });
        return new PlayerInventorySave { items = copy };
    }

    public void ImportSaveData(SaveData data)
    {
        if (data is PlayerInventorySave save && save.items != null)
            items = save.items;
    }

    public void UnlockAll()
    {
        foreach (var item in items)
        {
            item.isOwned = true;
            if (item.count == 0) item.count = 1;
        }
    }

    public void ResetData()
    {
        foreach (var item in items)
        {
            item.isOwned = false;
            item.count = 0;
        }
    }
}
```

### Pattern C — Plain ScriptableObject (does not inherit ItemDatas)

```csharp
[Serializable]
public class CustomCollectionSave : SaveData
{
    public List<CustomItem> items = new List<CustomItem>();
    public int someOtherValue;
}

public class CustomDatas : ScriptableObject, ISavableCollection
{
    public List<CustomItem> list;

    public string CollectionKey => "custom";

    public SaveData ExportSaveData()
        => new CustomCollectionSave { items = list };

    public void ImportSaveData(SaveData data)
    {
        if (data is CustomCollectionSave save && save.items != null)
            list = save.items;
    }

    public void UnlockAll() { }
    public void ResetData() { list?.Clear(); }
}
```

### Pattern D — Nested/hierarchical data

```csharp
[Serializable]
public class StageCollectionSave : SaveData
{
    public List<StageData> items = new List<StageData>();
}

public class StageDatas : ItemDatas<Stage>, ISavableCollection
{
    public string CollectionKey => "stages";

    public SaveData ExportSaveData()
        => new StageCollectionSave { items = saveDataList };

    public void ImportSaveData(SaveData data)
    {
        if (data is StageCollectionSave save && save.items != null)
            UpdateFromSaveData(save.items);
    }
}
```

### Sample data classes

**AchievementData:**
```csharp
[Serializable]
public class AchievementData
{
    public string achievementId;
    public string displayName;
    public bool isUnlocked;
    public int currentProgress;
    public int targetProgress;
    public long unlockedTimestamp;
}
```

**InventoryItemData:**
```csharp
[Serializable]
public class InventoryItemData
{
    public string itemId;
    public int count;
    public bool isOwned;
}
```

### Rules

| Rule | Reason |
|---|---|
| `CollectionKey` must be unique | Duplicate key → save data gets overwritten |
| `XxxSave` must be `[Serializable]` | Required by `BinaryFormatter` |
| Item classes inside `XxxSave` must be `[Serializable]` | `BinaryFormatter` serializes the whole graph recursively |
| `ImportSaveData()` uses the `is` pattern | Type-safe, null-safe cast |
| **Never rename `XxxSave` after release** | The binary stores the `AssemblyQualifiedName` — renaming → old saves can no longer load |
| **Deep copy in ExportSaveData()** | Avoids shared references when data is modified after export |

---

## 6. Adding a new collection

**3 steps — no changes to DataManager/GameData:**

**1.** Create a ScriptableObject that implements `ISavableCollection`:

```csharp
// Choose the class name carefully — it must not change after release
[Serializable]
public class NewItemsSave : SaveData
{
    public List<NewItem> items = new List<NewItem>();
}

[CreateAssetMenu(menuName = "DataAsset/NewDatas")]
public class NewDatas : ScriptableObject, ISavableCollection
{
    public List<NewItem> list;

    public string CollectionKey => "newItems";

    public SaveData ExportSaveData()
        => new NewItemsSave { items = list };

    public void ImportSaveData(SaveData data)
    {
        if (data is NewItemsSave save && save.items != null)
            list = save.items;
    }

    public void UnlockAll() { }
    public void ResetData() { list?.Clear(); }
}
```

**2.** Create the asset: `Create > DataAsset > NewDatas`

**3.** Drag it into the DataManager Inspector → `dataCollections`, set key = `"newItems"`

---

## 7. Implementation order

| # | Task | Notes |
|---|---|---|
| 1 | Create `SaveData.cs` | Abstract base class |
| 2 | Create `ISavableCollection.cs` | `SaveData` signature |
| 3 | Create `CollectionDataSave.cs` | `CollectionDataSave` + `DataCollectionEntry` |
| 4 | Create/update the `GameData` class | `SetCollection(key, SaveData)` |
| 5 | Create/update the `DataManager` class | Binary persistence, Save/Load loop |
| 6 | Implement `ISavableCollection` on each `*Datas.cs` | Define `XxxSave : SaveData` + 2 methods |
| 7 | Check `[Serializable]` on every data class | See the checklist below |
| 8 | Set up the Inspector: drag SOs into the `dataCollections` list | |
| 9 | Test the save/load cycle | Play → save → quit → play → data is correct |

### Checklist `[Serializable]`

`BinaryFormatter` requires the **whole object graph** to be `[Serializable]`:

```
GameData                [Serializable] ✓
 ├─ GameConfig          [Serializable] ✓ must check
 ├─ UserData            [Serializable] ✓ must check
 └─ CollectionDataSave  [Serializable] ✓
      ├─ string key     (built-in)
      └─ SaveData       [Serializable] ✓
           └─ XxxSave   [Serializable] ✓
                └─ List<XxxItem>
                     └─ XxxItem      [Serializable] ✓ must check
```

If `[Serializable]` is missing on any class → `SerializationException` at runtime.

---

## 8. DataManagerEditor (Optional Enhancement)

**Location:** `Assets/Foundation/DataManager/Editor/DataManagerEditor.cs`

A custom Inspector with an advanced UI for DataManager, including:

### Features

| Feature | Description |
|---|---|
| **Status Overview** | Badges showing the collection count and loaded/loading state |
| **View Modes** | 4 view modes: All Sections, Default Only, Runtime Only, Side by Side |
| **ReorderableList** | Drag-and-drop collection list with add/remove buttons |
| **Validation** | Shows warnings for empty keys, duplicate keys, null sources, invalid interfaces |
| **Color-coded Headers** | Each collection has its own color, easy to tell apart |
| **Foldout Sections** | GameConfig, UserData and each collection can be collapsed/expanded |
| **Side-by-Side Compare** | See default data and runtime data next to each other |
| **Live Update** | Auto-repaint in Play mode |

### Screenshots (Conceptual)

```
┌─────────────────────────────────────────────────────────────┐
│ ⚙ DataManager Inspector                                     │
├─────────────────────────────────────────────────────────────┤
│ 📚 Collections: 5     ● LOADED                              │
├─────────────────────────────────────────────────────────────┤
│ View Mode: [All Sections] [Default Only] [Runtime Only] [S→]│
├─────────────────────────────────────────────────────────────┤
│ ⚙ GameConfig (Default)                                      │
│   bundleVersion: 1.0.0                                      │
│   forceVersion: 0.0.0                                       │
│   ...                                                        │
├─────────────────────────────────────────────────────────────┤
│ 👤 UserData (Default)                                       │
│   name: YOU                                                 │
│   totalScore: 0                                             │
│   ...                                                        │
├─────────────────────────────────────────────────────────────┤
│ 📚 Collections                                              │
│   key: playerInventory  ○ PlayerInventoryCollection         │
│   key: achievements     ○ AchievementTrackerCollection      │
│   ...                                                        │
├─────────────────────────────────────────────────────────────┤
│ ⚠ Validation                                                │
│   ✓ All collections valid                                   │
└─────────────────────────────────────────────────────────────┘
```

### Key Implementation Highlights

```csharp
#if UNITY_EDITOR
using UnityEditor;
using UnityEditorInternal;

[CustomEditor(typeof(DataManager))]
public class DataManagerEditor : Editor
{
    private ReorderableList _collectionsList;
    private int _viewMode = 0; // 0=All, 1=Default, 2=Runtime, 3=SideBySide
    
    private void OnEnable()
    {
        InitializeReorderableList();
    }
    
    private void InitializeReorderableList()
    {
        var listProp = serializedObject.FindProperty("dataCollections");
        _collectionsList = new ReorderableList(serializedObject, listProp, true, true, true, true)
        {
            drawHeaderCallback = rect => EditorGUI.LabelField(rect, "📚 Collections", EditorStyles.boldLabel),
            drawElementCallback = DrawCollectionElement,
            onAddCallback = OnAddCollection,
            onRemoveCallback = OnRemoveCollection,
        };
    }
    
    public override void OnInspectorGUI()
    {
        DrawMainHeader();
        DrawStatusOverview();
        
        if (Application.isPlaying)
            DrawViewModeSelector();
            
        DrawGameConfigSection();
        DrawUserDataSection();
        DrawCollectionsSection();
        DrawValidationSection();
    }
}
#endif
```

### Validation Rules

| Validation | MessageType | Condition |
|---|---|---|
| Empty key | Error | `string.IsNullOrEmpty(entry.key)` |
| Duplicate key | Error | Multiple entries with same key |
| Null source | Warning | `entry.source == null` |
| Invalid interface | Error | `entry.source is not ISavableCollection` |

### Usage

1. The Inspector shows automatically when the DataManager GameObject is selected
2. Edit mode: view and edit the default data
3. Play mode: switch view mode to compare default vs runtime
4. Validation runs automatically and shows errors right in the Inspector

---

## 9. Demo Collections

`Assets/Foundation/DataManager/Demo/Collections/` contains complete sample collections:

| Collection | Description | Key | Features |
|---|---|---|---|
| `AchievementTrackerCollection` | Achievement system with progress tracking | `achievementTracker` | Progress bars, unlock timestamps, total count |
| `PlayerInventoryCollection` | Inventory items with count and ownership | `playerInventory` | Item ownership, quantity tracking |
| `StageProgressCollection` | Stage progression with stars and unlocks | `stageProgress` | **Hierarchical:** Stages → Levels, star ratings |
| `ShopCollection` | Shop items with price and purchase status | `shopCollection` | Currency, purchase history, featured items, rarity/category |
| `SettingsDataCollection` | Game settings (volume, quality, etc.) | `settingsData` | Audio, display, gameplay preferences, custom entries |

### Collection Highlights

**StageProgressCollection** — Hierarchical data example:
```csharp
[Serializable]
public class StageProgressSave : SaveData
{
    public List<StageData> stages;
}

[Serializable]
public class StageData
{
    public string stageId;
    public string stageName;
    public bool isUnlocked;
    public List<LevelData> levels;  // Nested structure
}

[Serializable]
public class LevelData
{
    public int levelIndex;
    public bool isUnlocked;
    public bool isCompleted;
    public int bestStarRating;
    public float bestCompletionTime;
}
```

**ShopCollection** — Enums + metadata:
```csharp
[Serializable]
public class ShopItemData
{
    public string itemId;
    public string displayName;
    public ItemRarity rarity;      // Enum
    public ItemCategory category;  // Enum
    public int price;
    public bool isPurchased;
    public bool isEquipped;
    public bool isFeatured;
}
```

**SettingsDataCollection** — Simple flat structure:
```csharp
[Serializable]
public class SettingsDataSave : SaveData
{
    public float masterVolume;
    public float musicVolume;
    public float sfxVolume;
    public int targetFrameRate;
    public bool isFullscreen;
    public int qualityLevel;
    public bool isVibrationEnabled;
    public bool isNotificationsEnabled;
    public string languageCode;
    public List<SettingsEntryData> customEntries;  // Key-value overflow
}
```

### Test Runners

The Demo also includes test runners to verify the features:

| Test | Purpose | Location |
|---|---|---|
| `ComprehensiveDataManagerTest` | Full save/load cycle test across all collections | `Demo/ComprehensiveDataManagerTest.cs` |
| `SaveLoadTestRunner` | Test basic save/load | `Demo/SaveLoadTestRunner.cs` |
| `PersistenceTestRunner` | Test persistence qua sessions | `Demo/PersistenceTestRunner.cs` |

### Usage Example

```csharp
// Access a collection from code
var inventory = DataManager.GetCollection<PlayerInventoryCollection>("playerInventory");
var item = inventory.items.Find(i => i.itemId == "sword_01");
item.isOwned = true;
item.count++;

// Save changes
DataManager.Save();

// Access through a static shortcut (optional, add it to DataManager yourself)
// var achievements = DataManager.Achievements;
```

---

## 10. Best Practices

### Deep Copy in ExportSaveData()

✅ **CORRECT:**
```csharp
public SaveData ExportSaveData()
{
    var copy = items.ConvertAll(i => new InventoryItemData
    {
        itemId  = i.itemId,
        count   = i.count,
        isOwned = i.isOwned,
    });
    return new PlayerInventorySave { items = copy };
}
```

❌ **SAI:**
```csharp
public SaveData ExportSaveData()
{
    // Shared reference — modifying items after export will affect the save data
    return new PlayerInventorySave { items = items };
}
```

### Naming Convention

| Element | Convention | Example |
|---|---|---|
| SaveData class | `{Collection}Save` | `AchievementTrackerSave` |
| Collection class | `{Feature}Collection` | `AchievementTrackerCollection` |
| CollectionKey | camelCase | `achievementTracker` |
| Data item class | `{Feature}Data` | `AchievementData` |
| Asset menu path | `DataAsset/{Category}/{Name}` | `DataAsset/Demo/AchievementTracker` |

### Version Control

- **.gitignore:** Add `savedata.bin` to .gitignore
- **Save file location:** `Application.persistentDataPath/savedata.bin`
- **Editor testing:** Use the `ResetData()` button in the Inspector to clear the save quickly

### Migration Strategy

When changing the data structure (adding/removing fields):

1. **Backward compatible:** add new fields with a default value
2. **Breaking change:** bump the version in GameConfig, detect old saves and migrate or reset them
3. **Alternative:** use a custom `ISerializationBinder` to handle type renames

---

## 11. Troubleshooting

| Issue | Cause | Solution |
|---|---|---|
| `SerializationException` | Missing `[Serializable]` | Add `[Serializable]` to all data classes |
| Save file corrupted | Changed class structure | Use `ResetData()` or delete the save file |
| Collection not found | Key mismatch | Check `CollectionKey` matches entry key |
| Data not persisting | `Save()` not called | Call `DataManager.Save()` after modify |
| Null runtime instance | Source not set | Assign ScriptableObject in Inspector |
| Duplicate key warning | Same key in multiple entries | Make all keys unique |

---

## 12. Summary

The **DataManager Collection System** provides:

✅ **Flexible:** add/remove collections through the Inspector, no code changes
✅ **Type-safe:** `BinaryFormatter` polymorphism, no wrappers needed
✅ **Scalable:** each collection manages its own save/load logic
✅ **Editor-friendly:** custom Inspector with validation and live preview
✅ **Demo-rich:** 5 sample collections + test runners for reference

**Architecture:** Core infrastructure → GameData → DataManager → ISavableCollection implementations → Demo collections