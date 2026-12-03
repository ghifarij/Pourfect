# Pour choreography: how baristas actually pour each pattern

Research date: 2026-12-03. Goal: turn each of Pourfect's 10 patterns into an ordered list of moves (land, push, wiggle, lift, cut) that the game can draw as guide paths for the player to trace.

Companion to `real-latte-art-reference.md`, which describes the *finished* art. This doc describes *how to pour it*.

The most detailed primary source is Dennis Hew's *Everybody Latte Arts* (2024, hosted by Decent Espresso). It gives landing distances in cm, lift heights, fill levels and wiggle tempos in bpm. The other sources (Prima Coffee, La Marzocco Home, Emilee Bryant via Flair, Equator, Complete Home Barista, latteart101, Higher Grounds, Seattle Coffee Gear, Clive) agree with it on the core sequence. Barista Hustle's lessons are paywalled, so only their search snippets were used (flow rates). No Lance Hedrick transcript could be fetched.

---

## 0. Frame and orientation (read this first)

**Pour frame:** the cup is seen top-down. The liquid surface is a unit circle, R = 1. The pitcher and the barista are at the **bottom** (−y, "near"). The far side of the cup is at the **top** (+y). x is left/right.

**Key fact: the barista pours every pattern "upside down".** The tip of the spout marks the *top* of the design, not its middle (Prima Coffee). Foam leaves the spout and travels forward (away from the barista), so the design grows *ahead* of the spout. The cut-through always moves *forward*, away from the barista, toward the far rim (latteart101, Hew, Complete Home Barista). As a result:

- A heart's **lobes are near the barista (−y)** and its **point and tail are on the far side (+y)**.
- A tulip's top heart (the last layer poured) is near the barista. The first-poured base crescent ends up on the far side.
- A rosetta's small tip-heart is near the barista. The big bottom leaves and the stem tail are on the far side.
- The cup is turned to face the drinker afterwards, so the drinker sees it upright.

**Conversion from `real-latte-art-reference.md`:** that doc puts the pattern's "top" at +y. In the pour frame the pattern's top is at −y. Rotate the reference by 180°: `(x_pour, y_pour) = (−x_ref, −y_ref)`. For the nine symmetric patterns this is the same as `y_pour = −y_ref`. For the swan it also swaps the wing side. Below, the swan's wing is on +x and its neck and head are on −x in the pour frame.

**Distance conversions.** Hew measures landing spots in cm from the near cup lip (the low lip, on the pitcher side, where the tilted liquid reaches the rim). His standard cup is 6 oz, with an inner diameter of about 8.5 cm, so R ≈ 4.25 cm. Then `y = −1 + d / 4.25`:

| Hew's distance from near lip | y (pour frame) |
|---|---|
| 2 cm (heart landing) | −0.53 |
| 3 cm (first tulip stack, winged heart) | −0.29 |
| 4 cm (rosetta landing) | −0.06 |

For a bigger latte cup (about 10 cm across), use the same fractions. Proportions matter, not centimetres.

---

## 1. Shared Phase 1: the base fill ("mixing", "integration")

The same for every pattern. Only the fill level at which the design starts changes.

| Parameter | Value | Source |
|---|---|---|
| Cup tilt at start | 30–45° toward the pitcher (low lip on the near side) | Prima, Complete Home Barista (45°), latteart101 (30°) |
| Spout height | High: 8–10 cm above the surface (Hew); 7–8 cm (Prima); 4–5 in / 10–13 cm (La Marzocco) | Hew, Prima, LMHome |
| Stream | Thin ("pencil width"), slow: about 10–20 ml/s (Barista Hustle snippet) | LMHome, BH |
| Aim | Centre of the espresso, with very slow small circles ("as slow as Tai Chi") to break up the crema. Never pour down the cup wall or near the sides, because that breaks the crema ring. | Hew, LMHome, Higher Grounds |
| Visual cue | No white should show. Milk dives under the crema ("high dive"). | Higher Grounds |
| Stop point | When the tilted liquid reaches the near lip. That is about **50% of the volume** for the heart and 3-stack tulip, **40–50%** for wiggle patterns, and **30–40%** (20–30% for 7–8 stacks) for many-layer stacks. Starting earlier leaves room for more layers. | Hew pp.107, 164, 198 |
| Pause | Beginners **stop for about 0.5 s** to check that the liquid is at the lip and to pick the landing spot. Experienced pourers don't stop. Some guides wait "a couple of breaths" for the base to settle. | Hew p.108, Seattle Coffee Gear |

Other guides give different stop points: "half full" (Complete Home Barista), "2/3" (Higher Grounds), "3/4" (Equator). These agree with Hew once you remember that a cup tilted 30–45° reaches its lip at about half volume. **Game rule:** Phase 1 ends when the liquid reaches the near lip at the target tilt.

**Phase 1 tips (neutral):** "Pour high and thin, so no white shows yet." / "Aim for the middle, away from the walls." / "Stop when the coffee reaches the near lip."

---

## 2. Move vocabulary for guide paths

| Move | What the hand does | Parameters |
|---|---|---|
| **Land** | Drop the spout to the surface ("dive"), then increase the flow. For solid shapes (heart, tulip layers) the tip touches or nearly touches the surface. For wiggles the tip stays 0.5–1 cm above it. | point, duration, flow = fast |
| **Push** | Keep pouring fast while the spout slides *forward* a little, so the foam follows and the earlier foam wraps around. | start → end (forward), duration |
| **Hold** | Keep pouring fast in place while the blob grows forward. | point, duration |
| **Wiggle** | Swing side to side (wrist or fingers, not arm) while the spout travels slowly along a path. | path start → end, half-amplitude, swing count, tempo |
| **V-gap / scoop** | A small lift (about 1 cm) with the spout tilted forward, or "scooped" up and back. The flow nearly stops, leaving a thin brown line before the next layer. | duration about 0.2–0.3 s |
| **Lift** | Raise the spout 5–8 cm and slow to a thin stream, *immediately* before the cut. | height |
| **Cut-through** | With the spout high and the flow thin and slow, move steadily forward in a straight line through the design's axis to (or near) the far rim. Filling the cup to 100% happens during this move. | start → end, duration |
| **Stop** | Turn the pitcher upright so the flow stops cleanly. | — |

Rule for stacked layers: always land on **brown** crema just behind the white foam, never on the white. Landing on white merges the layers (Hew p.142, p.228).

---

## 3. The final straight line: what it's called and what it does

- **Names:** *cut-through* (Hew, Complete Home Barista, Gear Patrol, Starbucks), *pull-through* (La Marzocco, Equator, Prima), *strike-through* (Clive Coffee, Verve). Some guides call the result *the stem* or *the tail*. All three names mean the same move. In the UI, use **"cut through"**: it is short and the most common term in the how-to sources.
- **What it does:** it drags a thin line of foam through every layer along the axis. Where the line enters each white layer, it pulls the layer's edge into a notch (the V between a heart's lobes). Where it leaves, it pulls each layer into a pointed cusp in the direction of travel. That turns round blobs into hearts, stacked blobs into a tulip, and rosetta waves into V-shaped leaves joined by a spine ("tree" or "fern"). It ends as a thin tail on the far side.
- **How:** "Up, then over" (La Marzocco). Lift to about 5–8 cm (Hew) or "a couple of inches" (La Marzocco), slow the flow to a thin stream, and move forward steadily without pausing. Emilee Bryant describes it as one diagonal motion: rising while moving forward, not straight up and not flat across.
- **Failure modes:**
  - Too low (1–3 cm): drags a fat tail or a visible "root" line, or sinks the design (a "slug trail").
  - Too high (12 cm or more): bubbles.
  - Lifting, then pausing before moving: the notch closes and the heart turns into a "strawberry".
  - Moving fast, or with fast flow, or racing to the edge and waiting there to fill: the design stretches.
  - Hesitating mid-cut: the design sinks.

---

## 4. Per-pattern move lists (pour frame)

Notation: `(x, y)` in cup radii. Durations assume a 6–8 oz cup. For a bigger cup, scale durations up by about 1.3–1.5×. "Tilt" is the cup tilt: it starts at 30–45° and reaches flat at 100% full ("Pour fast, tilt slow", Hew). In every pattern, leveling is gradual and continuous through the design.

### 4.1 Monk's head

Phase 1: fill to about 50% (up to 2/3), then an optional 0.5 s stop. No cut-through.

| # | Move | Where | Duration | Notes |
|---|---|---|---|---|
| 1 | Land | (0, −0.35) | — | Tip at or within 1 cm of the surface. Fast flow: Barista Hustle calls this the highest-flow pattern (about 40 ml/s). |
| 2 | Hold (optional small push) | (0, −0.35) → (0, −0.25) | 2–3 s | Keep the spout still and the flow steady while the disc blooms forward. Level the cup the whole time. A slight forward push moves the disc toward the far side. |
| 3 | Stop | in place | ~0.2 s | Lift a little and turn the pitcher upright. Do not move forward while lifting. |

Result: a disc centred at about (0, +0.05), about 0.9 R wide.
Tips: "Keep the spout close and still." / "Pour a little faster as the circle grows." / "Stop straight up, without sliding forward." Sliding forward drags a tail and turns the disc into a heart.

### 4.2 Heart

Phase 1: fill to 50%, then stop for 0.5 s (beginners).

| # | Move | Where | Duration | Notes |
|---|---|---|---|---|
| 1 | Land | (0, −0.5) | — | About 2 cm from the near lip. Tip touching or nearly touching. Fast flow, but not too fast. |
| 2 | Hold | (0, −0.5), with up to 0.1 R forward drift | 1.5–2.5 s | Level the cup steadily. The white disc grows forward to about y = +0.45. |
| 3 | Lift | (0, −0.5) | ~0.2 s | Lift to 5–8 cm and slow to a thin stream. Go straight into the cut. |
| 4 | Cut-through | (0, −0.5) → (0, +0.7) | 0.6–1.0 s | Slow and steady. The cup reaches 100% as the cut finishes. |

Tips: "Pour fast while the spout is low, so the heart can grow." / "Go straight from the lift into the cut." / "Cut slowly and steadily, all the way through."

### 4.3 Ripple heart (wave heart)

Phase 1: fill to about 40%. Emilee Bryant: "Don't fill as high". The wiggle needs extra room.

| # | Move | Where | Duration | Notes |
|---|---|---|---|---|
| 1 | Land | (0, −0.35) | ~0.3 s | Tip 0.5–1 cm above the surface. Fast flow. Wait until white appears. |
| 2 | Wiggle | Nearly in place: (0, −0.35) → (0, −0.25) | 3–4 s | 8–12 swings, half-amplitude ±0.12–0.18, about 2.5–2.8 swings/s. Tight wiggles give fine rings, wide wiggles give bolder ones. Level the cup. |
| 3 | Hold | (0, −0.3) | 0.3–0.5 s | Stop wiggling and keep pouring. This forms the small solid core heart. |
| 4 | Lift | — | ~0.2 s | Lift to 5–8 cm, thin stream. |
| 5 | Cut-through | (0, −0.35) → (0, +0.65) | 0.6–0.9 s | Pinches every ring into the shared point. |

Sources differ on drift: some wiggle in place, while Hew's onion-ring "winged heart" wiggles while moving slowly forward. A small forward drift (≤ 0.1 R) is safe.
Tips: "Small, even swings from the wrist." / "Keep a steady rhythm." / "Stop wiggling for a beat before you lift."

### 4.4 Simple tulip (2 stacks)

Phase 1: fill to 50%, then stop for 0.5 s.

| # | Move | Where | Duration | Notes |
|---|---|---|---|---|
| 1 | Land + push (layer 1) | (0, −0.25) → (0, −0.15) | 0.8–1.0 s | About 3 cm from the lip. Tip touching. Fast flow with a short forward push. |
| 2 | V-gap | (0, −0.15) | 0.2–0.3 s | Lift the tip about 1 cm and tilt it forward. The flow almost stops. |
| 3 | Land (layer 2, heart) | (0, −0.5) | 1.0–1.2 s | On brown, behind layer 1. Tip touching, fast flow, held in place. Pushes layer 1 forward into a crescent. |
| 4 | Lift | — | ~0.2 s | 5–8 cm, thin stream. |
| 5 | Cut-through | (0, −0.5) → (0, +0.65) | 0.6–0.9 s | |

Tips: "Land each layer on brown, just behind the white." / "A tiny lift between layers keeps them separate." / "About one second per push."

### 4.5 Winged heart (winged tulip heart)

Phase 1: fill to 40–50%.

| # | Move | Where | Duration | Notes |
|---|---|---|---|---|
| 1 | Land | (0, −0.25) | ~0.3 s | 3–4 cm from the lip. Tip 0.5 cm above the surface. Fast flow until white appears ("the tail is out"). |
| 2 | Wiggle forward | (0, −0.25) → (0, −0.05) | 2–3 s | 5–7 swings. **Travel is forward.** Regular wing: constant half-amplitude ±0.18, 150–160 bpm (about 2.6 swings/s). Slow wing: amplitude tapers from ±0.3 to ±0.1 at 100–110 bpm (about 1.75 swings/s), giving thicker lines. |
| 3 | Push + V-gap | (0, −0.05) → (0, +0.05) | ~0.3 s | A final forward push, then a gentle lift. The foam now looks like "a tomato with chopped-onion lines". |
| 4 | Land heart | (0, −0.45) | 0.8–1.2 s | Move back to brown behind the wing. Tip touching, fast flow. The wing bands get pushed out and wrap up around the heart. |
| 5 | Lift | — | ~0.2 s | 5–8 cm. |
| 6 | Cut-through | (0, −0.45) → (0, +0.7) | 0.6–0.9 s | Hew: some pourers stop short of the rim. Personal preference. |

Tips: "Keep the spout just above the surface while wiggling." / "Wiggle in time, like a metronome." / "Move forward a little with each swing, not on one spot." Wiggling on one spot gives a blurry, solid wing.

### 4.6 Rosetta

Phase 1: fill to 40–50%. Tilt about 30°.

| # | Move | Where | Duration | Notes |
|---|---|---|---|---|
| 1 | Land | (0, −0.05) | ~0.3 s | About 4 cm from the lip, near the centre. Tip 0.5 cm above the surface. Fast flow until white appears. |
| 2 | Wiggle (bloom), short forward drift | (0, −0.05) → (0, +0.1) | ~1.5–2.5 s | 3–7 swings at half-amplitude ±0.18 (Hew: 1.5 cm total width). 160–170 bpm, about 2.7–2.8 swings/s. The base leaves fan out and wrap up the sides. |
| 3 | Wiggle **back toward you** | (0, +0.1) → (0, −0.6) | 2.5–3.5 s | 7–10 swings, same tempo. Amplitude tapers from ±0.18 to about ±0.08, so the leaves shrink toward the tip. Travel speed is about 0.25 R/s. Level the cup steadily. |
| 4 | Land tip heart | (0, −0.65) | 0.3–0.5 s | Stop wiggling. Land a small heart on brown just behind the last leaf. Tip touching. |
| 5 | Lift | — | ~0.2 s | 5–8 cm, thin stream. |
| 6 | Cut-through | (0, −0.65) → (0, +0.85) | 0.7–1.0 s | Stitches each wave into a V leaf on one spine and leaves a tail at the far side. |

Sources differ on the start. Hew does 7 forward wiggles before going backward. latteart101, Equator and Verve wiggle backward from the start. Prima blooms in the centre first. All agree that **most wiggles travel toward the barista** and **the cut goes away from the barista**. Total leaves: 10–14 swings in a 6 oz cup.
Tips: "Fast and small swings make cleaner leaves than slow, wide ones." / "Drift back slowly, so the leaves have room to stack." / "Wait for the cup to be about half full before you start wiggling."

### 4.7 3-layer tulip

Phase 1: fill to about 50%. Plan the three landing spots before you start.

| # | Move | Where | Duration | Notes |
|---|---|---|---|---|
| 1 | Land + push (layer 1) | (0, −0.2) → (0, −0.12) | 0.7–0.9 s | 3 cm from the lip. Tip touching, fast flow. |
| 2 | V-gap | — | 0.2–0.3 s | Small lift, tip tilted forward. |
| 3 | Land + push (layer 2) | (0, −0.38) → (0, −0.3) | 0.7–0.9 s | On brown just behind layer 1. Layer 1 becomes a crescent. |
| 4 | V-gap | — | 0.2–0.3 s | |
| 5 | Land (layer 3, heart) | (0, −0.55) | 0.9–1.1 s | Nearest the lip. Tip touching. "Make a big heart." |
| 6 | Lift | — | ~0.2 s | 5–8 cm. |
| 7 | Cut-through | (0, −0.55) → (0, +0.7) | 0.7–1.0 s | |

Hew's *winged-stack* variant: on layer 2, land and then **slide forward to the middle of layer 1** with a fast flow and the tip touching. Layer 1 wraps around like wings.
Tips: "Leave a little brown between landing spots." / "Keep the spout touching for each layer, so each one grows full size." / "Keep each push short."

### 4.8 5-layer tulip

Phase 1: fill to **30–40%** (start earlier for room). Tilt the cup more and keep the spout low.

| # | Move | Where | Duration | Notes |
|---|---|---|---|---|
| 1 | Land + push (layer 1) | (0, −0.1) → (0, −0.02) | 0.6–0.8 s | |
| 2 | V-gap | — | ~0.2 s | |
| 3 | Land + push (layer 2) | (0, −0.22) → (0, −0.15) | 0.6–0.8 s | |
| 4 | V-gap | — | ~0.2 s | |
| 5 | Land + push (layer 3) | (0, −0.34) → (0, −0.27) | 0.6–0.8 s | |
| 6 | V-gap | — | ~0.2 s | |
| 7 | Land + push (layer 4) | (0, −0.46) → (0, −0.4) | 0.5–0.7 s | |
| 8 | V-gap | — | ~0.2 s | |
| 9 | Land (layer 5, small heart) | (0, −0.6) | 0.5–0.7 s | |
| 10 | Lift | — | ~0.2 s | 5–8 cm. |
| 11 | Cut-through | (0, −0.6) → (0, +0.85) | 0.8–1.1 s | A long cut gives the arrowhead look. |

The landing step is about 0.12 R per layer. The latteart101 counting rhythm is "push-pull, push-pull, …, push-cut".
Tips: "Start the layers earlier to leave room for five." / "Same short push for every layer." / "Each new layer goes just behind the last white edge."

### 4.9 Stacked hearts (nested hearts)

Phase 1: fill to about 40% for 3 hearts, 30–40% for 4 ("integrate lightly to leave room", Emilee Bryant).

| # | Move | Where | Duration | Notes |
|---|---|---|---|---|
| 1 | Land heart 1 | (0, −0.15) | 0.6–0.8 s | "Just above centre", which is the near side of centre in the pour frame. Pour a small heart. **Don't cut.** |
| 2 | Scoop | (0, −0.15) → (0, −0.22) | ~0.3 s | Lift about 1 cm and draw the pitcher up and back toward you as the flow drops. Leaves a crescent and a brown gap. |
| 3 | Land + slide (heart 2) | (0, −0.3) → (0, −0.18) | 0.6–0.8 s | Land a little nearer to you, fast flow, tip touching. Slide forward into the centre of heart 1. |
| 4 | Scoop | (0, −0.18) → (0, −0.3) | ~0.3 s | |
| 5 | Land final heart | (0, −0.45) | 1.0–1.2 s | "Hold the pour a bit longer." |
| 6 | Lift | — | ~0.2 s | 5–8 cm. |
| 7 | Cut-through | (0, −0.45) → (0, +0.65) | 0.6–0.9 s | One continuous "diagonal" up-and-forward motion. |

Bryant's "higher in the cup" means toward the pitcher. This matches the reference doc: inner hearts sit toward the pattern's top. Hew's "layered heart" is the same technique: land, then slide forward into the centre of the previous layer.
Tips: "Each new heart lands a little closer to you." / "Scoop up and back to finish each layer." / "Give the last heart a bit more time."

### 4.10 Basic swan (wing on +x, neck and head on −x)

Phase 1: fill to about 40%. The swan needs the most room.

| # | Move | Where | Duration | Notes |
|---|---|---|---|---|
| 1 | Land | (+0.05, −0.1) | ~0.3 s | Tip 0.5 cm above the surface. Fast flow. |
| 2 | Wiggle (body base) | (+0.05, −0.1) → (+0.05, 0) | ~1.2 s | 3–4 swings at ±0.2. This base blooms forward and becomes the body crescent on the far side. |
| 3 | Wiggle back and to the wing side | (+0.05, 0) → (+0.35, −0.55) | 2–2.5 s | 5–7 swings, amplitude tapering from ±0.2 to ±0.1, about 2.7 swings/s. These are the wing leaves. |
| 4 | Lift + wing cut | (+0.3, −0.6) → curve via (+0.12, −0.2) → (0, +0.2) | 0.6–0.8 s | Lift slightly to a thin stream. Cut along the inner edge of the wing, forward to the top of the body. This joins the leaves into a one-sided wing. |
| 5 | Land (neck root) | (−0.2, +0.25) | ~0.2 s | Spout back down to the surface where the body ends on the neck side. Medium flow. |
| 6 | Draw neck toward you | S-curve (−0.2, +0.25) → (−0.42, 0) → (−0.32, −0.35) → (−0.15, −0.45) | 1.0–1.5 s | **Keep the tip at the surface.** Lifting breaks the line. Thicker at the start, thinner near the head. |
| 7 | Land head | (−0.15, −0.45) | 0.3–0.5 s | A small dot, 0.15–0.25 R wide. |
| 8 | Beak flick + stop | (−0.15, −0.45) → (−0.05, −0.3) | ~0.2 s | A short cut toward the far side and the centre, then stop the flow. |

Sources disagree most on the swan. This composite follows Prima's order: body base, then off-centre wing waves, then a cut along the wing's inner edge, then a dot where the waves meet the base, then the neck drawn "up and out", then a small heart and cut for the head and beak. It also fits the reference anatomy. The neck is dragged *toward* the barista and the beak cut goes *away*.
Tips: "Drift to one side as you wiggle back." / "Keep the spout on the surface for the neck." / "A small head and a quick, short beak."

---

## 5. Timing, rhythm and tilt summary

| Item | Value | Source / note |
|---|---|---|
| Phase 1 duration | About 4–6 s (to 40–50% at about 10–15 ml/s) | Derived from BH flow rates and cup volume |
| Pause before design | 0–0.5 s (beginner aid) | Hew |
| Whole design phase | About 3–5 s in a 6 oz cup, 5–7 s in a 10–12 oz latte cup | Derived. Hew: bigger cups make everything slower (Verve). |
| Solid landing / push | About 1 s per layer. If layers merge, pushes are too long. | latteart101 |
| V-gap between layers | 0.2–0.3 s | Derived from Hew's "small lift" |
| Wiggle tempo, slow wing | 100–110 bpm = 1.7–1.8 swings/s (about 0.9 full L-R cycles/s) | Hew (one metronome beat = one swing to one side) |
| Wiggle tempo, wing / ripple | 150–160 bpm = 2.5–2.7 swings/s | Hew |
| Wiggle tempo, rosetta | 160–170 bpm = 2.7–2.8 swings/s | Hew. One unvetted blog says 4–6/s, which is likely too fast for beginners. |
| Wiggle width | Rosetta and wing: about 1.5 cm total (±0.18 R). Slow wing and Slowsetta: 2–3 cm tapering (±0.25–0.35 R). latteart101: about ±1 cm. | Hew, latteart101 |
| Swing count | Wing 5–7. Rosetta 10–14 in a 6 oz cup (more in bigger cups). | Hew |
| Spout height | Fill 8–10 cm. Solid landing: touching to 1 cm. Wiggle: 0.5–1 cm. Cut: 5–8 cm. | Hew |
| Cut-through | 0.6–1.0 s, about 1.2–1.5 R of travel, steady | Derived. "Move slowly forward" (Hew). |
| Cup tilt | Start at 30–45°. The liquid is at the near lip at the moment of landing. Level continuously through the design ("pour fast, tilt slow"). About level by the cut. Flat at 100%. | Hew, Prima, LMHome, Bryant ("nearly horizontal"), SCG (level at about 3/4) |
| Flow | Phase 1 slow (10–20 ml/s). Landing, push and wiggle fast (about 20–40 ml/s). Cut slow and thin. | BH snippets, Hew |

---

## 6. Beginner mistakes per move, as neutral tips

| Move | Common mistake (source) | Neutral tip |
|---|---|---|
| Base fill | Pouring too close, so white foam floods the surface and the art looks dirty (Hew). Pouring near the walls breaks the crema (LMHome). | "Pour high and thin into the middle." |
| Base fill | Filling too high leaves no room for layers or wiggles (completehomebarista, Hew). | "Start the design when the coffee reaches the near lip." |
| Land | Spout too far from the surface, so the shape washes out or sinks (Hew, CHB). | "Bring the spout right down to the surface." |
| Land | Flow too slow, so the shape stays tiny (Hew, Decent Q&A: "fear of spilling"). | "Pour with confidence; a fast flow lets the shape grow." |
| Land | Flow too fast, so the shape becomes an "eggplant" (Hew). | "Steady and fast, not a flood." |
| Push / layers | Landing on white foam merges the layers (Hew). | "Land on brown, just behind the white." |
| Push / layers | Pushes too long, or no lift between them, so the layers blur (latteart101). | "Short push, small lift, then the next one." |
| Wiggle | Too fast or too wide, so the leaves get blurry or lopsided (Hew, LMHome, latteart101). | "Small, even swings in a steady rhythm." |
| Wiggle | Wiggling on one spot gives a solid blob instead of lines (Hew). | "Keep drifting slowly while you wiggle." |
| Wiggle | Tip touching the surface makes the wing a single solid stack (Hew). | "Hover just above the surface while wiggling." |
| Wiggle | Backing up too fast leaves too few leaves (Verve). | "Drift back slowly." |
| Wiggle | Starting before the cup is half full skews the pattern (CHB). | "Let the cup fill to the lip before wiggling." |
| Lift | Lifting and then hesitating closes the heart's notch ("strawberry", Hew). | "Lift and cut in one motion." |
| Lift | Lifting too high (12 cm or more) adds bubbles (Hew). | "A hand's width up is plenty." |
| Cut-through | Too low drags a fat tail or root line (Hew, LMHome). | "Lift first, then cut." |
| Cut-through | Too fast, or rushing to the edge and waiting there, stretches the art (Hew). | "Cut slowly and keep moving to the end." |
| Cut-through | Pausing mid-cut makes the design sink (Clive). | "One smooth line, no stops." |
| Neck (swan) | Lifting the spout breaks the neck (Prima, studyraid). | "Keep the spout on the surface for the neck." |

---

## 7. Notes for the game

- **Every landing point is in the near half (y ≤ 0)**, except the rosetta's brief forward bloom. The art then grows forward. Guides should show where the spout *goes*, not where the white ends up.
- **Every cut-through runs from −y to +y along x = 0**, except the swan's wing cut and beak flick.
- **Tilt-to-level is a shared, continuous ramp:** 30–45° at landing, flat at 100% full. It is a good candidate for a "cup level" meter driven by the device tilt.
- **Height states map cleanly to three bands:** high (8–10 cm, fill), low (0–1 cm, land/push/wiggle), mid-high (5–8 cm, cut). These could drive "pour height".
- **Real timings are fast** (a design takes 3–5 s). A practice mode could slow the guide down at first, while the rhythm cues (tempos in bpm) stay proportional.

---

## Sources

- Dennis Hew, *Everybody Latte Arts* (2024), hosted by Decent Espresso: https://decentespresso.com/doc/everybody_latte_arts/everybody_latte_arts.pdf (main source for distances, heights, fill levels, bpm tempos, mistakes)
- Decent Espresso, "How to pour latte art" (Dennis Hew Q&A): https://decentespresso.com/docs/how_to_pour_latte_art
- Prima Coffee, "The Complete Guide to Pouring Latte Art": https://prima-coffee.com/blog/the-complete-guide-to-pouring-latte-art/ and https://prima-coffee.com/learn/article/espresso/the-complete-guide-to-pouring-latte-art/guide-to-latte-art
- La Marzocco Home, "Pro Tips for Latte Art": https://home.lamarzoccousa.com/pro-tips-for-latte-art/
- Flair Espresso, "Mastering the Heart" (Emilee Bryant, simple, rippled and stacked hearts): https://flairespresso.com/blogs/news/tutorial-world-champion-latte-art
- latteart101, "Tulips and rosettas": https://latteart101-com.pages.dev/lessons/6-tulips-and-rosettas
- Complete Home Barista, heart: https://completehomebarista.com/faqs/milk-latte-art/how-to-pour-a-heart-latte-art/
- Complete Home Barista, rosetta: https://completehomebarista.com/faqs/milk-latte-art/how-to-make-rosetta-latte-art/
- Equator Coffees, "How to make latte art": https://equatorcoffees.com/blogs/journal/how-to-make-latte-art
- Verve Coffee, "How to pour rosetta latte art": https://www.vervecoffee.com/blogs/the-verve-blog/how-to-pour-rosetta-latte-art
- Higher Grounds Trading, "Picking Apart a Monk's Head": https://www.highergroundstrading.com/blogs/blog/latte-art-picking-apart-a-monk-s-head
- Seattle Coffee Gear, "Latte art secrets you need to know": https://www.seattlecoffeegear.com/blogs/scg-blog/latte-art-secrets-you-need-to-know
- Clive Coffee, "Latte Art: How to Pour a Heart" (strike-through hesitation; via search summary, page blocked): https://clivecoffee.com/blogs/learn/latte-art-how-to-pour-a-heart
- Barista Hustle lessons, paywalled; flow-rate figures from search snippets only: "Monk's Head – Placing" https://www.baristahustle.com/?p=3013, "Recap and Glossary" https://www.baristahustle.com/?p=3023, "The Second Half — Moving Backwards" https://www.baristahustle.com/?p=2417
- Starbucks at Home, tulip (stop between dots, cut-through): https://athome.starbucks.com/how-to-guide/how-make-latte-art-tulip
- Gear Patrol, "How to Make Caffe Latte Art" (cut-through with a thin stream): https://gearpatrol.com/2016/01/04/make-caffe-latte-art/
- Studyraid swan page (low quality; used only for the "don't lift on the neck" point): https://app.studyraid.com/en/read/102680/4588546/pouring-a-swan-an-advanced-technique
