# Progress

## Current state (2026-11-30)

- **Step 1 (pour prototype) is in review** on `feat/pour-prototype` (PR #2), waiting for the author's iPhone 15 check.
  - **Input half (done):** tilt with level calibration, the finger stream offset about 44 pt above the fingertip, the automatic pitcher (high → low at about 50% fill and under 25° tilt), the jet model (ρv² float/sink), cut-through detection, the gesture log, Core Haptics, and a haptic–gyro probe. 113 fast tests.
  - **Simulation half (done, first pass):** a 2.5D Metal surface solver (256² velocity, 1024²/512² materials), a modal bulk/tilt model, and rendering of crema, foam, the ceramic cup, specular highlights and the meniscus. Scripted monk's head, heart and rosetta pours. Screenshots are in `docs/prototype/`.
  - **Integration (done):** `PourPrototypeScreen` is the app's root for now. A real finger pour in the Simulator works end to end: fill rises, the pitcher drops, foam blooms, and a fast swipe makes a heart.
  - **Realism pass (first round done):** the crema is calm and even (hazelnut with fine flecks, a darker ring at the wall). The heart is clean. The rosetta folds real leaves out of the sweep, but it still reads as a wing or fan: the lower trunk is swept away, it's too small, and the cut leaves two curls at the base. Further rosetta tuning waits for real finger input from the device check.
- All 152 fast tests pass through the Xcode MCP.

## Needs the author

- **Run on the iPhone 15:**
  1. Connect the phone, unlock it, and pick it as the run destination in Xcode.
  2. Run.
  3. Hold the phone like a cup, tap **Set level**, and pour: hold a finger below the cup centre until about half full while tilted, level the phone, then draw.
- **Run the haptic–gyro probe:** the waveform button. Keep the phone still for about 7 s, once on a table and once in your hand.
- **Report:** how it feels (realism, stream offset, haptics), plus the FPS / p95 / thermal numbers from the stats panel after about 60 s of pouring.

## Next

1. The author's device check on iPhone 15 (then XR), then tune the rosetta and feel to real input.
2. The author squash-merges the step 1 PR.
3. Step 2: recognition and scoring, with fast tests.
4. Step 3: Home, Gallery, Settings, onboarding, streak, reminders.
5. Step 4: brand polish, then UI tests (only at the end).
