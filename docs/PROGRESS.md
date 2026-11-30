# Progress

## Current state (2026-11-30)

- **Step 1 (pour prototype) is in review** on `feat/pour-prototype` (PR #2), waiting for the author's iPhone 15 check.
  - **Input half (done):** tilt with level calibration, the finger stream offset about 44 pt above the fingertip, the automatic pitcher (high → low at about 50% fill and under 25° tilt), the jet model (ρv² float/sink), cut-through detection, the gesture log, Core Haptics, and a haptic–gyro probe. 113 fast tests.
  - **Simulation half (done, first pass):** a 2.5D Metal surface solver (256² velocity, 1024²/512² materials), a modal bulk/tilt model, and rendering of crema, foam, the ceramic cup, specular highlights and the meniscus. Scripted monk's head, heart and rosetta pours. Screenshots are in `docs/prototype/`.
  - **Integration (done):** `PourPrototypeScreen` is the app's root for now. A real finger pour in the Simulator works end to end: fill rises, the pitcher drops, foam blooms, and a fast swipe makes a heart.
  - **Realism pass (first round done):** the crema is calm and even (hazelnut with fine flecks, a darker ring at the wall). The heart is clean. The rosetta folds real leaves out of the sweep, but it still reads as a wing or fan: the lower trunk is swept away, it's too small, and the cut leaves two curls at the base. Further rosetta tuning waits for real finger input from the device check.
- **Step 2 (recognition and scoring) is built** on `feat/recognition-scoring`, stacked on the step 1 branch. No PR yet.
  - Pattern catalog (10 patterns, tiers, thresholds), a pure recognizer and scorer (`Pourfect/Recognition/`), reference-pour fixtures for all 10 patterns, and pour-end detection.
  - The prototype screen shows a minimal result overlay: name or "Unrecognized — closest to X", score with band, one tip, **Pour again**. See `docs/prototype/result-heart.png`.
  - Honest scores on the sim references: clean monk's head, heart, simple tulip 100; 3-layer tulip 93; 5-layer tulip 85; stacked hearts 80; winged heart 76. The rosetta (42) and swan (43) are recognized, but the sim can't draw them well yet. The ripple heart isn't recognized until the sim draws visible ripples. Muddy pours are unrecognized, 36–41.
  - Each pattern's structure must show in the foam (wing pockets, ripples, mirrored leaves, swan neck). Ragged blobs captured in the Simulator are regression fixtures.
  - Details are in DECISIONS "Recognition and scoring implementation choices".
- **Step 3 data and rules layer is built** on `feat/app-core`, stacked on the step 2 branch.
  - `Pourfect/Practice/`: pure mastery, streak (earned rest days) and reminder-plan rules; SwiftData `PourEntry` in a versioned schema; `PracticeStore`; `PracticeSettings` (UserDefaults); `ReminderScheduler`.
  - Edge cases are in DECISIONS "Practice data and rules implementation choices".
- **Step 3 screens, part 1, are built** on `feat/app-core`. There is no PR yet.
  - Brand tokens (asset colours, light and dark, serif titles), navigation (`AppRouter`), Home, the pour screen (DEBUG tools hidden behind a long-press), the result card (progress ring, mastery moment, Save to Photos), the drill guide seam, Settings and two-step onboarding.
  - Verified in the Simulator (iPhone Duo):
    - fresh install → onboarding → Home → pour (tilt pad) → "Heart 99 Excellent, Heart 1 / 3" → Save to Photos (add-only prompt, saved) → Pour again → Close → Home ("1-day streak, Poured today") → Settings → Gallery placeholder;
    - dark mode, AX large text on Home, Settings and the result card, VoiceOver labels in the hierarchy, and a heart drill with its guide.
  - Screenshots are in `docs/screens/`.
  - Details are in DECISIONS "App shell and screens implementation choices".
  - **The Gallery is a placeholder** (`Pourfect/Gallery/GalleryView.swift`), to be built in part 2. It starts a drill with `router.startDrill(pattern)`.
- 443 fast tests through the Xcode MCP: 440 pass, 3 expected failures (the ripple heart sim gap, marked `withKnownIssue`).

## Needs the author

- **Run on the iPhone 15:**
  1. Connect the phone, unlock it, and pick it as the run destination in Xcode.
  2. Run.
  3. Hold the phone like a cup, tap **Set level**, and pour: hold a finger below the cup centre until about half full while tilted, level the phone, then draw.
- **Run the haptic–gyro probe:** the waveform button. Keep the phone still for about 7 s, once on a table and once in your hand.
- **Judge the result on the phone:** does the pour end at the right moment (lift after the cut)? Do real-finger pours get recognized and scored fairly? Are the tips useful?
- **Judge the screens on the phone:** whether Set level in onboarding feels right held like a cup; whether the Haptics switch silences the pour; the mastery haptic and seal on the third heart; how much of the cup the result card covers; Save to Photos; and whether the cut-through speed feels natural.
- **Report:** how it feels (realism, stream offset, haptics), plus the FPS / p95 / thermal numbers from the stats panel after about 60 s of pouring.

## Next

1. The author's device check on iPhone 15 (then XR), then tune the rosetta, swan wing and ripples to real input (the ripple heart can't be recognized until ripples show). Re-export the reference fixtures after sim changes (`-exportReferencePours YES`).
2. The author squash-merges the step 1 PR, then the step 2 PR.
3. Recalibrate recognition thresholds against real-finger pours if the device check shows misreads.
4. Step 3 part 2: the Gallery (tiles with `ProgressRing`, best pour from `store.entry(id:)?.image`, a detail card with Practice → `router.startDrill`, locked "how to pour it" cards).
5. Step 4: brand polish, then UI tests (only at the end).
