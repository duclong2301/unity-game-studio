# Mobile Store Publish Process — Google Play & App Store

Owner: `release-manager`. Contributors: `devops-engineer` (build, signing,
release lockdown), `qa-lead` / `qa-tester` (Ads QA, smoke test, sign-off),
`producer` (go/no-go gate). This is the field-tested process for shipping a
Unity mobile game — first release and updates — distilled from many real
releases. Every rule here exists because skipping it once cost a rejected
build, lost ad revenue or extra rounds of questions.

**Goal:** an update costs the user **one approval**; a first release costs
**one bundle of questions** plus the actions only a human can do.

## 0. Who does what

| Marker | Meaning |
|---|---|
| **[Agent]** | The agent does it without asking |
| **[User]** | Only the user can do it: sign in, passwords, identity/developer verification, payments, legal agreements |
| **[Gate]** | The user's single go/no-go approval (send for review / submit) |

Hard rules for agents:
- Never type passwords or sign in on the user's behalf. A login screen means stop and ask the user to sign in.
- Never guess a console page: read it (accessibility tree / text) → one action → verify with a screenshot.
- Anything that publishes, changes price/IAP, answers policy forms or starts/raises a rollout waits for the **[Gate]**.
- Unknown dialog, error or policy warning: stop, screenshot, report. No blind retries.

## 1. Studio defaults — decided once, never re-asked

Record project overrides in `production/release/defaults.md`; they win over this table.

| Item | Default |
|---|---|
| Production rollout (Android) | **100 %**, all enabled countries |
| Managed publishing (Android) | **Off** — the build goes live as soon as Google approves it |
| Internal testing track | **Skipped.** Ads QA on a real test device (§3) replaces it; the AAB goes straight to a Production **draft** |
| Release name | `<versionName> (<versionCode>)` |
| Release notes (en-US) | One player-facing sentence from the changelog; nothing notable → `Upgrades and performance improvements.` |
| iOS "What's New" | Same text as the Android release notes of the same version |
| "No deobfuscation file" warning | Ignore if R8/ProGuard is not used |
| "Native debug symbols" warning | Upload `native-debug-symbols.zip` in App bundle explorer, every release |
| "N devices no longer supported" warning | Check Play statistics (installs by Android version): **< 1 % of installs → accept** and record the number; ≥ 1 % → put it on the gate card |
| App-level trader declaration (Play) | **Yes, applies** for any game with ads or IAP |
| New store screenshots shipped with a release | **Insert** at the positions the user names, don't replace existing ones unless told; send together with the release |
| iOS release mode | First release: manual release by the user. Updates: automatically release after approval |
| Legal links | Privacy Policy + Terms reachable in-game (Settings) and matching the store listing |

## 2. Shared pre-flight (both platforms) — [Agent], stop at the first failure

1. **Check the publishing environment first, in parallel with the build** — console sessions still signed in,
   remote build or publishing machines reachable, Xcode account valid. Ask the user to sign in *while the build runs*, not at submit time.
2. **Compile + tests green.** No red tests for this game.
3. **Commit first, build second.** Never build from a dirty working tree; record the commit hash in the release record.
   Don't commit build by-products (Addressables content state, generated `link.xml`, Crashlytics XML) or leftover dev settings
   (ARM64-only, disabled custom keystore, debug defines). If you find odd settings, revert them and note it.
4. **Bump the version.** `versionName` = the planned version; Android `versionCode` = last code on the store + 1;
   iOS build number strictly increasing for that version (see §5.2).
5. **Ads QA PASS** (§3) — before building the release binary.
6. **Release lockdown.** The release build script must switch off every debug/test flag in every config asset, then restore them:
   test ads (`UseTestAds`), banner-area tinting, analytics debug/dry-run, consent debug geography / test devices / simulated consent,
   verbose Remote Config logging, simulated review errors, debug panels, `PlayerSettings.runInBackground` (off), Development build (off).
   The build log must print a **`release lockdown`** line listing what was turned off. **No such line → don't upload that build.**
   Unity batchmode exiting through `EditorApplication.Exit` skips `finally` blocks, so restore and `AssetDatabase.SaveAssets()` *before* exiting.
7. **Signing.** Android: `keytool -printcert -jarfile <aab>` must not be `CN=Android Debug`, and the SHA-1 must match the recorded upload key.
   Missing keystore variables must make the build **fail**, never silently sign with the debug key.
8. **Manifest / binary.** Android: current target SDK, arm64 (+ ARMv7 if already shipped), 16 KB page-aligned `.so`, current Billing library,
   `AD_ID` permission if the game shows ads. iOS: binary audit (§5.2).
9. **Legal links.** `bash .claude/scripts/legal-links-check.sh <unity-project> --store <privacy-url-on-store>` → exit 0:
   Privacy Policy **and** Terms URLs in the game, both return 200, privacy URL matches the store. Missing → add them before building.
   Tap both buttons on the test device during the smoke test.
10. **Store policy check** — full on a first release; on updates only what changed (new SDK, new permission, new ads/IAP).
11. **Evidence for the gate card:** release build log (no Development, no dev defines such as ADS_OFF/cheats/bots, `UseTestAds=0`,
    real App ID + ad units), the `release lockdown` line, and the **actual** values of remote ad flags read from the backend — never assumed.

### Remote-config ad gate (projects using GameFoundation ≥ the `liveVersionCode` gate, or an equivalent)

Ads run only when `isRelease = true` **and** the build number ≤ the platform's `liveVersionCode` in Firebase Remote Config.
This keeps the build under review ad-free.

- **Before sending for review:** `liveVersionCode` for that platform = the build **currently live**.
  If the platform has no value yet, create a per-app condition first — otherwise the new build ships with ads off.
- **The moment the new build is live:** raise `liveVersionCode` to the new build. Every hour of delay is an hour of no ads on the new version.
- Remote Config projects are often shared by several apps: use **per-app conditions** (`app.id == ...`) and leave the default at a safe value.
- After every change, read the published config back and record the version number.

## 3. Ads QA — before building the release (Android and iOS)

Purpose: never build a release without seeing, on a real device, every ad unit show correctly in every placement.

```
A. Test ads: every unit × every placement ──pass──▶ App already live? ──no──▶ build release
       │ fail                                          │ yes
       ▼                                               ▼
   fix → redo all of A                 B. Real ads on the live version number ──pass──▶ build release
                                                       │ fail
                                                       ▼
                                              check → fix → redo B (code fix → redo A too)
```

**A. Test ads in every placement (required).**
1. List placements from the game's ad placement config (each placement × type: banner, native banner, MREC, interstitial,
   rewarded, rewarded interstitial, app open) plus the game's ad design. Record a table in `production/qa/ads-qa-<ver>.md`:
   placement · type · how to trigger · result · screenshot.
2. Build a QA build from the **same commit** as the release, with test ads on; change nothing else.
3. Fresh install on the test device; trigger **every** placement.
4. **Pass** per placement: the ad loads and shows, labelled "Test Ad"; doesn't cover buttons/UI; can be closed; the game resumes correctly
   (rewarded grants the reward, interstitials don't break audio/time); every button that plays an ad shows a video-ad icon.
   iOS: check an iPhone with a home indicator **and** an iPad.
5. Any failure → fix → rebuild → redo the **whole** table, not just the failed row.

**B. Real ads on the live version (only if the app is already live on that store).**
1. Build a **release** build (lockdown on, real IDs) from the new code but carrying the **live** version number.
   The remote ad gate then lets it show real ads without touching Remote Config.
2. Install it (Android: uninstall the store build first — the upload key differs from the Play signing key).
3. Confirm **one real banner or interstitial** loads, sits correctly, doesn't cover UI, closes. **Never tap a real ad** (ad network policy).
   A device registered as a test device shows "Test Ad" even with real IDs — that still counts as a pass.
4. Pass → record it, **delete that build** (never upload it or reuse its number), then build the release.
5. Fail (no load, persistent no-fill, test ads on a non-test device, covering UI) → check `isRelease`/`liveVersionCode`,
   App ID / ad units in the build, consent → fix → redo B.

Summary line for the gate card and release record:
`Ads QA: A <n>/<n> placements ✅ · B ✅ <ad type> on <version>` or `B skipped (not live yet)`.

## 4. Android — Google Play

### 4.1 Production draft — [Agent], no questions
1. Production › **Create new release** → upload the AAB → wait until the versionCode appears (processing can take up to ~10 minutes).
2. Release name, notes and rollout per §1 → **Next** → read the review page: **0 errors** required. Errors → stop and report a blocker.
3. **Save** (do not send yet) → screenshot → upload `native-debug-symbols.zip` in App bundle explorer.

### 4.2 Gate card — the user's single approval
Send one message with the options *Send for review 100 % / Send with rollout x % / Hold*:

```
<game> <ver> (<versionCode>) ready for Production
• Changes: <3 lines from the draft changelog>
• Notes: "<notes>" · rollout 100% · <N> countries · download <MB> (<±KB>)
• Ads QA: A <n>/<n> placements ✅ · B <✅ real banner/inter on <live version> | skipped (not live)>
• Lost devices: <0 | N models, x% installs → accepted under the <1% rule>
• Debug off · real ads (UseTestAds=0, real IDs) · Remote Config isRelease=<v> liveVersionCode=<v>
• Legal links: Privacy ✅ Terms ✅
• Included: <new screenshots at positions … | trader declaration: Yes | none>
• Screenshot: <path to the Publishing overview capture>
```

- **Approve** → Publishing overview › **Send changes for review** → screenshot → report in one line.
  Don't send a confirmation screenshot and wait again — the card *is* the confirmation.
- **Hold** → keep the saved draft, record why, ask nothing more.
- Ask again **only** for: a new policy error/warning on the review page, lost devices ≥ 1 % of installs,
  new terms to accept, or price/IAP changes.
- If the Publishing overview quick check blocks sending, read the message, resolve items that have a default (§1), then send;
  anything without a default → one question with two options.
- Draft listing changes (screenshots, text) go out **in the same send** as the release; verify the change count on Publishing overview first.

### 4.3 After sending — [Agent]
1. Write the release record (§7) right away.
2. **Follow it to live:** check Publishing overview every ~12 h for up to 7 days. On "Available on Google Play":
   raise `liveVersionCode` (Android) immediately, update the changelog, screenshot, commit the changelog **together with** the release record.
3. Rejection or policy email → stop, screenshot, report in ≤ 5 lines with one recommendation.
4. Remote flags that the plan says to turn on at launch (e.g. `isRelease`) → turn on **after** live, read back, report in one line.

## 5. iOS — App Store

### 5.1 Before starting
| Check | Why |
|---|---|
| Free disk ≥ 15 GB | Unity crashes while archiving Addressables bundles on low disk; Simulator builds use ~5 GB each. Delete only what can be regenerated (`Builds/iOS*`, this project's DerivedData) |
| Machine unlocked, display awake (`caffeinate -d`) | GUI automation (e.g. Xcode Organizer) doesn't reach apps on a locked screen |
| Only one Unity instance building | Parallel builds starve each other |
| App Store Connect session valid; Xcode account signed in | Sessions expire after a few hours. Check at build start and ask the user to sign in while the build runs |
| Upload via **Xcode Organizer** by default | `xcodebuild -exportArchive` often fails with "Failed to Use Accounts" even when Xcode is signed in; use the command line only with an App Store Connect API key |
| Network: if Xcode keeps asking to sign in or uploads time out | Suspect DNS/CDN edge issues; switching DNS (e.g. 1.1.1.1) has fixed it |

### 5.2 Build + TestFlight loop (repeat until the user's TestFlight test passes)
1. **Ads QA** (§3) on iPhone and iPad.
2. **[Agent]** export the release Xcode project → archive, with release lockdown (§2.6). Chain export and archive with `&&` and check the
   "export succeeded" log line — chaining with `;` once archived a stale Xcode project after Unity crashed, producing an old build with an old number.
   Check `Info.plist` still has `NSUserTrackingUsageDescription` (ATT).
3. **Build number** `yyMMddNN` (8 digits), greater than every build uploaded for the same version. Avoid 10-digit `yyMMddHHmm`:
   once a version uses 10 digits, smaller 8-digit numbers are rejected until the next version. Games that reuse the Android versionCode keep that scheme.
4. **Binary audit** → pass: capabilities, permission usage strings, every privacy manifest's `NSPrivacyTracking` ↔ `NSPrivacyTrackingDomains`
   pairing, `GADApplicationIdentifier` matches the iOS app, `UseTestAds = 0`.
   "Duplicate symbols" at link time after a framework update → an old native plugin in the game duplicates a new one; remove the old one.
5. **Release build on the Simulator** before handing over (catches most layout and consent bugs):
   - Fresh install, real new-user flow: consent (UMP) → ATT → tutorial → main screen. Debug builds skip UMP/ATT, so they aren't enough.
   - Accept consent **after 10+ seconds** (late consent results must still enable ads and must not crash/reload).
   - iPhone with home indicator **and** iPad: background bleeds to the edges, banners don't cover buttons.
   - Delete Simulator build folders afterwards.
6. **[User]** upload via Organizer (Distribute App → App Store Connect → Upload), or **[Agent]** with the user's explicit permission when Xcode is signed in.
7. **[Agent]** watch the upload until the build is `VALID` and in internal TestFlight testing; confirm it is the newest archive, not an older one with the same number.
8. **[User]** tests **the exact build that will be submitted** on TestFlight. **Never submit before the user says testing is done.**
   Bugs → fix → back to step 2 with a new build number.

### 5.3 Listing and declarations (once, before submitting)
- Screenshots: iPhone 6.9" **and** 6.1" are both required (6.1" is not auto-scaled), plus iPad 13" if the app runs on iPad.
- Age rating: loot boxes raise ratings in some countries (e.g. Brazil 18+) — tell the user before choosing countries.
- Availability: "all countries" normally excludes mainland China (games need an ISBN licence).
- App Privacy: only SDKs that link data to third parties for advertising count as **tracking** (ad network + IDFA).
  Analytics/crash/remote config are *Analytics*, not tracking, unless ad personalization signals are enabled.
- Features hidden by remote config during review (e.g. ads) → IAPs that depend on them (No Ads) are hidden in-app and **not submitted** this time; say so in review notes.
- Updates: new version + "What's New" (en-US) identical to the Android notes; iOS screenshots change only when the user asks.

### 5.4 Attach build + submit
1. Only the build the user tested (§5.2.8). Never attach a QA/dev build.
2. Wait for `VALID` → attach the build to the version. Re-check `liveVersionCode` (iOS) = build currently live.
3. Create the submission; add each IAP from its own page ("Add for Review"); confirm the App Review page shows the right item count.
4. **[Gate]** submit for review. Record the submission id and time.
5. The user changes their mind after submitting → cancel the submission; the version returns to *Developer Rejected* and can be resubmitted any time.

### 5.5 Rejections
- **Binary rejected (ITMS-xxxxx email):** read the code and file path, fix the source, add the check to the binary audit so it fails on the
  rejected build, rebuild. A submission stuck in "Unresolved Issues" after attaching a new build → **cancel** it and create a new one.
  Example: ITMS-91064 = a privacy manifest declares tracking without tracking domains.
- **Guideline rejection (e.g. 2.1(a) app bug):** read the reviewer's device (often iPad) and steps; reproduce with a **Release** build on that
  Simulator device, fresh install, same flow. Can't reproduce → fix the most likely cause **and** log every silent refusal path; say "not proven".
  Resubmit in this order: change the build on the version page → reply to the reviewer in App Review › Messages →
  **Update Review** on the version page → **Resubmit to App Review** (skipping "Update Review" leaves Resubmit greyed out).

### 5.6 After approval
1. First release: **[User]** releases manually. Updates: automatic release.
2. **[Agent]** as soon as the version is `READY_FOR_SALE`: raise `liveVersionCode` (iOS), turn on `isRelease` if still off (first release),
   link the app to the store in the ad network console (first release); read the config back; report in one line.
   With automatic release the new build has **no ads** until the gate is raised — check every few hours while in review.
3. Release record + changelog, commit together.

## 6. First release of a game — one bundle

**[User] only** (one checklist, done in one sitting): create the upload keystore and store its passwords in the user's secret store;
developer verification / identity / payments profile if the console asks; sign in to the consoles.

**One message with all questions**, pre-filled with defaults so the user only edits what differs:
1. Create the app `<store name>` · free · contains ads · accept developer policies and export laws
2. Countries (exclude any where the game's monetization is restricted, e.g. loot boxes)
3. Content rating questionnaire (IARC) + accept the computed ratings
4. AI-generated asset disclosure where the store asks for it
5. Data safety / ads / advertising ID / target audience — from the store-policy pack
6. IAP catalogue and prices from the economy spec
7. `isRelease` at launch: on immediately, or on after live

Then continue with §4 / §5 as for an update. The first Play release must use 100 % rollout.

## 7. Release record and changelog

`production/release/<ver>.md` — written right after sending: track, version/build numbers, commit hash, time, Ads QA summary,
lost-device numbers, remote flag values, warnings, screenshot paths, submission id.

`production/release/CHANGELOG.md` — one file per game, newest first, updated **only after the release is confirmed live**
(or confirmed in review with managed publishing off) and committed **in the same commit** as the release record:

```markdown
## <ver> (<versionCode/build>) — <YYYY-MM-DD> · <platform> <track> <rollout%>
- Status: sent for review <time> → live <YYYY-MM-DD>
- Store notes (en-US): <text entered in the console>
- Changes: <3–6 player-visible bullets — not the commit log>
- Technical: <min/target SDK, Unity, SDK versions, size, symbols>
```

No secrets or internal ids in the changelog. The "Changes" bullets feed the store "What's new" and update reports.

## 8. Traps already hit

| Trap | Prevention |
|---|---|
| AAB signed with the debug key | §2.7 — fail the build when keystore variables are missing |
| Built from a dirty tree / AAB older than the commit (happened twice) | §2.3 — commit first, build second |
| Release build shipped with test ads (config asset committed with `UseTestAds: 1`) | §2.6 — release lockdown line required before upload |
| New framework ads gate turned ads off on a build with no `liveVersionCode` for its platform | §2 remote-config gate — create the condition before sending |
| Ads off for hours after going live | Raise `liveVersionCode` the moment the build is live (§4.3, §5.6) |
| Play quick check blocked sending: app-level trader declaration missing | §1 default: Yes |
| Publishing machine offline, found only after the build finished | §2 step 1 — check the environment in parallel with the build |
| Missing native symbols warning every release | §1 + §4.1 — always upload `native-debug-symbols.zip` |
| Nobody confirmed "live" → changelog missing dates | §4.3 — follow to live |
| Console UI in another language: button names differ from docs | Always take button names from the page, never from documentation |
| Play Console can't reorder screenshots | Drag-and-drop in the asset library, reload to verify order, then save the draft |
| Submitted on iOS before the user tested TestFlight → had to cancel | §5.2.8 |
| Native iOS banner covered a row of buttons | §3 A.4 + §5.2.5 — check iPhone with home indicator and iPad |
| Late consent result dropped → no ads for the first session, then a crash | §5.2.5 — accept consent after 10+ seconds in the Simulator check |
| 10-digit iOS build number locked the whole version | §5.2.3 |
| Archive ran after a failed export and produced a stale build | §5.2.2 — chain with `&&`, check the success line |
| "Resubmit to App Review" greyed out after a guideline rejection | §5.5 — "Update Review" first |
