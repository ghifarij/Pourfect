# Progress

Session-by-session history is in git (`git log docs/PROGRESS.md`) and in `docs/DECISIONS.md`. This file keeps only where things stand and what comes next.

## Dead-code cleanup (`chore/cleanup`, 2026-12-05)

- **Removed:** about 4,000 lines nothing reached: the parked free pour (`Pourfect/Pour/Free/`, `.free` judging, `-startPour free`), the old input pipeline (`PourInputDebugView`, `PourSession`, `GestureLogger`, `PourHapticCueMapper`, `PitcherController`, and more), helpers only tests used, and their tests. See DECISIONS "Dead-code cleanup".
- **Build:** `PourfectTests` now depends on the app target, so a fresh build no longer fails. All merged branches are deleted; only `main` is left.
- **Verified:** a build on fresh DerivedData has no warnings, and all 425 unit tests pass.

## Repo cleanup and README (`feat/guided-pour`, 2026-12-05)

- **Removed:** the reference photos (`.art-refs/`) and the "Author's picks" table in `docs/research/real-latte-art-reference.md`; `docs/prototype/`, `docs/brand/`, `docs/screens/` and `docs/research/skills-candidates.md`; old session scratchpads; the merged local branches `feat/haptics-toggle` and `feat/real-pattern-art`. `PatternArt` is now the only reference for the art. See DECISIONS "Repo cleanup".
- **README:** new, in the same shape as the author's other app READMEs, with four fresh Simulator screenshots in `docs/screenshots/` (Home, a rosetta tutorial mid-pour, its result card at 83, the Gallery).
- **Verified:** the build passes, all 554 unit tests pass.

## Where things stand

**Start here next session:** PRs #9 (Home picker) and #10 (Swift-only repo) are merged. The cleanup PR (`chore/cleanup`) waits for the author. Make revisions on `chore/cleanup`; later work branches from `main` (no stacked PRs).

- **Home pours the picked pattern, guided:** a pattern menu above the cup; the pour has the full tutorial guidance and counts toward that pattern's mastery. The free pour is deleted.
- **Gallery tutorials:** locked and started tiles open a guided two-stage pour (`Pourfect/Pour/Guided/`): fill high to the gauge's band and lift, then draw move by move along guide lines. Tutorials keep the streak but count for no pattern. Home shows "New here? Learn monk's head first" until the first finished tutorial.
- **Pattern art:** all 9 patterns are drawn in `Pourfect/Gallery/PatternArt.swift`. The author approved ripple heart and simple tulip; winged heart, rosetta (traced from a vector reference) and 5-layer tulip (traced from a photo) wait for the author's judgement. `scripts/render_pattern_art.swift` renders every pattern to PNGs for review (build command at the top of the file).
- **App shell:** onboarding, Home with streak, Gallery with mastery, Settings (reminders, Haptics), result card with Save to Photos. No sound.
- **Debug launch arguments:** `-startPour home:<pattern rawValue>` opens a Home pour; `-startPour <pattern rawValue>` (e.g. `heart`, `rosetta`, `fiveLayerTulip`) opens a tutorial; `-pourDebugTools YES` adds the live readout (fill, move, progress, stray milk, FPS); `-seedPractice YES` seeds sample practice data.
- **Tests:** 425 fast unit tests pass. UI tests wait until the author approves everything.
- **Watch on device:** in the Simulator, FPS drops to about 36–47 while pouring with the art layer (60 when idle).

## Needs the author

- **Judge the art:** winged heart, rosetta and 5-layer tulip in the Gallery and at the end of their tutorials.
- **Try the pour on the iPhone 15:**
  1. Connect the phone, unlock it, pick it as the run destination in Xcode, and run.
  2. Hold the phone like a cup, tap **Set level**, and pour: hold a finger below the cup centre until the fill reaches the band while tilted, level the phone, then draw.
  3. Does the fill → lift → level → draw rhythm feel natural? Are the guide lines and the ring readable? Is the tolerance forgiving enough, and does the score feel fair? Does picking a pattern on Home and following the clues feel clear?
  4. Report FPS and p95 from the stats panel after about 60 s of pouring.
- **Judge the rest on the phone:** the haptics, the mastery moment and Gallery reveal, how much of the cup the result card covers, and Save to Photos.

## Next

1. **The author tries the pour on the iPhone 15**, then tune tolerances, push durations and the fill band from that feedback.
2. **Performance, if the device check needs it:** bake each move's art into one texture so the shader samples less.
3. **Author decisions pending:** Gallery orientation (pour view or served view).
4. The device check on the iPhone XR.
5. **UI tests,** only after the author approves everything (the very last step).
