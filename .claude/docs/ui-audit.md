# UI Audit — buttons and UI items

Owner: `ux-designer`. Contributors: `qa-tester` (captures and measurements on
real builds), `unity-ui-specialist` (implementation checks: hitbox, states,
safe area), `accessibility-specialist` (contrast and non-colour cues),
`art-director` (visual fixes). Use it on a UI kit, a popup, a HUD or a whole
screen — designed (mockup) or built (capture from a device or batchmode).

**One job: measure and grade every button / UI item that already exists, and
produce a PASS/FAIL table with numbers.** The audit changes no code, assets or
specs; it routes each failure to the owner who fixes it (§4).

This complements `/ux-review`, which grades *design documents*; the UI audit
grades *what was drawn or built*. Run it after a screen is implemented (on a
device capture at the reference resolution) and before release gates.

## 0. Inputs

| Need | Where |
|---|---|
| A capture of each item at the reference resolution — one image per state where possible | `production/qa/screens/...`, concept art, or a batchmode capture |
| The game's decided values: reference resolution, dp ↔ px conversion, corner-radius tokens, colours by role (CTA / warning / confirm), fonts and type scale | the game's UI flow / art bible (`design/ux/`, `design/assets/`) — they win over the generic rules below when they differ and the decision is recorded |
| The screen's UX spec, if any (states and acceptance criteria of each button) | `design/ux/<screen>.md` |

A state with no image → mark the row **N/A – no capture**. Never guess.

## 1. Checklist

Run every applicable row for each item. Rows marked **[DM]** paraphrase the
Designmonks article "Button UI" (designmonks.co/blog/button-ui); other rows cite
platform guidelines or are marked *(studio rule)*. Percentages quoted without
sources in design articles are never used as pass/fail criteria.

### A. Hierarchy
| ID | Check | Source |
|---|---|---|
| H1 | **One primary action per screen/popup**, and it is the most prominent (stronger colour, larger or prominent position) | [DM] |
| H2 | Secondary actions step back (outline, lighter colour or smaller) and don't compete with the primary | [DM] |
| H3 | Tertiary actions are minimal, text-style, unobtrusive | [DM] |
| H4 | Ghost buttons (transparent fill + thin border) only for secondary actions, still with enough contrast, paired with a primary | [DM] |
| H5 | Size and position reflect importance; styles are reused, not reinvented per screen | [DM] |

### B. States
| ID | Check | Source |
|---|---|---|
| ST1 | **Normal/default** — the primary stands out | [DM] |
| ST2 | **Pressed/active** — visible feedback (press-in, brighten, darken) | [DM] |
| ST3 | **Hover / focus** — required only with mouse, keyboard or gamepad; focus needs a visible ring. Touch-only → N/A | [DM] |
| ST4 | **Disabled** — dimmed but readable; ≥ **3:1** against the active version; **no fake-disabled** (looks off but still clickable, or the reverse) | [DM] |
| ST5 | **Loading** — buttons that hit the network, ads or IAP show an inline indicator and **block repeat taps** | [DM] |
| ST6 | **Success / error** feedback exists | [DM] |
| ST7 | State is never conveyed by colour alone (locked = padlock + dim; achieved = tick + outline) | WCAG 2.1 SC 1.4.1 |

### C. Size and spacing
| ID | Check | Source |
|---|---|---|
| Z1 | Touch target ≥ **44×44 pt (iOS) / 48×48 dp (Android)** — measure the real hit area (raycast target / collider), not only the artwork. *(Studio rule: use 48 dp everywhere.)* | Apple HIG · Android accessibility · [DM] |
| Z2 | Gap between adjacent touch targets ≥ **8 dp** | Material 3 · [DM] |
| Z3 | No tiny touch targets on mobile | [DM] |
| Z4 | Layout inside `Screen.safeArea`; nothing under the home indicator, Dynamic Island or notch. Fallback insets when the device reports none: left/right 40 px, top/bottom 20 px at a 1800×810 reference *(studio rule)* | Apple HIG · Android display cutout |

### D. Colour and contrast
| ID | Check | Source |
|---|---|---|
| C1 | Button text vs button fill ≥ **4.5:1** (normal text); large text (≥ 24 px CSS-equivalent, or ≥ 18.66 px bold) ≥ **3:1**; non-text UI parts ≥ 3:1 | WCAG 2.1 SC 1.4.3 / 1.4.11 |
| C2 | Gradient / glass / semi-transparent buttons: measure at the **lightest** background point behind the text — including the brightest game scene the panel can sit on | [DM] + *(studio rule)* |
| C3 | Light and dark themes (if any): measure both | [DM] |
| C4 | Green = add/progress; **red only for destructive actions**; cancel/log-out use grey/neutral, never the primary colour | [DM] |
| C5 | CTA colour matches the game's colour-by-role palette | [DM] + game UI flow |

### E. Labels
| ID | Check | Source |
|---|---|---|
| L1 | Action verbs ("Save", "Buy Now", "Claim"); no vague labels like "Click Here" | [DM] |
| L2 | Short and specific; neighbouring actions are distinguishable ("Back" vs "Exit") | [DM] |
| L3 | Sales CTAs state the benefit ("Unlock Premium") | [DM] |
| L4 | Label size ≥ the game's minimum text size. Platform floors are ~11 pt/sp for captions; for games read mid-play on a phone the studio floor is **14 sp**, and primary CTA text 15–17 sp, medium–bold *(studio rule)* | Apple HIG typography · Material 3 type scale |

### F. Icon + text
| ID | Check | Source |
|---|---|---|
| I1 | Action buttons pair an icon **with** a label where possible; icon-only buttons need a label, tooltip or first-time hint | [DM] |
| I2 | Icons use familiar meanings: ← back, × close, bin delete, pencil edit, + add, ↓ download, bell notifications, magnifier search, ⋯ more, ☰ menu | [DM] |
| I3 | Every button that plays an ad shows a video-ad icon | *(studio rule)* |

### G. Shape consistency
| ID | Check | Source |
|---|---|---|
| R1 | Corner radius is **consistent** for buttons of the same type and comes from the token scale (e.g. 8 · 16 · 24 · 32 · 56 · full at the reference resolution). Small controls ≤ ~112 px tall = fully round; CTAs = pill **or** one fixed radius for the whole game; cards one radius; panels/popups one larger radius; nested radius = outer − padding − stroke | [DM] + Material shape scale *(token values: studio rule)* |
| R2 | Shadows consistent (same depth for 3D buttons; soft for glass); floating action buttons round with a light shadow | [DM] |
| R3 | One reusable button system; no style drift between screens | [DM] |

### H. Placement
| ID | Check | Source |
|---|---|---|
| P1 | The primary CTA sits next to its related content; on mobile, conversion buttons stay visible (sticky footer) | [DM] |
| P2 | Reset / cancel / destructive buttons are **far** from the primary | [DM] |
| P3 | Next/Continue placed **consistently** (bottom-right is the common convention) | [DM] |
| P4 | Primary and frequent buttons sit in the thumb's comfortable reach; in landscape that is roughly 27–41 mm from each bottom corner, with nothing in the first ~14 mm; secondary/menu buttons (pause, settings, currency) along the top edge; the middle band is for reading, not small buttons | Apple HIG game controls · Li et al., Chinese CHI 2021 (arXiv 2110.08753) |

### I. Safe interaction
| ID | Check | Source |
|---|---|---|
| X1 | Delete / reset / quit mid-run ask for confirmation (modal); deletion offers undo where possible | [DM] |
| X2 | No instant, unconfirmed action for anything hard to undo (e.g. spending premium currency) | [DM] |
| X3 | Silent actions give feedback ("Copied!", colour change) | [DM] |
| X4 | Toggles are large enough with clear on/off; segmented controls and tabs highlight the selected item | [DM] |

## 2. How to run the audit

1. **List the items.** One row per button / UI item with an ID (`B01`, `B02`, …), the GameObject or asset name, and the screen.
2. **Item by item**, run every applicable row; rows that don't apply are `N/A` with the reason (e.g. ST3 "touch only").
3. **Measure, don't estimate.**
   - **Size (Z1, Z2):** measure the hit-area bounding box on a capture at the reference resolution, or read the RectTransform;
     convert px → dp with the game's ratio. Record `w×h px ref = w×h dp`.
   - **Contrast (C1–C4, ST4):** sample the text hex and the background hex (lightest point for gradients) and run
     `python3 .claude/scripts/contrast.py '#RRGGBB' '#RRGGBB'` → record `x.xx:1`.
     Thresholds: normal text 4.5:1 · large text / UI parts 3:1 · disabled vs active 3:1.
   - **Annotate** the capture with numbered markers for each failure (any image tool), and reference the marker number in the table.
4. **Fill the table** — one row per item × criterion that FAILs or deserves a note; PASS rows may be grouped per item:

| Item | Screen | Criterion | Result | Measurement | Reason | Evidence |
|---|---|---|---|---|---|---|
| B01 Btn_Claim | reward | Z1 | PASS | 220×96 px ref = 110×48 dp | ≥ 48 dp | `qa/screens/reward.png` |
| B02 Btn_Close | reward | C1 | FAIL | 3.1:1 (#FFFFFF on #8FC9FF) | < 4.5:1 normal text | `qa/screens/reward_annot.png` #2 |

5. **Summary** under the table: number of items, FAILs per group (A–I), the three most severe FAILs, and the hand-off for each (§4).
6. **Save** to `production/qa/ui-audit/<screen>-ui-audit-YYYYMMDD.md` with the evidence paths.

## 3. Severity

| Severity | Examples |
|---|---|
| **S1 — blocks release** | Fake-disabled purchase/ad button; no repeat-tap block on IAP/ads (double charge or double reward); destructive action without confirmation; button unreachable or under a system inset |
| **S2 — must fix this milestone** | Touch target < 48 dp on a frequent button; text contrast < 4.5:1 on a CTA; state conveyed by colour only; ad button without video icon |
| **S3 — fix when touching the screen** | Inconsistent radius/shadow; secondary competing with primary; vague label |
| **S4 — note** | Icon meaning could be clearer; placement could move closer to the thumb zone |

## 4. Routing failures

| Failure type | Goes to | Output |
|---|---|---|
| Layout, placement, hierarchy, missing states, labels | `ux-designer` | Revised UX spec / screen proposal — the audit never edits the spec itself |
| Colour, asset, radius, shadow, icon art | `art-director` | Visual fix brief |
| Hit area, fake-disabled, repeat-tap block, safe area, state wiring | `ui-programmer` with `unity-ui-specialist` review | Bug report against the screen's story |
| Contrast and non-colour cues | `accessibility-specialist` sign-off | Updated accessibility notes |

Fixes go through the normal story flow (`/dev-story` → `/story-done`). Re-run the
audit rows that failed on the new capture before closing the bug.
