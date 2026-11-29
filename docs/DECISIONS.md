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

## 2026-11-29 — Realism bar: it must feel like pouring real milk

- **What:** The pour is a real-time fluid simulation that looks and behaves like steamed milk going into espresso: crema/microfoam layering, sinking vs. floating, push-through and cut-through, tilt-driven flow. No cartoon or pre-drawn shapes. What appears in the cup is the result of what the user's hand did. No excuses on realism.
- **Why:** The app is only useful for practice if the feel carries over to a real cup. Research: `docs/research/latte-art-simulation.md`.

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

- **What:** Continuous pour haptics that scale with flow, a "settle" when foam starts floating, a tap on the cut-through. Recorded pour audio that follows the stream, plus a cup clink. Each has its own toggle in Settings.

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

- **What:** Reminder on/off + time, Haptics on/off, Sound on/off, Cup hand (left/right), Recalibrate tilt. Nothing else.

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
<<<<<<< HEAD

## 2026-11-30 — Pour prototype implementation choices

- **Bulk/tilt layer is a modal model, not shallow water.** Fill height comes from an ellipsoidal bowl volume. Tilt keeps the surface level in the world. Slosh is the cup's first sloshing mode (about 3 Hz, damped), and spin adds swirl. **Why:** it's stable, deterministic and has the correct slosh frequency, at a fraction of the cost. Revisit if slosh looks wrong on a real device.
- **Float vs. sink uses impact pressure ρv² against a 750 Pa foam-retention threshold**, blended over ±35%. The stream area cancels out because the foam's holding force scales with the same area. In practice everything floats below about 2.5 cm and dives above about 5 cm, and around 3.7 cm the pour is muddy.
- **`floatFraction` is a share, not a literal volume.** White foam builds through an effective 22 mm foam layer thickness, so the art grows at a realistic rate.
- **Shaders are compiled at runtime with `mathMode = .safe`** so results are deterministic. They can move to a `.metal` file once `MTL_FAST_MATH` is set to NO.
- **The foam catch haptic fires once per pour.** The landing point is kept inside 0.97 of the rim.
- **In the Simulator, a sticky tilt pad stands in for motion.** The Simulator has only one pointer, and you need it to pour.
=======
>>>>>>> origin/main
