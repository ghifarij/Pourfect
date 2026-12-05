# Progress

## 5-layer tulip traced from the author's photo (`feat/guided-pour`, 2026-12-05)

The author sent three 5-layer tulip photos (`.art-refs/5-layer-tulip/`) and asked for the art to match them. See DECISIONS "5-layer tulip traced from the author's photo".

- **Art:** traced from the most top-down photo, turned upright, the cup made round again, mirrored: a heart, two leaf pairs, an inner band, a thin outer band with curled tips, and a stem tail. Before the cut, each poured layer is its band, the newest is a round blob, and the V's are waves.
- **Tutorial:** pushes at 0.2, 0.26, 0.19, −0.12, −0.54, where each new blob sits; cut unchanged.
- **Speed fix (also the rosetta):** traced outlines are read from a distance grid. In a Debug build the art had taken about a minute to appear on the pour screen; now it is there at once.
- **Verified:** all 554 unit tests pass (new 5-layer tulip and rosetta fingerprints), and the build has no warnings. In the Simulator (iPhone Duo), the tutorial (`-startPour fiveLayerTulip`) showed the guide from the first push, poured end to end, scored 85 and ended on the new art (`docs/screens/art-five-layer-tulip.png`; the result card covers the heart).
- **For the author to judge:** the art against the photos, especially the outer band's curled tips and the leaf shapes, which keep a little of the photo's unevenness.

## Rosetta traced from the vector reference (`feat/guided-pour`, 2026-12-04)

The author asked for the rosetta to look exactly like the vector screenshot in `.art-refs/rosetta/`. See DECISIONS "Rosetta traced from the vector reference".

- **Art:** the milk shapes are traced from the screenshot, mirrored so both halves match, and stored as outlines (`PatternArt.Outline`, which replaces `Curve`): a small heart, five leaf chevrons, a thick outer band and a thin inner band, both ending in a point below the fern. Overlaid on the reference, the final stage covers 97% of the same pixels; the rest is edge anti-aliasing. No tail. Before the cut, the same picture has its V's pushed up into round waves and a round dot where the heart goes.
- **Verified:** all 554 unit tests pass (new rosetta fingerprint; the other eight patterns are unchanged). In the Simulator (iPhone Duo), the rosetta tutorial poured end to end, scored 83 and ended on the new art (`docs/screens/art-rosetta.png`; the result card covers the heart at the bottom of the cup).
- **For the author to judge:** the reference's lighter-brown shading (halos around the bands, a faint line inside them) is left out, since the art only draws milk on crema.

## Rosetta in a tulip-cup frame (`feat/guided-pour`, 2026-12-04)

The author sent the rosetta back with new references (`.art-refs/rosetta/`). See DECISIONS "Rosetta in a tulip-cup frame".

- **Art:** nine pointed leaf pairs ending in a round bud, held in a thick outer band and a thin inner band. The bands meet in a point under the fern and end in outward-flicking horn tips beside its upper leaves. A new `PatternArt.Curve` draws a band along a smooth curve, with a width that changes along it. All three stages were checked in a scratch renderer; the other eight patterns are bit-identical.
- **Verified:** all 554 unit tests pass (new rosetta fingerprint). In the Simulator (iPhone Duo) the rosetta tutorial (`-startPour rosetta`) poured end to end, scored 83 and ended on the new art (`docs/screens/art-rosetta.png`; the result card covers the bottom of the cup). With `-seedPractice YES`, the started Rosetta tile in the gallery shows the new shadow.
- **For the author to judge:** the frame's horn tips (they stay inside the cup's dark ring, so they flick out less than in the photo), and whether to add the small heart on top that the vector drawing has. That would need a push move.

## Winged heart is one big heart (`feat/guided-pour`, 2026-12-04)

The author judged the winged heart by its gallery shadow and asked for one heart made of wings. See DECISIONS "Winged heart is one big heart".

- **Art:** seven wing bands share the point below the heart, sweep round its sides and end against it, inner bands low and outer bands at the shoulder. The outermost band outlines one big heart, with the solid heart in its notch. All three stages were checked in a scratch renderer; the other eight patterns are bit-identical.
- **Verified:** the build passes and all 554 unit tests pass (new winged-heart fingerprint). In the Simulator (iPhone Duo, `-seedPractice YES`) the gallery's locked tile shows the new shadow. Not re-poured as a tutorial yet: `docs/screens/art-winged-heart.png` still shows the previous art.
- **For the author to judge:** the shadow in the gallery, and whether the heart should be bigger relative to the wings.

## Winged heart, rosetta and 5-layer tulip redrawn again (`feat/guided-pour`, 2026-12-04)

The author approved ripple heart and simple tulip and sent back the other three. See DECISIONS "Winged heart, rosetta and 5-layer tulip redrawn again".

- **References:** a new search everywhere. The new picks are in `.art-refs/` (ignored by git), with other candidates in `.art-refs/candidates/`; the table is in `docs/research/real-latte-art-reference.md`.
- **Art:** the winged heart's wings now wrap the whole heart, two bands frame the whole rosetta, and the 5-layer tulip's layers are smooth round shapes with no split. Every stage was checked in a scratch renderer. Ripple heart, simple tulip and the other four are bit-identical.
- **Verified in the Simulator (iPhone Duo):** each of the three poured as a tutorial ends on the new art: winged heart 82, rosetta 83, 5-layer tulip 99. Screens: `docs/screens/art-winged-heart.png`, `art-rosetta.png` (the result card covers the bottom of the cup), `art-five-layer-tulip.png`.
- **Tests:** 554 pass, no warnings. Only the three final-stage fingerprints changed.
- **For the author to judge:** the three against their new photos. Once all five are approved, delete `.art-refs/` and the picks table.

## Five patterns redrawn from the author's photos (`feat/guided-pour`, 2026-12-04)

Ripple heart, simple tulip, winged heart, rosetta and 5-layer tulip now follow the author's reference photos, in the pour view. See DECISIONS "Five patterns redrawn from the author's photos".

- **Art:** `PatternArt` gains `roundHeart` (round sides) and `pointyHeart` (straight V sides) and a `tail` width; the five patterns are rewritten. The other four are bit-identical. Masks are still textures, so the shader's cost is unchanged.
- **Choreography:** rosetta = Bloom → Wiggle back → Cut (the small heart push is gone); winged heart wiggles 7 swings; the 5-layer pushes and all five cuts moved to the new art.
- **Verified in the Simulator (iPhone Duo):** each of the five poured as a tutorial (`-startPour rippleHeart`, `simpleTulip`, `wingedHeart`, `rosetta`, `fiveLayerTulip`) ends on the new art; simple tulip, winged heart and 5-layer tulip scored 100, ripple heart 85. Screens: `docs/screens/art-ripple-heart.png`, `art-simple-tulip.png`, `art-winged-heart.png`, `art-rosetta.png`, `art-five-layer-tulip.png`. The reference photos stay out of git (`.art-refs/` is ignored).
- **Tests:** 554 pass (0 warnings). The final-stage fingerprints of the five are regenerated (`PatternArtStageTests`); free pour recognition tests pass unchanged.
- **For the author to judge:** how close each one is to its photo. Weakest: the rosetta's side stripes are thinner and more regular than the photo's swirling bloom, and the winged heart's bands are more even than the photo's.
- **Next:** the reference photos can be deleted from `.art-refs/` once the author is happy with the art.

## Gallery tutorials and Home hint (`feat/guided-pour`, 2026-12-04)

The tutorial side of "Free Home pour, Gallery tutorials, 9 patterns" is built. See DECISIONS "Gallery tutorials implementation choices".

- **Gallery:** locked and started tiles open the tutorial directly; mastered tiles open the detail card, whose button (and the long-press item) is now **Tutorial**. The "how to pour it" card is removed.
- **Tutorial result card:** score, one tip, "Tutorials are practice. Pour it on Home to count it.", **Again** / **Done**. No progress, no Save to Photos. Tutorials keep the streak and count for no pattern (not mastery, pour count or best pour).
- **Home:** "New here? Learn monk's head first" under the cup until the first finished tutorial (derived from stored pours); it opens the monk's head tutorial. The free pour's fill now shows only "Fill" and the gauge.
- **Naming:** drill → tutorial in code; stored columns unchanged. The tutorial's title chip is the pattern name. Debug: `-startPour <pattern>` opens a tutorial (`-startDrill` is gone).
- **Verified in the Simulator (iPhone Duo):** fresh install → onboarding → Home with the hint → hint → monk's head tutorial → poured (100) → tutorial card (Again / Done, practice line, no Save) → Done → Home: hint gone, 1-day streak, Monk's head still Locked in the Gallery. Locked Heart tile → heart tutorial → 85 → Again resets → Close back to the Gallery, Heart still Locked. Seeded (`-seedPractice YES`): mastered Heart → detail card → Tutorial → heart tutorial; long-press shows Tutorial / Save to Photos / Share. Free pour fill shows only the gauge. Dark Mode on Home (with hint) and the tutorial card.
- **Screens:** `docs/screens/home.png`, `home-hint.png`, `home-dark.png`, `tutorial-result.png`, `tutorial-result-dark.png`, `gallery-detail.png`, `free-pour-fill.png`. `gallery-how-to.png` is deleted.
- **Tests:** 554 pass (0 warnings). New: `TutorialHintTests`; tutorial card, routing, mastery and store tests updated; the how-to tests went with the card.
- **Still left from the 2026-12-03 decision:** the art redraw (done, see above).

## Free Home pour, Home side (`feat/guided-pour`, 2026-12-04)

Home now pours free: no picker, no band, no guides. The hand is matched live against all 9 patterns; the leader's art appears, the closest match is scored at the end. See DECISIONS "Free Home pour, Gallery tutorials, 9 patterns" and "Free Home pour implementation choices".

- **Code:** `Pourfect/Pour/Free/` (`FreePourEngine` + `FreePourEndRule`, `FreePourLeader`, `FreePourVerdict`, `FreePourSession`, `FreePourPanel`); `GuidedPourEngine` gains `judging: .free`; `PourScreenSession` protocol lets `PourScreen` run either session; `PourRequest.Kind` is `.free` / `.drill(Pattern)`; `AppRouter.startPour()` takes no pattern. `HomePatternPicker` and the stored home pattern are gone (an old stored value is cleared).
- **Debug:** `-startPour free` opens a free pour; `-startPour <pattern>` opens the tutorial. `-pourDebugTools YES` lists the leader and each pattern's live match (moves done, ✓ when complete, leader value).
- **Verified in the Simulator (iPhone Duo):** a free heart shows no guides, the heart art appears, the card says Heart 100. A scribble gives "Didn't match a pattern — closest to …" (it first read as Ripple heart 73; fixed and covered by a test). The tutorial (`-startPour heart`) still shows guides, ring and move panel, and scored Drill: Heart 85. Screens in `docs/screens/free-pour-*.png`.
- **Tests:** 556 pass. New in `PourfectTests/Free/`: engine, leader, end rule, free judging.
- **Tutorial side:** done, see above.
- **Watch on device:** the leader and recognition thresholds are tuned on scripted hands. The author's real pours on the iPhone 15 will show whether they are too strict or too loose.

## Guided two-stage pour (`feat/guided-pour`, PR #8 open, 2026-12-03)

**Start here next session:** PR #8 is built, tested and pushed, and waits for the author's revision round. Make revisions on `feat/guided-pour`; the author squash-merges #8, and later work branches from `main` (no stacked PRs). For a Simulator check, launch with `-startPour <pattern rawValue>` (e.g. `heart`, `rosetta`, `fiveLayerTulip`) and `-pourDebugTools YES` for the live readout of fill, move, progress, stray milk and deviation.


Every pour is now guided: **stage 1** fill high to the gauge's band and lift; **stage 2** draw the pattern move by move along guide lines on the coffee. Following the guide always draws the exact `PatternArt`; the score measures how the hand followed it. See DECISIONS "Guided two-stage pour" and `docs/research/pour-choreography.md`.

- **Code:** `Pourfect/Pour/Guided/` (choreography, pure engine, score, art masks + cache, session, panel, target ring/dot), `Pourfect/Pour/Simulation/ArtOverlay.swift` plus shader art layer, `PourScreen` rewritten on `GuidedPourSession`, Home pattern picker (`HomePatternPicker`, defaults to the first unmastered pattern), `PatternArt` stages, `Pattern.howToPour` aligned with the choreography. The old debug `PourMove` in `ScriptedStepSource` is renamed `ScriptedMove`; `DrillGuideOverlay` is removed (unused).
- **Fixes found in the Simulator:**
  - A path move now finishes when the finger lifts within 0.12 cup radii of its end. Before, a real cut that stopped just short left the pour stuck at 96%.
  - The cut's speed is timed from leaving its start. Before, a push sitting on the cut's start made a quick cut score as slow.
  - Guide and outline are hidden under thin milk too.
  - The push ring and dot have a dark edge so they read on white milk.
- **Verified in the Simulator (iPhone Duo, tilt pad + finger drags):**
  - **Pours:** heart (90, then the cut fix), rosetta (100, matches the art), and 5-layer tulip with deliberate stray milk (76, stray tip). In all three the shader compiles, the art reveals move by move, the guide sits under the milk, stray milk shows as simulated white off the line, and the card appears.
  - **Other screens:** Pour again resets; Home picker (grouped by tier, mastery seals, the default is correct, picking Heart and then Pour opens a heart pour); Dark Mode.
- **Tests:** 52 new fast tests in `PourfectTests/Guided/` (engine, choreography ↔ `PatternArt.moveCount`, score and tips, final-stage art bit-identical to the old art, home pattern default, banned wording). Full run through the Xcode MCP: 655 tests, 652 pass, 3 expected failures (the ripple heart sim gap, `withKnownIssue`).
- **Watch on device:** in the Simulator, FPS drops to about 36–47 while pouring with the art layer (60 when idle). The shader samples the art masks about 9× per pixel for relief and halo. Check FPS and p95 on the iPhone 15. If it's slow, bake the art into one texture per move.
- **Project quirk:** `PourfectTests` has no target dependency on the app, so `xcodebuild test` on fresh derived data fails until the app is built once. Xcode itself is unaffected.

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

- **Try the guided pour on the iPhone 15:**
  - Does the fill → lift → level → draw rhythm feel natural?
  - Are the guide lines and the ring readable while pouring?
  - Is the tolerance forgiving enough?
  - Does the score feel fair?
  - Report FPS and p95 while drawing.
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

1. **The author tries the guided pour on the iPhone 15** (see Needs the author), then tune tolerances, push durations and the fill band from that feedback.
2. **Performance, if the device check needs it:** bake each move's art into one texture so the shader samples less.
3. **Optional realism:** a "watch it poured" demo on the how-to card, replaying the choreography.
4. **Parked:** the free-simulation work (push/wiggle in the solver) and recognition (`CanonicalShapes` → `PatternArt`). The guided pour doesn't need them. See DECISIONS "Guided two-stage pour".
5. **Author decisions pending:** Gallery orientation (pour view or served view); dropping the loose swoosh under the rosetta.
6. The author's device check on the iPhone 15, then the XR.
7. **UI tests,** only after the author approves everything (the very last step).
