# Decisions

Newest at the bottom. Each entry: what was decided, why, and the date.

## 2026-11-29 — Core concept

- **What:** A daily latte art practice app. The user makes pours on screen. Repeating a pattern enough times unlocks it in a gallery as "mastered". Once a pattern is unlocked, pouring it again counts as practice only and doesn't grant anything new.
- **Why:** Mastery is earned through repetition, the way it is when you learn latte art for real.

## 2026-11-29 — Two screens only

- **What:** (1) Home / daily practice: one big button or animation starts a new pour. (2) Gallery / achievements: the patterns the user has mastered.
- **Why:** Keep the app focused on practicing.

## 2026-11-29 — Pattern ladder source

- **What:** The pattern progression is based on the standard learning tiers:
  - Tier 1 Beginner: Dot / Monk's head, Heart, Wiggle/ripple heart
  - Tier 2 Easy–Intermediate: Simple tulip, Winged heart, Rosetta
  - Tier 3 Intermediate: Stacked tulip / wave heart, Multi-layer tulip, Wing / inverted / vortex tulip, Stacked hearts, Basic swan
  - Tier 4 Advanced: Swan with ripple base, Multi-rosetta, Winged rosetta, Phoenix, Peacock, Scorpion
  - Tier 5 Competition: matching pairs, small-cup macchiato, custom one-offs
  - Out of scope (not free pour): etching, 3D foam, powder stencils
- **Why:** Matches how baristas actually learn: monk's head → heart → tulip → winged heart → rosetta.

## 2026-11-29 — Pour interaction: phone = cup, finger = milk stream

- **What:** You hold the phone like a tilted cup, and device tilt tilts the cup and the liquid. A finger on the screen is the milk stream: press to pour, lift to stop, drag to move it, wiggle for ripples. The app handles pitcher height: a high pour while the cup fills (milk sinks under the crema), then a low pour once the cup is leveled (foam draws white on the surface).
- **Why:** It's how a real pour works (tilt, fill high, level, pour low) and it fits on a phone.
- **Superseded in part (2026-12-03):** see "Guided two-stage pour".

## 2026-11-29 — Realism bar: it must feel like pouring real milk

- **What:** The pour is a real-time fluid simulation that looks and behaves like steamed milk going into espresso: crema/microfoam layering, sinking vs. floating, push-through and cut-through, tilt-driven flow. No cartoon or pre-drawn shapes. What appears in the cup is the result of what the user's hand did. No excuses on realism.
- **Why:** The app is only useful for practice if the feel carries over to a real cup. Research: `docs/research/latte-art-simulation.md`.
- **Superseded in part (2026-12-03):** see "Guided two-stage pour".

## 2026-11-29 — Straight to the pour; espresso and steaming ritual later

- **What:** A session starts at the pour (a short animation sets down a cup of espresso), then you pour. Pulling the shot and steaming the milk are deferred to a later version.
- **Why:** Users will open the app as often as possible, so the time from tap to pour has to be minimal.

## 2026-11-29 — Mastery threshold scales with tier

- **What:** Tier 1 = 3 successful pours, Tier 2 = 5, Tier 3 = 7, Tier 4 = 10. After a pattern is mastered, more pours of it never grant another unlock.
- **Why:** Harder patterns should feel earned.

## 2026-11-29 — Gallery = locked silhouettes, your own best pour revealed

- **What:** All patterns are shown from the start as dark silhouettes, grouped by tier. Patterns you've started show progress ("2 / 5") with a ring. When you master one, a reveal animation shows **your best pour** of it in full color with the mastery date.
- **Why:** The gallery records what you made, not a sticker book.

## 2026-11-29 — Gallery tap behavior

- **What:** Mastered tile → a detail card: your best pour at full size, best score, mastery date, pour count, a big **Practice** button (a drill of that exact pattern with a faint guide outline; a different pattern counts as a miss; no new unlock, but a higher score can replace your best pour), and one **Share** button (the system share sheet, which includes Save Image). Long-pressing a tile opens a context menu: Practice / Save to Photos / Share. Nothing is saved to Photos automatically. Locked silhouette → a "how to pour it" card (the moves in order), no target pour. Patterns unlock only through free pours on Home.
- **Why:** Drills keep mastered patterns useful, saving is obvious without extra effort, and beginners need to know what moves make a tulip.

## 2026-11-29 — Open ladder, no gating

- **What:** Any pattern counts toward mastery whenever you pour it, from day one. Tiers only organize the gallery.
- **Why:** Gating would punish people who already pour well.

## 2026-11-30 — Version 1 pattern set (10)

- **What:** Tier 1 (3 pours to master): Monk's head, Heart, Ripple heart. Tier 2 (5): Simple tulip, Winged heart, Rosetta. Tier 3 (7): 3-layer tulip, 5-layer tulip, Stacked hearts. Tier 4 (10): Basic swan.
- **Why:** Only patterns whose exact shape can be defined precisely. Winged rosetta and Swan with ripple base were dropped (2026-11-30) because their shapes aren't standard enough to define confidently. They can return once the simulation can show them.
- **Deferred:** Winged rosetta, Swan with ripple base, Phoenix, Peacock, Scorpion, Multi-rosetta, inverted/vortex tulip, all of Tier 5, etching/3D/stencils.

## 2026-11-29 — Platform

- **What:** iPhone only, portrait. Minimum iOS 18. iOS 26+ features (for example Liquid Glass) are used behind `#available`, with iOS 18 fallbacks. Data is saved on the device with SwiftData. No account, no iCloud for now.
- **Test devices:** iPhone 15 (A16, 60 Hz) is the primary target and must be smooth first. iPhone XR (A12, the iOS 18 floor) is checked after.

## 2026-11-29 — Daily habit: streak + at most one reminder a day

- **What:** Home shows a streak (consecutive days with at least one pour). An optional reminder fires at most once a day, and only if the user hasn't poured yet that day. Reminders can be turned on or off in Settings.
- **Timing:** a fixed time set in Settings (default 7:00 PM). The app schedules the next 7 days of reminders ahead of time and removes today's as soon as the user pours (iOS can't check conditions when a notification fires).
- **Permission:** asked during onboarding, with an explanation first.
- **Copy and limits:** neutral, rotating wording, never guilt. Normal interruption level, never Time Sensitive. After 7 ignored reminders in a row, reminders pause and Home shows a note to turn them back on.

## 2026-11-29 — What counts

- **What:** Any finished pour keeps the streak alive. Only pours scoring ≥70 ("Good") count toward a pattern's mastery. Lower-scoring pours still show the pattern and score.
- **Why:** The streak rewards showing up, and mastery rewards quality.

## 2026-11-29 — Onboarding on first launch

- **What:** A first-launch onboarding flow, kept as short as possible (the author finds onboarding annoying). No guided first pour. It contains "hold it like a cup" (live tilt, hand choice, tilt calibration) and the reminder step (time picker + permission ask). Final shape (2026-11-30), two screens: (1) **Hold it like a cup**: app name, a live tilting espresso cup, "Which hand holds the cup?", one tap to set level. (2) **Reminder**: "Nudge me if I haven't poured by", a time picker (default 7:00 PM), **Turn on** (iOS permission prompt) / **Not now**. Then Home.

## 2026-11-29 — Haptics and sound

- **What:** Continuous pour haptics that scale with flow, a "settle" when foam starts floating, a tap on the cut-through. Recorded pour audio that follows the stream, plus a cup clink. Each has its own toggle in Settings. *(Sound dropped 2026-12-01, see "No sound".)*

## 2026-11-29 — Pour end and result card

- **What:** A pour ends when the user lifts their finger after the cut-through, or when the cup is full. The result card shows the recognized pattern, the score plus one tip, and mastery progress (and plays the reveal when a pattern is mastered). Buttons: **Pour again** (primary, largest) and **Save to Photos**. A discard/reset control during the pour starts over without counting.

## 2026-11-29 — Brand: Pourfect, warm café, restrained

- **What:** Name stays Pourfect. Espresso browns, crema gold, milk white. SF Pro for body text (Dynamic Type), a serif only for the app name and pattern titles. Light and dark mode follow the system setting.

## 2026-11-29 — Personas

- **Home enthusiast (primary, the author):** drinks coffee daily and has no espresso machine or pitcher (microwaved milk + frother, Rok-style manual espresso). Has never poured latte art. Wants it to be **fun**.
- **Professional barista:** currently practices with soapy water to avoid wasting milk. Wants **realistic, efficient practice** that transfers to a real cup.
- **Design for the author.** The primary user is the author. Everyone, pros included, should have fun. There is **no Barista mode** and no separate pro rules. The bar for pros is realism alone: practicing in the app should transfer to a real cup. Revisit only once the simulation feels real.
- A barista friend will try the app later, informally, as a realism check. No formal reference footage or playtests.

## 2026-11-29 — Make it game-like and habit-forming

- **What:** The app should feel like a game you want to come back to, through the core loop only: pour → honest score + one tip → progress → pour again. **No extra layers:** no near-miss messages, next-target suggestions, personal-best banners or stopping-point prompts. Keep it intuitive and simple. Practicing is the point.
- **Never:** loot boxes or random rewards, energy limits or cooldowns, paid streak saves, limited-time events, leaderboards, fake near-misses or nudged scores, rating prompts during onboarding, guilt or shame wording.
- **Research:** `docs/research/engagement-psychology.md`.

## 2026-11-29 — Repo

- **What:** Git repo on `main`, remote `origin` = private GitHub repo `ghifarij/Pourfect`. It becomes public before the portfolio application. GitHub Actions CI (build + fast tests) gets added early.
- **Workflow:** after the initial setup, all work happens on feature branches. Claude pushes the branch and opens a PR, and the author always **squash-merges** it.

## 2026-11-30 — Navigation (Fuely pattern)

- **What:** Home is the root of a navigation stack and always opens first. The streak sits top-left. Top-right has two toolbar buttons, **Gallery** and **Settings**, and both push with a back button. During a pour the bars hide and the cup fills the screen.

## 2026-11-30 — Streak with earned rest days

- **What:** Pouring 7 days earns 1 rest day, at most 2 held, used automatically on a missed day. Rest days are never bought. Home shows the current streak, longest streak and total days practiced. A broken streak restarts without blame.

## 2026-11-30 — Simulation and recognition approach

- **What:** A surface-only, layered 2D simulation on Metal (no 3D fluid). Stam stable-fluids velocity at 256², foam and crema fields at higher resolution, a small height-field for fill, tilt and slosh, and a modeled stream (impact speed decides sinking vs. floating). Physics is identical on every device. Only visual detail and touch sampling scale.
- **Recognition:** reads the final foam field (shape features + templates from scripted reference pours). The touch and tilt log only breaks ties and drives tips. Low confidence → "Unrecognized — closest to X": it counts for the streak but not for mastery.
- **Stream position:** lands about a finger-width above the fingertip, with a visible spout and stream. Fallback: under the finger with a magnifier.
- **Pattern realism:** stick to well-known pattern shapes. Advanced patterns are kept only if their exact shape can be defined precisely.
- **Risk to test:** continuous haptics may disturb the gyroscope. Test this in the first prototype.
- **Research:** `docs/research/latte-art-simulation.md`.

## 2026-11-30 — Settings contents

- **What:** Reminder on/off + time, Haptics on/off, Cup hand (left/right), Recalibrate tilt. Nothing else.

## 2026-11-30 — Tooling and verification split

- **Skills (project-level, in `.claude/skills/`):** swiftui-pro, axiom-graphics, core-motion, swiftui-liquid-glass, swift-testing-pro, axiom-xcode-mcp. Lockfile: `skills-lock.json`.
- **Xcode MCP:** Apple's built-in server (`xcrun mcpbridge`), configured in `.mcp.json`.
- **Who verifies what:** Claude builds through the Xcode MCP, runs the fast tests, and checks visuals in the Simulator, using a debug-only drag control for tilt (the Simulator has no motion sensors or haptics). The author runs pour builds on the iPhone 15 (later the XR), signed with a free Apple ID, and judges the feel.

## 2026-11-30 — Build order

1. Pour prototype: tilt + finger stream, the fluid simulation, rendering, and the haptics-vs-gyro test, on one bare screen. Smooth on iPhone 15 and convincing to the author.
2. Recognition and scoring, with fast tests.
3. Home, Gallery, Settings, onboarding, streak, reminders.
4. Brand polish, then UI tests.

Each step gets its own branch and PR. Brand work (palette, icon) can run in parallel through a subagent.

## 2026-11-30 — Pour prototype implementation choices

- **Bulk/tilt layer is a modal model, not shallow water.** Fill height comes from an ellipsoidal bowl volume. Tilt keeps the surface level in the world. Slosh is the cup's first sloshing mode (about 3 Hz, damped), and spin adds swirl. **Why:** it's stable, deterministic and has the correct slosh frequency, at a fraction of the cost. Revisit if slosh looks wrong on a real device.
- **Float vs. sink uses impact pressure ρv² against a 750 Pa foam-retention threshold**, blended over ±35%. The stream area cancels out because the foam's holding force scales with the same area. In practice everything floats below about 2.5 cm and dives above about 5 cm, and around 3.7 cm the pour is muddy.
- **`floatFraction` is a share, not a literal volume.** White foam builds through an effective 22 mm foam layer thickness, so the art grows at a realistic rate.
- **Shaders are compiled at runtime with `mathMode = .safe`** so results are deterministic. They can move to a `.metal` file once `MTL_FAST_MATH` is set to NO.
- **The foam catch haptic fires once per pour.** The landing point is kept inside 0.97 of the rim.
- **In the Simulator, a sticky tilt pad stands in for motion.** The Simulator has only one pointer, and you need it to pour.

## 2026-11-30 — Recognition and scoring implementation choices

- **Pattern catalog (`Recognition/Pattern.swift`):** the 10 version 1 patterns in 4 tiers, with mastery thresholds 3/5/7/10, display names and short how-to-pour moves.
- **Input is the visible foam.** The final foam snapshot is resampled to a fixed grid (64² for template fits, 128² for shape features) and turned into whiteness with the renderer's opacity curve, so recognition sees what the user sees. The wall band (r > 0.95) is ignored. Results don't depend on the device's material resolution.
- **Two kinds of evidence:**
  1. A soft-IoU fit against canonical shapes. The shapes are drawn with a small SDF language, not taken from the simulation, so a better sim can only score better. The fit search starts at moment alignment, then tries rotation ±24°, scale ±12% and offset ±0.06. Only the swan may be mirrored.
  2. Shape features measured along the art's best symmetry axis: symmetry (faint haze below 0.15 whiteness is ignored), tip width, cleft, lobes, neck, outline indents, layer lines, wrap, side pockets, side band, tail, taper, haze texture, components.
  - Per-pattern rules turn the features into a structure score.
  - **Evidence** = 0.45·IoU term + 0.55·structure.
- **Each pattern's defining structure must be visible in the foam.** Edge texture or the gesture log can't stand in for it:
  - **Winged heart:** brown pockets between wing bands and the heart on *both* sides (side pockets ≥ 0.007 cup radii², soft from 0.003).
  - **Ripple heart:** visible ripple lines (layer lines ≥ 1.5, soft from 0.5).
  - **Rosetta:** leaves mirrored about the stem (symmetry ≥ 0.87, soft from 0.82).
  - **Swan:** a neck, i.e. a thin band split from the wing by brown along at least 15% of the height (soft from 8%).
  - **Why:** real Simulator pours that read wrongly before this change, a ragged blob after a wiggle ("Winged heart" 54) and a lumpy heart-shaped blob ("Ripple heart" 74, Good). Both are now regression fixtures (`captured-*.pfoam`), alongside scripted `ragged` variants.
- **The gesture log only nudges.** Each pattern gets a bounded ±0.15 for how well the log agrees with it: pauses for tulips, wiggle for ripple/rosetta, wiggle-then-push for the winged heart. It never turns a clear shape into another pattern; tests check this. It does decide near-ties such as heart vs. ripple heart, or a tulip whose thin layer lines are borderline.
- **Unrecognized** means the chosen pattern's evidence is below 0.55, or white coverage is outside 3–70% of the cup (nothing poured, or a flood). It shows as "Unrecognized — closest to X".
- **Score 0–100** = round(100 × weighted sum). No curve, no floor, no nudge.

  | Component | Weight | 0 at → 1 at |
  |---|---|---|
  | Shape | 0.35 | canonical-fit IoU 0.45 → 0.85; 0 when unrecognized |
  | Symmetry | 0.15 | 0.75 → 0.97 (for the swan, its fit) |
  | Centering | 0.20 | centroid 0.35 → 0.10 cup radii from centre |
  | Size | 0.15 | half-span 0.30 → 0.50, falling off past 0.82 |
  | Definition | 0.15 | crisp-edge share 0.55 → 0.95, × contrast (falls as coverage goes 55% → 80%) |

- **Bands:** Excellent 90–100, Good 70–89, Fair 40–69, Early 0–39. Only a recognized pour scoring 70 or more counts toward mastery.
- **Exactly one tip** for the biggest weighted shortfall. Ties go in the order shape, definition, size, centering, symmetry. Special cases:
  - no art → start low;
  - flood → keep the pour inside;
  - a hazy, unrecognized pour → float sooner (crisp foam comes first).
  - Shape tips are pattern-specific and use the log (add a cut, quicker cut, pause between layers, even wiggle, wings then heart, …).
  - All tips use fixed, neutral wording. A test bans near-miss and blame phrases.
- **Real pours for calibration:** in DEBUG, each ended pour is saved as `Documents/last-pour.pfoam` (fixture format), so device or Simulator pours can be pulled and added as fixtures.
- **Pour end:**
  - The pour ends when the finger lifts after a cut-through, or when the cup is full (`PourEndDetector`, exposed as `PourSession.endReason`). A lift without a cut is a pause.
  - After the end, the stream stays off until reset.
  - Reset never produces a result. A recognition still running for a reset cup is dropped.
- **Cost:** about 5–10 ms per pour in a release build on a Mac. Hot loops use scalar math on raw buffers, so a Debug build stays at about 40 ms. Recognition runs in a detached task off the main actor.
- **Reference pours:**
  - Scripted pours for all 10 patterns run headless through the real simulation (DEBUG `-exportReferencePours YES`). They are stored as 128² fixtures in `PourfectTests/Fixtures/ReferencePours`.
  - Sim physics were not retuned.
- **Simulation gaps:**
  - **Rosetta:** reads as a fan with curls at the base (recognized, 42).
  - **Swan:** the wing is a solid mass, not separate leaves (recognized, 43).
  - **Ripple heart: not recognized yet.** The sim draws no visible ripples, and ripples must show to count; its reference reads "Unrecognized — closest to Ripple heart" (65). Tests mark it as a known issue.
  - **Also weak:**
    - The 3-layer tulip is compact; it needs the log to tell it from a simple tulip.
    - The winged heart's wings only half separate from the heart (small brown pockets at the sides). That is enough to recognize it (76), with little margin.
- **Parked (2026-12-03):** the guided pour scores how the guide was followed and doesn't use recognition. See "Guided two-stage pour".

## 2026-11-30 — Practice data and rules implementation choices

- **Where:** `Pourfect/Practice/`. Pure rules (`Mastery.swift`, `Streak.swift`, `ReminderPlan.swift`) take dates and a `Calendar` and never read the clock. `PracticeStore` stores and wires; `PracticeSettings` holds settings; `ReminderScheduler` talks to the notification center.
- **Only pours are stored.** One SwiftData model, `PourEntry` (date, recognised pattern or nil, closest, confidence, score, breakdown, tip kind and text, drill flag and target, optional cup image in external storage), in a `VersionedSchema` V1 with an empty migration plan. Mastery, best pours and the streak are derived from the pours every time, so they can't drift. Enums are stored as raw strings; a pattern removed later reads back as unrecognised.
- **Mastery:**
  - A pour counts when it's a free pour, recognised, and scores ≥ 70. The mastered date is the date of the pour that reached the tier threshold. Later pours never unlock again.
  - Best pour = the highest score of any pour of that pattern, free or a drill hit, any score. Ties keep the earliest. Unrecognised pours are never a best pour.
  - **Drills never count toward mastery,** not even a hit on an unmastered pattern ("patterns unlock only through free pours on Home"). A drill that comes out as another pattern, or unrecognised, is a miss and counts for no pattern: not its pour count, not its best pour. It still keeps the streak.
  - Result line: "Heart 2 / 3", "Heart 3 / 3 · Mastered" on the pour that masters it, "Heart · Mastered" afterwards, nothing for an unrecognised pour.
- **Streak:**
  - The streak is the number of **poured** days in the current run. A rest day keeps the run alive but doesn't add a day.
  - Every **7th poured day of a run** (7, 14, 21…) earns one rest day if fewer than 2 are held. Rest-covered days don't count toward the 7, and a poured day while 2 are held earns nothing (no banked progress).
  - A day that ended without a pour spends a held rest day automatically. A gap longer than what's held spends them day by day, as it would have in real time, then the run restarts at 0; the spent days stay listed as rest days.
  - Today is still open: not having poured yet today never breaks or spends anything.
  - Days are local days in the user's **current** calendar time zone, counted as plain day numbers, so DST (23- and 25-hour days) doesn't matter. Pours are stored as instants, so after travel a pour belongs to whichever local day it falls on now. Pours dated after today (clock moved back) are ignored until their day comes.
- **Reminders:**
  - The plan is the **next 7 reminders**, one a day at the set time, starting today unless the user already poured today or the time has passed (so it reaches 7 days out even when today is skipped).
  - A reminder counts as **ignored** when it fired and its day ended with no pour on or after that day. 7 in a row pause reminders.
  - While some are already ignored, only the remaining budget (7 − ignored) is planned, so no more than 7 can ever go unanswered, even if the app isn't opened.
  - **The pause is sticky:** a pour resets the ignored count but doesn't resume paused reminders. Home shows the note (`settings.showsRemindersPausedNote`) until the user turns them back on (`resumeReminders()` or toggling them off and on), which also restarts the count.
  - Fired reminders are only counted when notifications are allowed, so a denied permission never leads to a pause.
  - Triggers are one-shot calendar triggers with no time zone (7 PM stays local after travel), interruption level `.active`. Identifiers are `pourfect.reminder.YYYY-MM-DD`; applying a plan replaces only those.
  - Copy: title "Pourfect", 7 neutral bodies rotating by day. A test bans "lose", "miss", "don't break", "shame", "lazy", "streak", "should", "hurry", "!" and similar.
- **Settings defaults:** reminders off until onboarding turns them on, 7:00 PM, haptics on, cup in the **left** hand (most people pour with the right), onboarding not done. Stored in `UserDefaults`, injectable for tests.

## 2026-11-30 — App shell and screens implementation choices

- **Navigation:**
  - `AppRouter` (in the environment) owns a `NavigationStack` path from Home (`.gallery`, `.settings`, both pushed with a back button) and the pour.
  - The pour is a **full-screen cover**, not a push, so no bar or swipe-back gesture competes with the pouring finger.
  - API: `startFreePour()`, `startDrill(_ pattern:)`, `endPour()`, `showGallery()`, `showSettings()`, `popToHome()`. Call `startDrill` with no sheet up (dismiss it first, e.g. from `onDismiss`).
  - A drill opened from the Gallery leaves the Gallery underneath, so closing the pour returns there.
- **Brand tokens:**
  - Asset-catalog colours with light and dark variants: AccentColor (espresso brown), BrandBackground (warm milk paper / espresso night), BrandSurface, Crema, Espresso (title ink), Milk.
  - `brandTitle()` applies the system serif, only to the app name and pattern titles. Everything else is SF Pro with Dynamic Type.
  - `Brand.Motion` keeps the two shared animations.
  - Reusable views: `EspressoCupView` (drawn cup, live tilt) and `ProgressRing`.
- **Home:**
  - Tapping the cup (or its Pour label) starts a free pour.
  - The streak count sits top-left. Below the cup, the streak appears in plain words ("5-day streak", "Your first pour starts a streak", "Your next pour starts a new streak"), then "Poured today", rest days held, and quietly the longest run and days practised. No guilt wording.
  - The paused-reminders note appears only when `showsRemindersPausedNote`, with a Turn On button.
  - `PracticeStore.dayStamp` is bumped at `NSCalendarDayChanged` and when the scene becomes active, so the streak and reminder plan refresh at midnight without a new pour.
- **Pour screen:**
  - Shows only the cup, Close and Start over. The stats HUD, haptic–gyro probe and Set level are DEBUG-only behind a long-press on Start over (or `-pourDebugTools YES`).
  - The DEBUG tilt pad stays, since the Simulator has no gyro.
  - The `hapticsEnabled` setting drives `PourHaptics`.
  - **The level hold is persisted** (`PracticeSettings.cupLevelReference`), set in onboarding or Settings and restored on every pour.
  - **Cup hand is stored only.** The pour has no left/right asymmetry today (the cup is drawn top-down and the stream follows the finger), so applying it would change nothing visible. It is noted for later, e.g. if the handle or pitcher side ever shows.
- **Result card:**
  - The card is anchored at the bottom and centred under the cup, ignoring the iPhone Duo's right camera column. It is compact, so most of the pattern stays visible. At the largest text sizes it scrolls.
  - Order: drill line, pattern title (serif), score + band, progress ring + line (or the mastery moment), one tip, then **Pour again** (largest, prominent) and an icon Save to Photos button with its status underneath.
  - The mastery moment is a crema seal with a keyframe pop and ring, plus a success haptic when haptics are on. Under Reduce Motion it fades instead.
  - Drill pours show "Drill: X". Drills never count toward mastery (see Practice data), so an unmastered drill target reads "X 0 / 3". Real drills come from mastered tiles and read "X · Mastered".
- **Cup picture:**
  - On pour end the cup is rendered offscreen to a 768 px PNG and stored with the pour (`record(..., image:)`).
  - Save to Photos asks for **add-only** access on the first tap and never saves automatically. If refused, the card offers Open Settings.
- **Drill guide:** a faint white outline with a light fill, built from the pattern's canonical shape (`DrillGuide.mask/image`), drawn over the liquid while pouring and hidden once the card shows. It never takes touches.
- **Settings:**
  - Exactly: Daily reminder + Time, Haptics, Cup hand, Recalibrate tilt.
  - Turning reminders on asks for permission and reverts to off if refused, with a footer link to the system settings.
- **Onboarding (first launch only):**
  1. Hold it like a cup: the live tilting cup from the real motion source, hand choice, and **Set level**, which saves the hold and advances.
  2. Reminder: "Nudge me if I haven't poured by", 7:00 PM default, Turn On (`enableReminders()`) or Not Now.
  - Either way it ends on Home with `hasCompletedOnboarding` set. No rating prompt.
- **DEBUG launch arguments:** `-startDrill <pattern>` opens straight into a drill, to check the guide until the Gallery starts drills.

## 2026-11-30 — Gallery implementation choices

- **Where:** `Pourfect/Gallery/`. Pure rules (`GalleryTile`, `GallerySection`, `GalleryReveal`, `GalleryLayout`, `GalleryText`, `GalleryCardModel`) are derived from `PatternProgress` and tested; views are thin.
- **Grid:**
  - All 10 patterns from the start, one section per tier: "Tier 1 · Beginner", "Tier 2 · Easy", "Tier 3 · Intermediate", "Tier 4 · Advanced", each with its rule quietly underneath ("3 good pours to master"). "Easy" is short for the ladder's Easy–Intermediate.
  - Columns are adaptive from the measured width: tiles at least 150 pt wide (2 columns on an iPhone, more on wide windows), 280 pt at accessibility text sizes (1 column on an iPhone). The cup is capped at 220 pt so a single column stays tile-sized.
  - Every tile is the brand cup (`EspressoCupView`) with something laid into the liquid, so all states read as the same object.
- **Tile states:**
  - **Locked** (no pour of it): the canonical shape as a dark silhouette on the crema, caption "Locked".
  - **Started** (at least one pour, not mastered): the silhouette plus a crema progress ring around the saucer and "2 / 5". A pour below Good starts it at "0 / 5".
  - **Mastered:** your best pour (the stored PNG, scaled so its liquid fills the cup's), the name and a crema seal with the date ("30 Nov"; the year only when it isn't this year).
  - **No stored picture** (older pours): the canonical shape in milk colour; the detail card says "No picture was kept of this pour." and offers no Share.
  - Silhouettes come from `PatternSilhouette` (filled canonical shape, same cup space as `DrillGuide`), built off the main actor and cached for the session.
- **Reveal:**
  - A mastered pattern not yet in `PracticeSettings.revealedPatterns` (UserDefaults) shows its silhouette with the ring one pour short. When its tile appears and its picture has loaded, the ring closes (0.55 s), then the silhouette blurs into your pour and the caption fades to the date (0.9 s). Marking it revealed is the state change that drives the crossfade, so it plays exactly once per pattern.
  - It runs per tile on appear, so a pattern lower in the grid reveals when you scroll to it, not offscreen.
  - Reduce Motion: no ring, no blur, a 0.6 s crossfade. No sound, no haptic, no confetti.
- **Tap and long-press:**
  - Mastered tile → detail card (sheet): picture full size, name, "Mastered on 30 November 2026", best score and pour count, **Practice** (prominent) and **Share**.
  - Practice closes the card and starts the drill from the sheet's `onDismiss`, because the pour cover can't present over a sheet. Close returns to the Gallery.
  - Share is a `ShareLink` with the PNG as a `Transferable` (`PourPicture`, "Heart.png"); the system sheet offers Save Image.
  - Long-press a mastered tile → Practice / Save to Photos / Share. Save to Photos reuses `CupPhotoSaver` (add-only access, asked on first use) and shows a short self-dismissing note ("Saved to Photos.", or a Settings link when refused), with a success haptic when haptics are on. Nothing saves automatically.
  - Locked or started tile → "how to pour it" card: the cup with the faint drill-guide outline, tier and threshold, "2 of 5 good pours so far" once there is one, the numbered moves from `Pattern.howToPour`, and one line on how patterns unlock. No target pour and no Practice button.
  - Cards close with the system close button on iOS 26+, "Done" before.
- **VoiceOver:** each tile is one button labelled "Heart, mastered on 30 November, best score 96", "Rosetta, locked, 2 of 5 good pours" or "Basic swan, locked", with a hint for what tapping shows. Section headers are headers; steps read "Step 1: …".
- **DEBUG launch arguments:** `-seedPractice YES` fills an **empty** store with Heart and Monk's head mastered (stand-in pictures: the canonical shape in milk, framed like a real cup picture), Ripple heart mastered without a picture, Rosetta at 2 / 5 plus a Fair pour, and one unrecognised pour, and marks onboarding done. `-resetGalleryReveals YES` plays every reveal again.

## 2026-11-30 — Brand polish pass

- **Colour tokens (WCAG AA checked in both modes):**
  - AccentColor dark changed from a mid brown to **latte caramel** (0.831, 0.620, 0.443). The old dark accent was 3.7:1 as text on the background and 3.2:1 on cards, so links, "Not Now", Share and the photo button failed 4.5:1. The latte is 7.8:1 on the background and 6.7:1 on cards. Light accent is unchanged (7.7:1 on the background).
  - New `Brand.onAccent` for text on an accent fill: milk paper on espresso brown (7.7:1) in light mode, espresso night on latte (7.8:1) in dark mode. White on the old dark accent was 4.9:1; white on latte would fail.
  - Crema light darkened a touch to (0.706, 0.482, 0.169) so its icons, seals and rings reach 3:1 on the background (was 2.9:1). Crema stays an icon colour, never body text.
  - Not changed: the system secondary text is about 3.3:1 on the light background, close to what Apple's own secondary label gives on white. It stays the system style so Increase Contrast keeps working.
- **One prominent button:** `brandProminentButton()` (bordered prominent, large, `onAccent` label) for Pour again, Practice, Set level and Turn On. Home's Pour capsule uses `onAccent` too.
- **Shared shapes:** `Brand.Radius.card` (20) for every card on the screen background (gallery tiles, stats, steps, the reminders note) via `brandCard()`, and `Brand.Radius.large` (28) for the result card and a full-size pour. Floating capsules over content (the drill chip, the gallery's photo note) use `brandFloatingCapsule()`: Liquid Glass on iOS 26+, like the pour buttons beside them, a material before.
- **Serif:** only pattern names and the app name. "Unrecognized — closest to X" on the result card is now SF.
- **Settings:** rows sit on `Brand.surface` and switches use the accent instead of the system green.
- **Home toolbar:** on iPhone Duo (iOS 27.1) the system moves toolbar actions into the vertical bar beside the status items. Gallery and Settings go there, as intended, and we keep that adaptation (no opt-out). The odd part was the streak: a status label, not a button, sitting in its own Liquid Glass capsule in what was left of the top bar, so it read as a third control. On iOS 26+ the streak item now has no shared glass background (`sharedBackgroundVisibility(.hidden)`, in `StreakToolbarItem`). On a regular iPhone the bar reads streak · Pourfect · one glass group with Gallery and Settings.
- **Result card:** always anchored at the bottom and kept below Close. At the largest text sizes it scrolls instead of covering the close button. The progress ring and the mastery seal grow with Dynamic Type.
- **Pour screen:** Close and Start over are centre-aligned in their row.
- **Launch screen:** a partial `Pourfect-Info.plist` (at the repo root, outside the synchronized folder so it isn't copied as a resource) sets `UILaunchScreen` → `UIColorName = BrandBackground`, so launch shows milk paper or espresso night and never flashes white in dark mode. The rest of the Info.plist is still generated. The display name is set explicitly to "Pourfect".

## 2026-12-01 — No sound: the pour is silent, haptics only

- **What:** Pourfect plays no sound. The recorded pour loop and cup clink (built on `feat/pour-sound`, never merged) were dropped: the author found they didn't sound close to pouring milk and prefers the pour silent with the current haptics. This replaces the sound half of "Haptics and sound" (2026-11-29).
- **Settings:** the Sound switch and its stored `soundEnabled` value are removed. Feedback has one switch, Haptics, with the footer "The pour vibrates with the stream. Pourfect makes no sound."

## 2026-12-01 — Pattern art drawn from real latte art

- **What:** The pictures of each pattern (Gallery tiles locked and started, the mastered stand-in without a picture, the how-to card, the drill guide, DEBUG seed pictures) now come from `PatternArt` (`Pourfect/Gallery/PatternArt.swift`), drawn from real barista photos. Each shows the real structure: nested layers that cup each other, thin brown crema lines between them, ripple rings, rosetta chevron leaves on a spine, the cut-through and its tail. Anatomy and sources: `docs/research/real-latte-art-reference.md`.
- **Why:** The author found the old drawings looked nothing like real latte art (stacked hearts were three hearts in a column, the rosetta a mushroom on a stick). The old shapes had been fitted to what the simulation could pour, not to real art.
- **How-to card:** shows the pattern in milk on the crema instead of a faint outline, so a beginner sees what they're aiming for.
- **Locked tiles:** dark ink, with the inner lines showing, so the pattern is recognizable before it's mastered.
- **Scoring is unchanged for now.** `CanonicalShapes` still drives recognition. It moves to the real art once the simulation can pour these shapes (the drill guide and the score differ until then).
- **Orientation:** the pour frame (point away from the user, at the top of the screen). Whether the Gallery should show the served view (point down, as in photos) is open.
- **Rendering for review:** `scripts/render_pattern_art.swift` (build command at the top of the file) writes milk, locked and guide PNGs per pattern. The reference photos aren't in the repo (some are CC BY-NC).

## 2026-12-03 — Guided two-stage pour

- **What:** Every pour is guided and has two stages. **Stage 1, fill:** tilt the cup and pour high until the fill gauge reaches the pattern's band, then lift. **Stage 2, draw:** level the cup and pour the pattern move by move (pushes, wiggles, drawn lines, and the final quick cut-through), following guide lines drawn on the coffee under the milk. A ring or a moving dot shows where the stream should be. A panel under the cup names the stage, the move, and one sentence on what to do.
- **The art is exact.** Following the guide always draws the pattern's `PatternArt`, revealed move by move. Milk poured off the guide is real simulated milk: stray white that also fills the cup.
- **The score measures the hand**, not the shape: trace 0.45 (how close to the guide), fill 0.15 (stopped in the band), clean 0.25 (no milk off the guide), cut 0.15 (a quick cut-through). If the cup fills before the last move, the pour is "unfinished": it counts for no pattern, and its score is scaled by the share of moves done. One tip names the biggest shortfall. No curve, floor or nudge.
- **Moves follow real technique** (`docs/research/pour-choreography.md`): fill, stop, then draw a little at a time. Lifting near the end of a path finishes it, as a real cut ends with the pitcher rising.
- **Home pours a chosen pattern.** A picker above the cup defaults to the first unmastered pattern in ladder order. Any pick is remembered. Home pours count toward mastery; Gallery Practice drills still don't.
- **Why:** after several days of use the author found the free simulation pour uncomfortable: the simulation can't yet pour the intermediate patterns, so they couldn't be practised. A guided pour that always gives the real shape, and scores how well it was followed, bridges realism and a game.
- **Supersedes:** "Realism bar" (the art is now drawn by the guide, not the simulation; stray milk stays simulated), the pitcher automation in "Pour interaction" (the stage now sets the pour height), "Recognition and scoring implementation choices" (a finished pour counts for its chosen pattern; recognition isn't used), and "patterns unlock only through free pours on Home" (Home now pours the chosen pattern). Recognition (`Pourfect/Recognition/`, except Pattern, PourResult and PourTip) is parked; the pour doesn't use it.
- **Storage:** the score components go into the existing `ScoreBreakdown` columns (shape = trace, symmetry = cut, centering = fill, size = finished share, definition = clean). No migration is needed.

## 2026-12-03 — Free Home pour, Gallery tutorials, 9 patterns

- **What:** a revision of "Guided two-stage pour" after the author tried it.
  - **Home is a free pour.** No pattern picker, no target. Stage 1 is unchanged (tilt, fill high, lift; tilt and onboarding stay as they are), but the gauge shows only how full the cup is, with no band. Stage 2 shows a "Level and draw" cue and nothing else: no guide lines, no ring or dot, no move panel.
  - **Recognition reads the hand, not the foam.** The finger's moves and timing are matched live against every pattern's choreography. The best-matching pattern's art appears move by move, as in the tutorial; milk off the matched moves is simulated stray milk. When the pour ends, the closest match wins: score ≥70 counts toward that pattern's mastery, and fill is scored against that pattern's band (the tip says so). No good match: "Didn't match a pattern — closest to X", which still keeps the streak.
  - **Gallery tiles open the tutorial.** Every tile (locked, started, mastered) opens the step-by-step guided pour: stages, guide lines, ring/dot, move panel (the former Home pour). Mastered tiles keep their detail card; its Practice button becomes Tutorial. Tutorial pours never count toward mastery but keep the streak alive. Tutorial result card: score, one tip, "Tutorials are practice. Pour it on Home to count it.", **Again** / **Done**, no Save to Photos.
  - **First-time hint.** Until the first finished tutorial, one line under the Home pour button, "New here? Learn monk's head first", opens the monk's head tutorial.
  - **9 patterns.** Basic swan is dropped, code included. Saved swan pours stay in the store but show nowhere.
  - **Art redraw.** Ripple heart, simple tulip, winged heart, rosetta and 5-layer tulip are redrawn from reference photos the author picks, in the pour view (point at the top), which stays the orientation everywhere. Their tutorial moves change to fit.
  - **The foam-image recognizer is deleted** (`Pourfect/Recognition/` apart from Pattern, PourResult, PourTip). Hand matching is the only recognition. The fluid simulation stays for stray milk.
- **Why:** the author wants Home as simple as possible: Gallery teaches a pattern step by step, Home tests it freely. Matching the hand against known moves works even though the simulation can't draw intermediate patterns. The swan is too hard to make look good for now.
- **Supersedes:** in "Guided two-stage pour": "Home pours a chosen pattern" and the Home picker; "Gallery tap behavior" (tiles now open the tutorial); "Version 1 pattern set (10)" (now 9); the open Gallery orientation question (pour view everywhere).

## 2026-12-04 — Free Home pour implementation choices

- **How the hand is read:** one `GuidedPourEngine` per pattern runs on the same finger, in a new `free` judging mode (the tutorial mode is unchanged). Free judging is needed because nobody can follow a guide that isn't on screen:
  - tolerance is 1.5× the tutorial's; lifting within 0.3 cup radii of a path's end finishes it;
  - a push counts once held for 60% of its time, and hands over to the next move when the hand moves on;
  - a wiggle counts swings, not a traced zigzag: 60% of the guide's swings (at least 3, each turn at least 0.06 cup radii), in one unbroken run (each turn within 0.8 s, inside the wiggle's band); its trace is the swing width against the guide's. Mostly done and still for 0.4 s hands over;
  - a cut is one stroke: leaving it or lifting short of its end starts it over;
  - once a pattern is complete, more milk is stray for it.
- **Leader (the art on screen):** value = moves done + 0.1·progress share − stray mL / 8 − 0.1·mean deviation. A new leader needs 0.15 more and must hold it for 0.3 s; a finished pattern takes over from an unfinished one. Nothing leads until something is drawn. A leader change crossfades the art over 0.35 s (a radial reveal); Reduce Motion swaps it.
- **End:** a lift after the leader's cut, 2 s lifted after drawing began (drawing begins only with a press after a lift), or a full cup.
- **Verdict:** all moves done first, then more moves done, then more of the current move, then the higher score (when more than 2 points apart), then lower deviation. A match needs a finished pattern scoring ≥40; ≥70 counts through `store.record`. Below 40 or unfinished: "Didn't match a pattern — closest to X", recorded for the streak only. Fill stops at 0.35 at the earliest (lowest band start) and at 0.7 at the latest (highest fill limit); the fill is scored against the matched pattern's band, and the fill tip names it.
- **Known ambiguity:** stacked hearts and the 3-layer tulip share their first moves. A stacked-hearts pour shifted forward reads, honestly, as a 3-layer tulip: its landing spots move onto the tulip's. Not nudged.
- **No title** on the free pour (the calmer option). Tutorials keep "Drill: X" until the tutorial-side rename.

## 2026-12-04 — Gallery tutorials implementation choices

- **A tutorial counts for no pattern.** It keeps the streak, but not mastery, the pour count or the best pour. Before, a drill hit could replace the best pour and started a locked tile ("0 / 3"). A tutorial follows the guide, so its art is always exact: it would replace your own best pour, and a locked tile would change after a lesson. "Pour it on Home to count it" now holds everywhere. No picture is rendered for a tutorial (nothing shows or saves it). Supersedes "a drill hit can still replace the best pour" in "Practice data and rules implementation choices" / "Gallery tap behavior".
- **Storage unchanged:** tutorials use the existing `isDrill` / `drillTargetRaw` columns (no migration). In code the concept is `tutorial`: `PourRequest.Kind.tutorial`, `AppRouter.startTutorial`, `PourRecord.tutorialTarget` / `isTutorial` / `isFinishedTutorial`, `PracticeStore.record(_:tutorialTarget:image:)`.
- **First-time hint state is derived**, not stored: `TutorialHint.isShown(for: pours)` is true until a stored pour is a finished tutorial (a tutorial entry with a pattern). An unfinished tutorial (cup filled before the last move) leaves the hint up. Any pattern's finished tutorial hides it. Old drill pours from before count, so the author's phone may never show it.
- **Titles:** the tutorial's top chip is just the pattern name ("Heart"), the calmer option; VoiceOver hears "Cup of espresso, Heart tutorial". The result card drops the old "Drill: Heart" line (a tutorial always pours its own pattern) and adds "Tutorials are practice. Pour it on Home to count it." under the tip. Unfinished stays "Heart · unfinished".
- **Buttons:** tutorial card: **Again** (primary, wide) and **Done** (bordered, narrower), which closes the pour back to wherever it started (Gallery or Home). The detail card's button and the long-press item read **Tutorial** with a `graduationcap` symbol.
- **Removed as unused:** the "how to pour it" card (`GalleryHowToCard`, `GalleryHowToModel`), `GallerySheet` (the detail card is a plain `sheet(item: Pattern)`), `Pattern.howToPour`, and `DrillGuide` (its image helper moved to `PatternSilhouette`; its tests now cover `PatternArt.guideMask`, the tutorial's outline).
- **Home fill panel:** "Fill" and the gauge in a floating capsule (the same chrome as "Level and draw"), one VoiceOver element "Cup fill, N percent". No instructions; the tutorial keeps its full panel.

## 2026-12-04 — Five patterns redrawn from the author's photos

- **What:** the art redraw from "Free Home pour, Gallery tutorials, 9 patterns". Ripple heart, simple tulip, winged heart, rosetta and 5-layer tulip are redrawn in `PatternArt` to match the author's reference photos, turned into the pour view (point at the top). Monk's head, heart, 3-layer tulip and stacked hearts are unchanged (their fingerprints still match the art from before stages).
  - **Ripple heart:** eight nested round-lobed heart rings around a small solid heart, wide apart in the lobes and converging into the cut's long point (was round rings).
  - **Simple tulip:** a tall, notched heart pushed deep into a broad round base, whose arms rise to the heart's shoulders; the crema gap is wider on the side the heart pushed furthest; long tail.
  - **Winged heart:** a small heart in the cup of seven thin nested wing bands: chevrons under the heart that bend up beside it, rise past its shoulders and curl out toward the rim (was six wider bands).
  - **Rosetta:** a tall fern of fourteen thin leaf pairs on a hairline spine, cradled by the bloom: stripes up both sides (a broad band and a thin one on the right, three thinner on the left) whose ends curl in like waves. The old small end heart is gone, as in the photo.
  - **5-layer tulip:** in the photo's style (fat leaf-like layers, each split down the middle by the cut and joined only at its point), with five layers where the photo has four: a small heart on top, a second heart, three chevrons widening toward the base.
- **Choreography (`PourChoreography`), kept in step with the art's stages (`moveCount` unchanged):**
  - **Rosetta:** a short **Bloom** wiggle (4 swings, drifting forward from 0.08 to 0.28) now comes first; **Wiggle back** follows without a lift (13 swings, 0.28 → −0.66), then the cut. The **Small heart** push is removed: the photo's rosetta has none, and the bloom is what makes the side stripes.
  - **Winged heart:** the wiggle has 7 swings (was 6), one per wing band.
  - **5-layer tulip:** pushes at −0.06, −0.22, −0.39, −0.55, −0.69 (same durations), where the new layers sit.
  - **Cuts** run from just behind the art to its new point: ripple heart −0.48 → 0.84, simple tulip −0.52 → 0.84, winged heart −0.46 → 0.76, rosetta −0.78 → 0.88, 5-layer tulip −0.74 → 0.86.
- **Why:** the author picked the photos; following a tutorial should end on the cup in the photo. Every intermediate stage still looks like the pour partway (round blobs and ripples before the cut).
- **Free pour:** recognition still tells all nine patterns apart; no fixture needed changing (the ripple heart's 9-swing wiggle and the tulips' push counts are unchanged).

## 2026-12-04 — Winged heart, rosetta and 5-layer tulip redrawn again

- **What:** the author approved the ripple heart and simple tulip from "Five patterns redrawn from the author's photos" and rejected the other three: "for winged heart the wing should cover the whole heart", "the rosetta: two layers should cover the whole rosetta", "5 layers tulip not smooth". New references were searched for widely (Bing images in English, Korean, Japanese and Chinese; YouTube, Pinterest, blogs). The picks are in `docs/research/real-latte-art-reference.md`; licenses don't matter, the photos stay out of git and are deleted once the art is approved.
  - **Winged heart:** a solid heart wrapped all round by eight thin nested heart-shaped bands. They rise past the lobes and curl in toward a narrow crema V above the notch (where the stream entered for the push), thinning to fine tips. The cut pulls them into chevrons below the point. (Was seven bands that stopped at the heart's shoulders and curled outward.)
  - **Rosetta:** the fern (a little narrower, so the frame fits) inside two bands that start under its base, run up both sides and curl over the top in round ends beside the tip ("frame rosetta"). The bands are nested hearts whose lobes share a centre, so they arc over evenly. (Was two short crescents beside the upper fern.)
  - **5-layer tulip:** all five layers are smooth round hearts: a small heart, a second heart, a big full heart, then two U bands whose arms end in round tips curling in over the big heart's shoulders. Even crema lines with soft joins; the cut is a hairline that only makes a small V at each layer's bottom. (Was pointed chevrons with kinks and a split down the middle.)
- **Choreography (moves unchanged):** winged heart push at −0.24 (was −0.38), cut −0.42 → 0.78; 5-layer tulip pushes at −0.08, −0.13, −0.2, −0.5, −0.72, where each new blob sits, cut −0.8 → 0.9. The rosetta's moves stay.
- **Why:** the author judges the art against real pours; these follow the new references and the three notes.

## 2026-12-04 — Winged heart is one big heart

- **What:** the author rejected the winged heart from "Winged heart, rosetta and 5-layer tulip redrawn again", judging it by the gallery's locked shadow: "the heart is at the center and the end of the wings are covering the heart so the whole art latte is a heart covered by wings … don't make the wing go outside the heart or the edge not touching the heart". New references are in `.art-refs/wingedheart/` (not in git).
  - **Winged heart:** a solid heart (lobes level with the wing tops) held in seven thin nested wing bands. Every band starts at the shared point below, sweeps up and out round the side, curls back in over its own lobe and **ends against the heart's side**: inner bands low on it, outer bands at its shoulder. The outermost band's outline is one big heart, with the solid heart sitting in its notch. No band runs past the heart or ends in open crema. (Was eight bands closed round the heart, rising past its lobes into a crema V above the notch, with the point far below.)
  - **Before the cut:** the pushed-heart stage draws the same bands with round bottoms (`wingBlob`), already ending on the round heart blob. The wiggle stage is unchanged.
- **Choreography unchanged:** the heart still sits where the push lands (−0.24 in the pour view), and the cut −0.42 → 0.78 still runs from just behind the heart to the end of the tail.
- **Why:** this is the winged heart's whole idea: one heart made of wings, with the solid heart inside.


## 2026-12-04 — Rosetta in a tulip-cup frame

- **What:** after the winged heart, the author sent the rosetta back with two new references in `.art-refs/rosetta/` (not in git): a real pour and a vector drawing. Both show the fern held in a U-shaped cup that comes to a point below it, with horn tips that flick outward beside the upper leaves.
  - **Fern:** nine fuller, pointed leaf pairs (was fourteen thin stripes) on a hairline spine. They are widest low down and rise steeply there, flatter toward the tip, and end in a round bud. No small heart on top: the real pour has none, and adding one would need a push move in the choreography.
  - **Frame:** a thick outer band and a thin inner band, with a crema line between them. Both meet under the fern, run up both sides and end beside its upper leaves: the outer band in horn tips that flick outward, the inner one curling in a little lower. Before the cut the bands are round at the bottom. The cut pulls them into one point with the fern's base, plus a short tail. (Was two bands that curled inward over the top in round caps beside the tip.) The bands are drawn along smooth curves (`PatternArt.Curve`), so each band's width can change along its length.
- **Choreography unchanged:** bloom, wiggle back, cut −0.78 → 0.88. The bud and the frame's point sit inside the cut's ends.
- **Why:** the references show the frame as an open cup around the fern, not a cage closed over it.

## 2026-12-04 — Rosetta traced from the vector reference

- **What:** the author asked for the rosetta to match the vector screenshot in `.art-refs/rosetta/` exactly. Its milk shapes are now traced from that image and stored as outlines in `PatternArt` (`Outline`: a closed polygon with a signed distance). The tracer mirrors the image so both halves match, so the art is symmetric.
  - **Shapes:** a small heart on top; five leaf chevrons (pointed leaves rising out from a V on the axis, widest at the bottom); a thick outer band that hugs the rim and ends in a pointed tip beside the heart; a thin inner band that ends beside the second leaf pair. Both bands come to a point on the axis below the fern.
  - **Supersedes** "Rosetta in a tulip-cup frame": nine leaf pairs and a round bud, horn tips flicking outward, the short tail. The reference has a heart and no tail, so the heart is in and the tail is out.
  - **Stages:** the bloom is unchanged. Before the cut, the same picture has every V pushed up into a round wave, plus a round dot where the heart goes (where the wiggle back ends). The cut makes the V's, the band points and the heart.
  - **Left out:** the reference's lighter-brown shading. The art only draws milk on crema.
- **Choreography unchanged:** bloom, wiggle back, cut −0.78 → 0.88. The heart and the frame's point sit inside the cut's ends.
- **Why:** "make exact like that". Tracing matches the picture more closely than hand-tuned curves.

## 2026-12-05 — 5-layer tulip traced from the author's photo

- **What:** the author sent three new 5-layer tulip photos (`.art-refs/5-layer-tulip/`, not in git) and asked for the art to match them as closely as possible. The art is now traced from the most top-down one (15.31.54): turned so its axis is upright, the tilted cup stretched back to a circle, mirrored so both halves match. The other two show the same design and served as a cross-check.
  - **Shapes (from the top):** a heart; a first leaf pair; a wider second pair; an inner band; a thin outer band whose tips curl in beside the first pair. Every layer comes to a V on the stem, and the stem runs on below the art as a thin tail.
  - **Tracing:** each pixel's milk is judged against the brightest milk near it, so the outer band's thin, dim tips survive. Overlaid on the photo, the edges match except at the dim tips.
  - **Supersedes** "Winged heart, rosetta and 5-layer tulip redrawn again" for this pattern: smooth round hearts in two U bands with a hairline cut.
  - **Stages:** after each push, the layers already poured show as their bands and the newest is a round blob. Until the cut, each V is still a round wave. The cut makes the V's, the stem and the tail.
- **Choreography:** the pushes move to where each new blob sits: 0.2, 0.26, 0.19, −0.12, −0.54 (durations and texts unchanged). The cut stays −0.8 → 0.9.
- **Outlines read from a grid:** `Outline` (used by the rosetta and now this pattern) used to walk every segment for every pixel. In the Debug build the author runs on the phone, the art then took about a minute to appear (75 s for this pattern, 47 s for the rosetta, on a Mac). Each outline is now built once into a signed-distance grid (0.003 cup radii) and sampled bilinearly. Its data sits behind plain pointers, so the art's threads don't queue on array reference counts. Both build in about 0.1 s, plus about 0.15 s once per launch. The rosetta looks the same; its fingerprint changed slightly.
- **Why:** "match exact same as close as possible to those". Tracing matches a picture more closely than hand-tuned shapes.

## 2026-12-05 — Repo cleanup

- **What:** the reference photos (`.art-refs/`) and the "Author's picks" table are deleted; `PatternArt` is the only reference for the art from now on. If a pattern needs another redraw, the author sends a new photo for that round. Also removed from git: `docs/prototype/`, `docs/brand/`, `docs/screens/` (session screenshots) and `docs/research/skills-candidates.md`. The README screenshots live in `docs/screenshots/`, and only those four are kept. Session screenshots go in the scratchpad, not in git.
- **Why:** the author asked to clear everything temporary and keep the project as small as possible. Old screenshots went stale with every redraw, and git history keeps them anyway.

## 2026-12-05 — Home pours the picked pattern, guided

- **What:** Home has a pattern picker again, above the cup. The cup starts a guided pour of the picked pattern with the full tutorial guidance (fill band on the gauge, guide lines, ring and dot, move panel), and a finished pour of 70 or more counts toward that pattern's mastery. Tutorials stay as they are and count for no pattern. The pick is remembered (`home.pattern`); the default is the first unmastered pattern in ladder order. The first-time hint stays. The free pour is parked, not deleted: `Pourfect/Pour/Free/`, `.free` judging and their tests stay, and only `-startPour free` (DEBUG) opens it.
- **Picker:** a system `Menu` with one `Section` per tier and a `Toggle` row per pattern, so the system draws the checkmark in its own column and every row lines up. Rows show only the pattern name: no status icon (the old picker put a checkmark or seal icon on some rows only, which indented them unevenly) and no progress subtitle (the author found it made the menu too long). The chosen pattern's progress ("2 of 5 good pours" / "Mastered") shows under the menu's label on Home. A `Picker` inside the `Menu` was tried first, but it flattened the Sections.
- **Why:** the author found the free Home pour confusing because you don't know what you're pouring. Home should always know the pattern, and following the clues should draw it, as in the tutorial.
- **Supersedes:** the Home half of "Free Home pour, Gallery tutorials, 9 patterns". The Gallery tutorials half still holds.

## 2026-12-05 — Swift-only repo

- **What:** `scripts/render_pattern_art.sh` is deleted. It only ran `swiftc` on `scripts/render_pattern_art.swift`, so the build command now sits at the top of that file. The repo has no shell scripts: helper tools are Swift files with their run command in the header.
- **Why:** the author wants GitHub to report the repo as 100% Swift.

## 2026-12-05 — Dead-code cleanup

- **What:** everything the app no longer reaches is deleted, about 4,000 lines:
  - **The parked free pour:** `Pourfect/Pour/Free/`, `.free` judging in `GuidedPourEngine`, DEBUG `-startPour free`, `AppRouter.startFreePour`, the free-pour tips, and their tests.
  - **The old input pipeline:** `PourInputDebugView` (only its preview opened it), `PourSession`, `PourEnd`/`PourEndDetector`, `GestureLogger`/`GestureLog`, `PourHapticCueMapper`, `DebugStepDriver`, `PitcherController` (its stream radius moved to `JetModel`), and the `PourTuning` fields only they read.
  - **Helpers only tests called:** `GalleryReveal`, `PatternArt.moveCount`, `AppRouter.popToHome`, and others.
- **Also:** the merged branches are deleted, so only `main` remains. `PourfectTests` now depends on the app target, so a build on fresh DerivedData no longer fails with "Unable to resolve module dependency".
- **Kept:** the debug tilt pad, `ScriptedStepSource`, `PourDebugTools` and the other launch arguments (used for verification), `Brand.milk` (part of the brand palette), `MasteryOutcome.countedTowardMastery` (a mastery rule under test), and the `.art-refs/` ignore line (guards against committing reference photos).
- **Saved pours:** they keep the tip text the user saw. A tip kind that no longer exists reads as "follow the guide". The stored format is unchanged.
- **Why:** the author asked to clean out everything unused. Git history keeps a copy of the removed code.
- **Supersedes:** "the free pour is parked" in "Home pours the picked pattern, guided". Older entries that mention the removed types are history.
