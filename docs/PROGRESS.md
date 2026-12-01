# Progress

## Current state (2026-12-01)

- **No sound (2026-12-01):** the pour sound experiment was dropped unmerged; the app is silent with haptics only. Settings → Feedback now has just the Haptics switch (the Sound switch and `soundEnabled` are gone). See DECISIONS "No sound".
- **Pattern art redrawn from real latte art** (step 1 of the art fix, `feat/real-pattern-art`). Gallery, how-to card and drill guide use `PatternArt`. See DECISIONS "Pattern art drawn from real latte art".
- **The simulation can't pour intermediate patterns yet.** Even scripted perfect pours give beads instead of nested tulip layers, a mushroom instead of a rosetta, and no ripples. That makes Tier 2+ unpractisable, so it is now the top priority.
- **Steps 1–3 are merged to `main`** (PR #2 = step 1; PR #4 = steps 2 and 3, because the stacked PR #3 landed on the old step 1 branch). The feature branches are deleted. The iPhone 15 check is still pending.
- **Step 4, brand polish, is built** on `feat/brand-polish`. That covers the app icon (light, dark and tinted, rendered by `scripts/render_app_icon.swift`; concepts in `docs/brand/`), the launch background, the display name, and a consistency pass over every screen (contrast-checked tokens, shared button, card and capsule styles, the streak toolbar fix, and Dynamic Type on the result card). See DECISIONS "Brand polish pass". UI tests wait until the author approves everything.
- **Step 1 (pour prototype):**
  - **Input half (done):** tilt with level calibration, the finger stream offset about 44 pt above the fingertip, the automatic pitcher (high → low at about 50% fill and under 25° tilt), the jet model (ρv² float/sink), cut-through detection, the gesture log, Core Haptics, and a haptic–gyro probe. 113 fast tests.
  - **Simulation half (done, first pass):** a 2.5D Metal surface solver (256² velocity, 1024²/512² materials), a modal bulk/tilt model, and rendering of crema, foam, the ceramic cup, specular highlights and the meniscus. Scripted monk's head, heart and rosetta pours. Screenshots are in `docs/prototype/`.
  - **Integration (done):** A real finger pour in the Simulator works end to end: fill rises, the pitcher drops, foam blooms, and a fast swipe makes a heart.
  - **Realism pass (first round done):** the crema is calm and even (hazelnut with fine flecks, a darker ring at the wall). The heart is clean. The rosetta folds real leaves out of the sweep, but it still reads as a wing or fan: the lower trunk is swept away, it's too small, and the cut leaves two curls at the base. Further rosetta tuning waits for real finger input from the device check.
- **Step 2 (recognition and scoring):**
  - Pattern catalog (10 patterns, tiers, thresholds), a pure recognizer and scorer (`Pourfect/Recognition/`), reference-pour fixtures for all 10 patterns, and pour-end detection.
  - The prototype screen shows a minimal result overlay: name or "Unrecognized — closest to X", score with band, one tip, **Pour again**. See `docs/prototype/result-heart.png`.
  - Honest scores on the sim references: clean monk's head, heart, simple tulip 100; 3-layer tulip 93; 5-layer tulip 85; stacked hearts 80; winged heart 76. The rosetta (42) and swan (43) are recognized, but the sim can't draw them well yet. The ripple heart isn't recognized until the sim draws visible ripples. Muddy pours are unrecognized, 36–41.
  - Each pattern's structure must show in the foam (wing pockets, ripples, mirrored leaves, swan neck). Ragged blobs captured in the Simulator are regression fixtures.
  - Details are in DECISIONS "Recognition and scoring implementation choices".
- **Step 3, data and rules layer:**
  - `Pourfect/Practice/`: pure mastery, streak (earned rest days) and reminder-plan rules; SwiftData `PourEntry` in a versioned schema; `PracticeStore`; `PracticeSettings` (UserDefaults); `ReminderScheduler`.
  - Edge cases are in DECISIONS "Practice data and rules implementation choices".
- **Step 3, screens part 1:**
  - Brand tokens (asset colours, light and dark, serif titles), navigation (`AppRouter`), Home, the pour screen (DEBUG tools hidden behind a long-press), the result card (progress ring, mastery moment, Save to Photos), the drill guide seam, Settings and two-step onboarding.
  - Verified in the Simulator (iPhone Duo):
    - fresh install → onboarding → Home → pour (tilt pad) → "Heart 99 Excellent, Heart 1 / 3" → Save to Photos (add-only prompt, saved) → Pour again → Close → Home ("1-day streak, Poured today") → Settings → Gallery placeholder;
    - dark mode, AX large text on Home, Settings and the result card, VoiceOver labels in the hierarchy, and a heart drill with its guide.
  - Screenshots are in `docs/screens/`.
  - Details are in DECISIONS "App shell and screens implementation choices".
- **Step 3, the Gallery (part 2):**
  - `Pourfect/Gallery/`: all 10 patterns grouped by tier; locked silhouettes, started tiles with a ring and "2 / 5", mastered tiles with your own best pour and its date; a once-per-pattern reveal (Reduce Motion: a crossfade); the detail card (Practice → drill, Share); the long-press menu (Practice / Save to Photos / Share); the "how to pour it" card for everything else; a milk-shape fallback when no picture was stored.
  - Verified in the Simulator (iPhone Duo, seeded with `-seedPractice YES`): Home → Gallery → back; the reveal plays once and not after a relaunch; started tile → how-to card; mastered tile → detail card → Share sheet (Save Image offered) → Practice opens "Drill: Heart" → Close returns to the Gallery; long-press → Save to Photos (add-only prompt, "Saved to Photos."); the picture-less fallback; dark mode; AX Extra Large (one column, stats and steps reflow); VoiceOver labels in the hierarchy; the Reduce Motion crossfade.
  - Screenshots: `docs/screens/gallery.png`, `gallery-dark.png`, `gallery-large-type.png`, `gallery-detail.png`, `gallery-how-to.png`. The pictures in them are DEBUG stand-ins, not simulated pours.
  - Details are in DECISIONS "Gallery implementation choices".
- 465 fast tests through the Xcode MCP: 462 pass, 3 expected failures (the ripple heart sim gap, marked `withKnownIssue`).

## Needs the author

- **Run on the iPhone 15:**
  1. Connect the phone, unlock it, and pick it as the run destination in Xcode.
  2. Run.
  3. Hold the phone like a cup, tap **Set level**, and pour: hold a finger below the cup centre until about half full while tilted, level the phone, then draw.
- **Run the haptic–gyro probe:** the waveform button. Keep the phone still for about 7 s, once on a table and once in your hand.
- **Judge the result on the phone:** does the pour end at the right moment (lift after the cut)? Do real-finger pours get recognized and scored fairly? Are the tips useful?
- **Judge the Gallery on the phone:** master a pattern for real, then open the Gallery: does the reveal (ring closes, then your pour appears) feel earned and quiet enough? Do real cup pictures sit well in the tile cups? Is the silhouette dark enough to read on the crema but still "locked"? Try Share → Save Image and the long-press menu.
- **Judge the screens on the phone:** whether Set level in onboarding feels right held like a cup; whether the Haptics switch silences the pour; the mastery haptic and seal on the third heart; how much of the cup the result card covers; Save to Photos; and whether the cut-through speed feels natural.
- **Report:** how it feels (realism, stream offset, haptics), plus the FPS / p95 / thermal numbers from the stats panel after about 60 s of pouring.

## Next

1. **Step 2, the simulation:** make *push* (new foam shoves older foam outward into a crescent with a thin crema line) and *wiggle* (tight folded bands for ripples and rosetta leaves) work. Prove each pattern with a scripted perfect pour that looks like its `PatternArt`, in learning order: heart → ripple heart → simple tulip → rosetta → 3-/5-layer tulip, stacked hearts → swan. Then a "watch it poured" demo on the how-to card is possible.
2. **Step 3, scoring:** move recognition templates from `CanonicalShapes` to `PatternArt` once the sim can pour them; re-export reference fixtures (`-exportReferencePours YES`).
3. Author decisions pending: Gallery orientation (pour view vs. served view); drop the loose swoosh under the rosetta.
4. The author's device check on iPhone 15 (then XR).
5. UI tests, only after the author approves everything (the very last step).
