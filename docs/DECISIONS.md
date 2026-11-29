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

- **What:** Mastered pattern → a drill pour for that exact pattern, with a faint guide outline, scored on how closely it matches. A different pattern counts as a miss. No new unlock, but a higher score can replace your best pour. Locked silhouette → a "how to pour it" card (the moves in order), no target pour. Patterns unlock only through free pours on Home.
- **Why:** Drills keep mastered patterns useful, and beginners need to know what moves make a tulip.

## 2026-11-29 — Open ladder, no gating

- **What:** Any pattern counts toward mastery whenever you pour it, from day one. Tiers only organize the gallery.
- **Why:** Gating would punish people who already pour well.

## 2026-11-29 — Version 1 pattern set (12)

- **What:** Tier 1: Monk's head, Heart, Ripple heart. Tier 2: Simple tulip, Winged heart, Rosetta. Tier 3: Stacked tulip (3-layer), Multi-layer tulip (5-layer), Stacked hearts, Basic swan. Tier 4: Winged rosetta, Swan with ripple base.
- **Deferred:** Phoenix, Peacock, Scorpion, Multi-rosetta, inverted/vortex tulip, all of Tier 5, etching/3D/stencils.

## 2026-11-29 — Platform

- **What:** iPhone only, portrait. Minimum iOS 18. iOS 26+ features (for example Liquid Glass) are used behind `#available`, with iOS 18 fallbacks. Data is saved on the device with SwiftData. No account, no iCloud for now.

## 2026-11-29 — Daily habit: streak + at most one reminder a day

- **What:** Home shows a streak (consecutive days with at least one pour). An optional reminder fires at most once a day, and only if the user hasn't poured yet that day. Reminders can be turned on or off in Settings.
- **Timing:** a fixed time set in Settings (default 7:00 PM). The app schedules the next 7 days of reminders ahead of time and removes today's as soon as the user pours (iOS can't check conditions when a notification fires).
- **Permission:** asked during onboarding, with an explanation first.

## 2026-11-29 — What counts

- **What:** Any finished pour keeps the streak alive. Only pours scoring ≥70 ("Good") count toward a pattern's mastery. Lower-scoring pours still show the pattern and score.
- **Why:** The streak rewards showing up, and mastery rewards quality.

## 2026-11-29 — Onboarding on first launch

- **What:** A first-launch onboarding flow. It includes the notification permission ask (with an explanation). The rest of its contents are open.

## 2026-11-29 — Haptics and sound

- **What:** Continuous pour haptics that scale with flow, a "settle" when foam starts floating, a tap on the cut-through. Recorded pour audio that follows the stream, plus a cup clink. Each has its own toggle in Settings.

## 2026-11-29 — Pour end and result card

- **What:** A pour ends when the user lifts their finger after the cut-through, or when the cup is full. The result card shows the recognized pattern, the score plus one tip, and mastery progress (and plays the reveal when a pattern is mastered). Buttons: **Pour again** (primary, largest) and **Save to Photos**. A discard/reset control during the pour starts over without counting.

## 2026-11-29 — Brand: Pourfect, warm café, restrained

- **What:** Name stays Pourfect. Espresso browns, crema gold, milk white. SF Pro for body text (Dynamic Type), a serif only for the app name and pattern titles. Light and dark mode follow the system setting.

## 2026-11-29 — Personas

- **Home enthusiast (primary, the author):** drinks coffee daily and has no espresso machine or pitcher (microwaved milk + frother, Rok-style manual espresso). Has never poured latte art. Wants it to be **fun**.
- **Professional barista:** currently practices with soapy water to avoid wasting milk. Wants **realistic, efficient practice** that transfers to a real cup.
- **Implication:** the physics is equally realistic for both. Onboarding, how-to cards and encouragement serve the beginner. Drills and rigorous scoring serve the pro.

## 2026-11-29 — Make it game-like and habit-forming

- **What:** The app should feel like a game you want to come back to. Mechanics come from the engagement psychology research (`docs/research/engagement-psychology.md`), staying on the humane side (no guilt or shame patterns).

## 2026-11-29 — Repo

- **What:** Git repo on `main`, remote `origin` = private GitHub repo `ghifarij/Pourfect`. It becomes public before the portfolio application. GitHub Actions CI (build + fast tests) gets added early.
