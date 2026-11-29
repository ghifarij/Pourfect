# Progress

## Current state (2026-11-30)

<<<<<<< HEAD
- **Step 1 (pour prototype) is in progress** on `feat/pour-prototype`. This branch is stacked on PR #1 and gets rebased onto `main` after #1 is squash-merged.
  - **Input half (done):** tilt with level calibration, the finger stream offset about 44 pt above the fingertip, the automatic pitcher (high → low at about 50% fill and under 25° tilt), the jet model (ρv² float/sink), cut-through detection, the gesture log, Core Haptics, and a haptic–gyro probe. 113 fast tests.
  - **Simulation half (done, first pass):** a 2.5D Metal surface solver (256² velocity, 1024²/512² materials), a modal bulk/tilt model, and rendering of crema, foam, the ceramic cup, specular highlights and the meniscus. Scripted monk's head, heart and rosetta pours. Screenshots are in `docs/prototype/`.
  - **Integration (done):** `PourPrototypeScreen` is the app's root for now. A real finger pour in the Simulator works end to end: fill rises, the pitcher drops, foam blooms, and a fast swipe makes a heart.
  - **Realism pass (in progress):** calmer crema (it currently looks like marbled wood) and rosetta leaves (no distinct leaves yet).
- All 114+ fast tests pass through the Xcode MCP.

## Needs the author

- **Run on the iPhone 15:**
  1. Connect the phone, unlock it, and pick it as the run destination in Xcode.
  2. Run.
  3. Hold the phone like a cup, tap **Set level**, and pour: hold a finger below the cup centre until about half full while tilted, level the phone, then draw.
- **Run the haptic–gyro probe:** the waveform button. Keep the phone still for about 7 s, once on a table and once in your hand.
- **Report:** how it feels (realism, stream offset, haptics), plus the FPS / p95 / thermal numbers from the stats panel after about 60 s of pouring.

## Next

1. Finish the realism pass, then the author's device check on iPhone 15 (then XR).
2. Open the step 1 PR.
3. Step 2: recognition and scoring, with fast tests.
4. Step 3: Home, Gallery, Settings, onboarding, streak, reminders.
5. Step 4: brand polish, then UI tests (only at the end).
=======
- The grilling session is done, and every decision is in `docs/DECISIONS.md`.
- Research: `docs/research/latte-art-simulation.md`, `engagement-psychology.md`, `skills-candidates.md`.
- Project: iOS 18 minimum, iPhone only, SwiftUI template (no app code yet).
- Tooling: 6 project skills installed, Xcode MCP configured in `.mcp.json`.
- Git: `main` is pushed to private `origin`. Work happens on branches → PR → the author squash-merges.

## Needs the author

- In Xcode → Settings → Intelligence, set "Allow External Agents to Use Xcode Tools" to **Always**, then restart Claude Code so the `xcode` MCP loads.
- Add a free Apple ID as the signing Team (Xcode → Settings → Accounts; target → Signing & Capabilities) to run builds on the iPhone 15.

## Next

1. **Step 1: Pour prototype** (branch `feat/pour-prototype`). Metal surface simulation + tilt + finger stream (offset above the fingertip) + rendering + haptics-vs-gyro test, on one screen. Target: smooth on iPhone 15.
2. Step 2: recognition and scoring + fast tests.
3. Step 3: Home, Gallery, Settings, onboarding, streak, reminders.
4. Step 4: brand polish, then UI tests (only at the end).
>>>>>>> origin/main
