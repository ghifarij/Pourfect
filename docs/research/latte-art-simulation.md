# Latte art pouring simulation on iPhone (Metal, Swift)

Research for Pourfect, 2026-11-29. This covers the physics of free-pour latte art, how to simulate it in real time on an iPhone GPU, the performance budget on the A12 floor, rendering, pattern recognition and scoring, and haptics/audio.

How to read the labels:

- **[src]**: stated by the cited source.
- **[derived]**: my calculation from sourced numbers or textbook physics. The working is shown.
- **[practice]**: barista or practitioner knowledge with no primary physics source behind it. Tune it against reference video.
- **[estimate]**: an engineering estimate. Check it with the benchmark spike in section 3.5 before relying on it.

---

## Recommendation

### Simulation: a 2.5D layered surface model on 2D Eulerian grids

Don't simulate the 3D liquid. Everything the user sees, and everything a judge scores, is on the surface. Simulate the surface as layers:

1. **Surface flow layer.** A Stam-style stable-fluids solver ([Stam 1999](https://pages.cs.wisc.edu/~chaol/data/cs777/stam-stable_fluids.pdf); [GPU Gems ch. 38](https://developer.nvidia.com/gpugems/gpugems/part-vi-beyond-triangles/chapter-38-fast-fluid-dynamics-simulation-gpu)) on a 256² grid in cup coordinates, with three changes from the textbook version:
   - **A divergence source term.** The projection solves ∇·u = q(x) instead of ∇·u = 0. A low pour is a surface source (q > 0): foam rises and spreads outward from the impact point. A high pour or a cut-through is a surface sink (q < 0): the surface converges and dives with the stream. A plain incompressible 2D solver can't make a blob of foam spread from a point. The existing latte-art toy gets around this by pushing a moving obstacle through the fluid ([p-sun/typescript-fluid-simulator](https://github.com/p-sun/typescript-fluid-simulator), `src/FluidScene.ts`).
   - **Variable viscosity driven by foam fraction.** Microfoam is a yield-stress, shear-thinning fluid. Espresso is nearly water ([Jimenez-Junca et al. 2011](https://reading-pure-test.eprints-hosting.org/27485/); [Illy & Navarini 2011](https://pmc.ncbi.nlm.nih.gov/articles/PMC3140933)). That contrast is what keeps the white shapes coherent. Implement it as an implicit diffusion with a spatially varying coefficient, plus a yield-stress-like velocity damping where foam is thick.
   - **MacCormack advection** for both velocity and materials ([Selle et al. 2008](https://yingjie.math.gatech.edu/publications/SFKLR.pdf)), to keep edges sharp.
2. **Material layer.** Foam thickness F, crema concentration C, a "canvas mix" M (crema lightened by milk that went under), and optionally foam age. Store them in one RGBA16Float texture at 2–4× the velocity resolution: 512² on A12, 1024² on Pro devices. Run the velocity solve at low resolution and advect the dye at high resolution, the way the widely used WebGL fluid demo does (128² simulation, 1024² dye, 512² dye on mobile: [PavelDoGreat/WebGL-Fluid-Simulation `script.js`](https://github.com/PavelDoGreat/WebGL-Fluid-Simulation)).
3. **Bulk/tilt layer.** A low-resolution (64²–128²) height-field/shallow-water layer over a bowl-shaped cup bottom ([Chentanez & Müller 2010](https://matthias-research.github.io/pages/publications/hfFluid.pdf); [Ten Minute Physics #20](https://matthias-research.github.io/pages/tenMinutePhysics/index.html)). It carries the fill level, the tilt (the liquid surface stays level in the world while the cup tilts), and slosh when the user moves the phone. Its horizontal velocity adds drift to the surface layer, and its height and slope drive rendering of the tilt and meniscus.
4. **Pour (jet) sub-model.** The stream isn't simulated. A parametric model turns finger position, flow rate Q, and the automatic pitcher height H into a source/sink and momentum injection at the impact point, using impact speed v = √(2gH). It splits the milk into a part that goes under (raises the level, lightens the canvas M, removes no foam) and a part that floats (deposits F, positive divergence), using a smooth function of jet momentum. Cut-through is the high-momentum case while the stream moves: a line sink with drag along the path. See section 1.3.

**Why this approach:** it represents every effect in the realism bar: crema and foam layering, sink vs. float, push, cut-through, tilt, and slosh. It costs a few full-screen 2D passes per frame, and it's deterministic and inspectable, so pattern recognition can read the simulation state directly. 3D SPH/FLIP/MPM can't resolve millimetre-wide foam lines on a phone. The only published latte-art MPM setup used a 64³ grid and about 1,000 particles per fluid on an RTX 3090 ([FluidLab, ICLR 2023](https://ar5iv.labs.arxiv.org/html/2303.02346)).

### Expected performance on the A12 floor (iPhone XS/XR) [estimate]

- **Target: 60 fps.** XS and XR panels are 60 Hz, so 120 fps doesn't apply on the floor devices.
- **Setup:** 256² velocity grid with fixed dt = 1/60 s, about 40 warm-started Jacobi pressure iterations (or about 20 red-black SOR), 10–20 viscosity iterations, MacCormack advection of a 512² RGBA16Float material texture, and a 128² height field.
- **Cost:** about 70 small compute dispatches per frame. The working set is under 4 MB, so it largely lives in cache. I expect roughly 3–6 ms of GPU time for the simulation plus 2–4 ms for shading the cup region, inside a 16.7 ms frame.
- **Caveat:** no measured iPhone numbers for a Metal grid fluid solver were found (section 3.4). Treat these figures as a budget to verify in week 1, not a measurement.
- **iPhone 15 Pro / 16 Pro (A17 Pro / A18 Pro):** same physics grid and dt, 1024² materials, 120 Hz rendering and touch.
- **Parity:** keep the physics (velocity grid and dt) identical on every device, so a pour scores the same everywhere. Only visual resolution scales.

### Recognition and scoring: hybrid, surface first

- **Classify and score from the final simulation fields, not from rendered pixels.** Read the foam optical depth F in cup coordinates, normalize its pose (centroid, principal axis, cup radius), and extract structural features: ripple count along the axis, number of stacked lobes, mirror symmetry, cut-through line, wings, swan neck. Combine these with template distance (IoU and boundary Chamfer) against canonical results that the simulator itself produces from scripted reference pours.
- **Use the gesture log as a prior and for coaching, not as ground truth.** The log is the token sequence high fill → level → push / wiggle×n / pause / lift → cut-through. It separates near-identical shapes (monk's head vs. heart) and explains why a pour failed. A judge only sees the cup, though, so the surface decides ([WLAC rules §14.2](https://static1.squarespace.com/static/5c748146d86cc967369b1f7e/t/64dca71d3bb5c639413fe75b/1754879965736/2023+WLAC+Rules+%26+Regulations.pdf)).
- **Score with a computable version of the World Latte Art Championship visual criteria:** match to the target, foam quality, contrast, harmony/size/position, and difficulty.
- **Testing:** record pours as input traces (touch + motion + timestamps) and replay them. Store the resulting fields as fixtures, and unit-test the recognizer as pure Swift on the CPU with no GPU.

### Haptics and audio

- **Haptics:** one long continuous Core Haptics event on a `CHHapticAdvancedPatternPlayer`. Modulate it every frame with `sendParameters` (intensity = flow, sharpness = stream height/speed). Add transients for wiggle reversals, the "catch" when foam first surfaces, and the cut-through flick ([Apple HapticPalette sample](https://developer.apple.com/documentation/corehaptics/updating-continuous-and-transient-haptic-parameters-in-real-time)).
- **Audio:** synthesize it in an `AVAudioSourceNode`. Use a stochastic Minnaert-bubble layer ([van den Doel 2005](https://repository.gatech.edu/entities/publication/dcc121b6-5fdb-42db-b758-971522f01c70)) whose density follows plunge energy (loud and bubbly when high, soft when low), plus a faint air-column resonance that rises in pitch as the cup fills ([arXiv 2411.11222](https://arxiv.org/pdf/2411.11222)).

### Top risks

1. **No primary physics literature on free-pour pattern formation.** I found no peer-reviewed fluid-mechanics paper on how hearts, tulips, or rosettas form (section 1.5). The jet sub-model (sink/float split, push, cut) has to be tuned by eye against reference video and barista playtests. This is the biggest threat to the "feels like real milk" bar.
2. **Edge sharpness vs. resolution on A12.** Rosetta leaves are about 1 mm wide [practice]. At 512² over a 90 mm cup a texel is 0.18 mm [derived], which is enough only if numerical diffusion is controlled (MacCormack, no explicit dye diffusion, foam-viscosity damping). If it isn't, patterns smear and read as cartoon blobs. The budget must be proven on a real XS/XR early.
3. **Recognition reliability on messy real pours.** Twelve patterns, several of them near neighbours (heart / ripple heart / winged heart, stacked tulip / multi-layer tulip), have to be classified from user-made shapes. A related study found pixel-difference similarity sometimes disagreed with human judges ([Kawai et al., GI 2020](https://graphicsinterface.org/wp-content/uploads/gi2020-28.pdf)). Mitigation: structural features, an abstain/"unrecognized" outcome, a synthetic fixture set, and a small barista-rated calibration set.

Honourable mention: **finger occlusion.** The finger covers exactly the spot where the white is being drawn. Plan to offset the stream from the fingertip, or render a spout, and test early.

---

## 1. Physics of real latte art

### 1.1 The two materials

**Crema** (espresso foam) [src: [Illy & Navarini 2011, *Food Biophysics*](https://pmc.ncbi.nlm.nih.gov/articles/PMC3140933)]:

- A "velvety thick, reddish-brown foam". It is metastable, lasts up to about 40 min, and should be at least 10% of the espresso volume.
- Foam density is 0.40–0.60 g/mL. Bubbles are about 10–150 µm (essentially monomodal for arabica).
- It starts as a wet bubbly foam and ages into a dry polyhedral foam.
- **Tiger-skin pattern:** arabica crema is reddish-brown with a "tiger skin" pattern, attributed to very fine coffee particles and cell-wall fragments in the foam. Robusta crema is darker with grey tones and larger bubbles.
- The liquid phase is about 0.5 mPa·s at 70 °C (about 1.4 at 25 °C). Surface tension is about 46–50 mN/m at 20 °C.
- The CO₂ from roasting is what forms the foam.
- A practitioner source says striping is often blamed on channeling, but there is little evidence for that ([honestcoffeeguide](https://honestcoffeeguide.com/what-is-coffee-crema/), secondary).

**Microfoam** (steamed milk):

- **Desired properties** [src: [Abbott, *Practical Surfactants: Latte foams*](https://www.stevenabbott.co.uk/practical-surfactants/latte.php)]: wet (high liquid fraction), fine bubbles, stable for minutes, moderate viscosity, and low yield stress for pourability. Smaller bubbles drain more slowly and make a stiffer foam, and a foam that is too stiff makes latte art impractical. Steam itself condenses, so the foam is an air foam entrained by steam.
- **Steam-injected milk foam rheology** [src: [Jimenez-Junca, Gumy, Sher, Niranjan 2011, *J. Food Sci.* 75(9)](https://reading-pure-test.eprints-hosting.org/27485/)]: it has a yield stress. Yield stress and moduli rise as the foam destabilizes, scaling with gas volume fraction φ, Sauter bubble radius R₃₂, and surface tension. Past the yield point it is shear-thinning (modified Cross model).
- **Gas fraction by height** [src: [KU Leuven in-situ frother study](https://lirias.kuleuven.be/retrieve/646968)]: gas fraction varies from nearly 100% at the top of a foam column to below about 64% at the bottom as liquid drains. Yield stress rises strongly during early drainage. Flow behaviour depends mainly on bubble size distribution and gas fraction.
- **Why latte art uses microfoam** [secondary: [Wikipedia "Microfoam"](https://en.wikipedia.org/wiki/Microfoam), citing Rao's *Professional Barista's Handbook* and Kamath et al. 2008]: it is steamed to about 70 °C, and its fine, uniform bubbles give patterns definition and stability. Macrofoam disperses more readily. Whole milk forms smaller, more homogeneous bubbles than skim.
- **Why patterns hold** [secondary, popular: [Live Science](https://www.livescience.com/55696-how-does-latte-art-work.html), quoting fluid physicist Emilie Dressaire]: the foam is viscoelastic (it springs back from small deformations and flows when pushed hard enough), and its slow, honey-like laminar flow stops white and brown from mixing.

**Modelling consequences:**

- Foam is buoyant relative to the espresso liquid. Bulk liquid is about 1.0 g/mL, and microfoam has a substantial gas fraction.
- Foam is far more viscous than espresso and has a yield stress, so it moves as coherent rafts. That is why shapes keep sharp edges.
- Liquid milk (about 1.03 g/mL) is slightly denser than the espresso liquid.
- Steamed milk in the pitcher is stratified. Drier foam sits on top, and the pour mixes it with liquid milk at the spout.

### 1.2 Why a high pour sinks and a low pour floats

**Impact speed** [derived]: free fall gives v = √(2gH).

| Spout-to-surface height H | Impact speed v |
|---|---|
| 2 cm | 0.63 m/s |
| 5 cm | 0.99 m/s |
| 10 cm | 1.40 m/s |
| 15 cm | 1.72 m/s |

By continuity, the stream also thins as it accelerates (cross-section ∝ 1/v), so a high pour arrives as a thin, fast jet.

**Mechanism** [derived, consistent with plunging-jet physics]:

- **High pour.** The jet carries enough momentum per unit area to punch through the thin, buoyant crema raft and the top of the liquid and travel under the surface. The milk mixes into the body of the drink, the level rises, and the crema is lifted on top. It isn't covered, so no white appears. The canvas does lighten as milk mixes in [practice].
  - Plunging-jet entrainment and penetration are reviewed in [Kiger & Duncan 2012, *Annu. Rev. Fluid Mech.* 44:563](https://annualreviews.org/content/journals/10.1146/annurev-fluid-122109-160724).
  - A related but different system shows the same kind of threshold: in [Xue et al. 2017, *Nature Communications* 8:1960, "Laboratory layered latte"](https://eprints.whiterose.ac.uk/158294/1/10_2017_Nature%20Communication_Laboratory%20Layered%20Latte.pdf), layering appears only above a critical injection velocity, and a faster pour "punches through". That paper studies espresso poured into milk and double-diffusive layering, not foam art. Use it as an analogy for momentum thresholds, not as a latte-art model.
- **Low pour.** With the spout almost touching the surface, the stream arrives slowly and wide. Its momentum can't overcome the buoyancy and yield stress of the foam it carries, so the foam stays at the surface. Continued flow then pushes from underneath, spreading the white raft outward as a surface source.
  - The pitcher also tips further near the end of the pour, so more of the foam-rich top layer leaves the spout [practice].
  - A latte-art pitcher patent describes the same split in plain terms: stream volume and energy decide whether foam is pulled below the surface, dispersed across it, or floated in heaping mounds ([US 11800950](https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/11800950); a patent, not peer-reviewed).

**For the simulation:** the sink/float split should be a smooth function of the momentum flux ρv²·A compared with a foam-retention threshold set by buoyancy and yield stress. The app drives H automatically, so Q and finger speed are the user's levers.

### 1.3 How the push and the cut-through form shapes [practice, translated into simulation primitives]

| Pattern (v1 set) | Pour moves | Simulation primitives |
|---|---|---|
| Monk's head / dot | Low pour at one spot; the white disk grows | Point source q>0 depositing F; foam viscosity keeps the disk round; the raft drifts away from the spout side |
| Heart | Monk's head, then lift and pull straight through | Disk + line sink with drag along the path: surface flow converges on the cut line and drags the disk's near edge into two lobes and a point |
| Ripple / wiggle heart | Heart with lateral oscillation while pushing | Oscillating source: each swing deposits a crescent, and the advancing push folds the crescents into nested chevrons |
| Simple / stacked / multi-layer tulip | Push, stop (or lift), push again behind the first; finish with a cut | Repeated sources: each new blob pushes the previous ones forward and compresses them into crescents (the stack); cut at the end |
| Winged heart | Wiggle base that wraps around a heart | Wiggle deposits spread laterally, then a centered push nests inside, then a cut |
| Rosetta | Wiggle while retreating toward the near edge, then a cut back through | Oscillating source moving backward: leaves from crescent fronts, central stem from the final line sink |
| Stacked hearts | Several small push-and-cut units in sequence | Sources with short line sinks between them |
| Basic swan / swan with ripple base | Rosetta body off-axis, a wing, then a neck drawn as a thin high-momentum line ending in a small head deposit | Oscillating source, then a curved line sink, then a final small source |
| Winged rosetta | Rosetta with wiggle wings wrapped around the base | As rosetta, with lateral oscillating sources first |

Physical points the primitives must reproduce:

- **Front folding.** A foam raft is pushed from behind by a source while its leading edge is held back by its own viscosity and yield stress, so it buckles into crescents.
- **Convergence at the cut.** A thin, fast line drags the surface down and along. White on both sides of the line is pulled together, giving the heart point and the rosetta stem.
- **Contrast loss from over-mixing.** WLAC explicitly penalises "unintentional mixing/blurring" ([§14.2.3](https://static1.squarespace.com/static/5c748146d86cc967369b1f7e/t/64dca71d3bb5c639413fe75b/1754879965736/2023+WLAC+Rules+%26+Regulations.pdf)). In the simulation, a jet whose momentum sits near the threshold should partially mix F into M instead of depositing it cleanly. That produces the beginner's muddy pour for free.

### 1.4 The role of cup tilt

- **Hydrostatics** [derived]: a liquid at rest keeps a horizontal free surface whatever the vessel does. Tilting the cup doesn't tilt the liquid. It changes where the surface meets the cup wall.
- **Why baristas tilt** [practice]:
  1. Liquid pools toward the low rim, close to the spout, so the drop is short and the stream can sit very low (float) without the pitcher hitting the cup.
  2. The free surface near the low rim is shallow, so a push spreads across the surface instead of diving.
  3. Leveling the cup gradually as it fills keeps it from overflowing and lets the raft spread out and center.
- **In the app:**
  - Take the gravity vector from `CMDeviceMotion` and express it in the cup frame. This sets the bowl geometry the height field sees, so the fill region and depth under the stream follow the tilt.
  - Angular acceleration from the user rotating the phone sets off slosh in the height-field layer. That slosh drives drift in the surface layer, so a jerky tilt visibly disturbs the art.
  - Core Motion's device-motion service provides attitude, gravity, and user acceleration, at update rates "usually at least 100 Hz" ([Apple: Getting processed device-motion data](https://developer.apple.com/documentation/coremotion/getting-processed-device-motion-data)).
  - Since the app sets pitcher height automatically from fill level and tilt, the switch from a high to a low pour should be keyed to "cup is nearly level and about half full" or more. That matches the decided interaction model.

### 1.5 Literature gap

- Searches of arXiv, APS DFD / Gallery of Fluid Motion, *Physics of Fluids*, *JFM*, and *Soft Matter* found **no study of free-pour latte-art pattern formation**.
- The closest primary sources are foam rheology (1.1), plunging jets, and the layered-latte paper.
- So Pourfect's pattern-level behaviour has to be calibrated empirically. Recommended: film 20–30 real pours top-down at 120–240 fps, with cup tilt logged (a phone strapped to the cup works), and fit the jet sub-model parameters to match. This is the core of risk #1.

---

## 2. Real-time simulation approaches

### 2.1 Comparison

| Approach | What it captures | What it misses | Cost on A12 | Verdict |
|---|---|---|---|---|
| **2D stable fluids** with several advected fields ([Stam 1999](https://pages.cs.wisc.edu/~chaol/data/cs777/stam-stable_fluids.pdf); [GPU Gems 38](https://developer.nvidia.com/gpugems/gpugems/part-vi-beyond-triangles/chapter-38-fast-fluid-dynamics-simulation-gpu); [Ten Minute Physics #17](https://matthias-research.github.io/pages/tenMinutePhysics/index.html)) | Swirl, folding, advection of white and brown, wiggle chevrons | Spreading from a point (needs divergence ≠ 0), fill level, tilt/slosh, viscosity contrast | Low; proven on mobile browsers ([WebGL-Fluid-Simulation](https://github.com/PavelDoGreat/WebGL-Fluid-Simulation)) | Core of the recommendation, with the changes in 2.2 |
| **Shallow water / height field** ([Chentanez & Müller 2010](https://matthias-research.github.io/pages/publications/hfFluid.pdf); [TMP #20](https://matthias-research.github.io/pages/tenMinutePhysics/index.html)) | Fill level, tilt, slosh, waves, mass added by the pour; explicit and cheap (256² in about 1.3 ms on a 2010 GTX 480, Table 2) | Depth-averaged velocity is a poor proxy for the surface shear that folds foam; surface material needs its own advection | Very low at 64²–128² | Use as the bulk/tilt layer |
| **2.5D layered model** (surface flow + material layers + height field). Precedent: [Curtis et al. 1997, watercolor](https://www.cs.princeton.edu/courses/archive/fall00/cs597b/papers/curtis97.pdf) used a shallow-water layer plus pigment and capillary layers | Everything in the realism bar at the scale it's seen | True 3D under-surface flow (not visible anyway) | Low–moderate | **Recommended** |
| **Lattice Boltzmann 2D** (e.g. [lattice-boltzmann-simulator](https://github.com/rafaelanderka/lattice-boltzmann-simulator)) | Local, very GPU-friendly | Stability at low viscosity; variable viscosity is awkward; no clear gain over 2.2 | Moderate | Not recommended |
| **FLIP** ([TMP #18](https://matthias-research.github.io/pages/tenMinutePhysics/index.html)) | Splashes, 3D free surface | Millimetre-scale surface patterns need very many particles; rendering a thin foam surface from particles is hard | High in 3D | No |
| **SPH** | Free surface, mixing | Same resolution problem; noisy surfaces | High | No |
| **MLS-MPM** ([FluidLab](https://ar5iv.labs.arxiv.org/html/2303.02346)) | Multi-material: coffee inviscid, frothed milk viscous Newtonian; FluidLab even has latte-art pouring and stirring tasks | Resolution: 64³ grid, about 1,000 particles per fluid, 10 substeps per 2 ms step, and real time only on an RTX 3090 | Far beyond budget | No (but see 5.6) |

### 2.2 Recommended solver design (per frame, fixed dt = 1/60 s)

1. **Inputs.** Touch is sampled at display rate and interpolated as a stream path within the step. The automatic height H(t) and flow Q(t) come from fill level and tilt. Gravity in the cup frame comes from Core Motion.
2. **Height-field step** (64²–128²): add pour mass at the impact point, step the shallow-water equations with the cup-bowl bottom and the tilted gravity, then read the surface drift velocity and fill level.
3. **Jet sub-model** produces a source/sink map q(x), momentum injection f(x) (drag along the stream's motion, radial outflow for floats), and material deposition: F where foam floats, M where milk sinks.
4. **Surface velocity** (256², RG16Float):
   - add forces f and the height-field drift;
   - MacCormack advection;
   - variable-viscosity implicit diffusion, with ν(F) rising steeply with foam thickness (10–20 Jacobi iterations);
   - optional light vorticity confinement ([GPU Gems 38](https://developer.nvidia.com/gpugems/gpugems/part-vi-beyond-triangles/chapter-38-fast-fluid-dynamics-simulation-gpu); keep it subtle, because foam flow is laminar);
   - divergence minus q, pressure solve (warm-started from last frame), subtract gradient.
5. **Materials** (512²–1024², RGBA16Float: F, C, M, age): MacCormack advection with min/max clamping, and no explicit diffusion of F. Model slow foam drainage and aging in "age", and crema fading where foam covers it.
6. **Solid boundary:** the cup wall is a circular mask with free-slip velocity. Foam tends to stick and climb at the wall (the meniscus), so add a small wall adhesion term to F.

**Pressure solver choice:**

- **Jacobi** is the GPU-friendly baseline. GPU Gems recommends 40–80 iterations and warns that error becomes noticeable below 20.
- **Red-black Gauss–Seidel with over-relaxation** converges faster per iteration. The latte-art toy uses SOR with 20 iterations at 180 resolution and ω = 1.4 ([p-sun `FluidScene.ts`](https://github.com/p-sun/typescript-fluid-simulator)).
- **Multigrid** is the upgrade path if fine detail needs more accuracy. GPU studies report better accuracy than Jacobi at equal time cost: a real-time 2D GPU multigrid fluid by Zhou & Man ([PDF](https://shizhezhou.github.io/projects/RealtimeMultigrid2DFluid/multigridrealtimefluid.pdf)), and a separate result, seen only in a search snippet and not read in full, of up to 3× Jacobi's accuracy (Glimberg et al.). It adds complexity (restriction/prolongation passes), so only adopt it if the spike shows Jacobi/SOR blurring detail.
- **Warm-start the pressure** from the previous frame. The p-sun code zeroes it every step, which wastes iterations.

### 2.3 Existing latte-art simulation work

- **Hu & Chi, "Digital Latte Art," SIGGRAPH Asia 2013 Posters** ([ACM DL](https://dl.acm.org/doi/pdf/10.1145/2542302.2542344)): a 2D fluid solver in OpenGL shaders for painting with milk and coffee, built on Prideout's GPU Navier–Stokes. It accounts for milk viscosity, and Kawai et al. describe its milk flow as "quite similar to that in actual latte art". The full text was behind a 403, so details come from search snippets and the GI 2020 related-work section.
- **p-sun/typescript-fluid-simulator** ([GitHub](https://github.com/p-sun/typescript-fluid-simulator)): a hobby latte-art simulator in the browser.
  - It is a port of the Ten Minute Physics Eulerian solver to TypeScript.
  - Its "Latte Scene" runs at 180 resolution, 20 SOR iterations, ω = 1.4, with a 0.97 velocity drag.
  - Milk is a "smoke" density field, plus a separate chocolate field.
  - The pour is a moving circular obstacle, and the milk speed decays to zero over 6 s ("the milk flow slows down while you fill up the cup").
  - It shows that a cheap 2D solver already reads as latte art. It also shows what's missing: no sink/float, tilt, or fill level, and an obstacle hack instead of a source term.
- **FluidLab** ([ICLR 2023](https://ar5iv.labs.arxiv.org/html/2303.02346)): MLS-MPM in Taichi. Its latte-art tasks pour milk into coffee or stir a frothed-milk layer toward a goal pattern, using a Chamfer-distance loss on particles. It's useful as a reference for scoring by shape distance, not as a runtime.
- **Kawai, Kodama, Takahashi**: a free-pour support system that shows pouring paths from design templates (IEVC 2019), and an etching support system using projection mapping ([GI 2020](https://graphicsinterface.org/wp-content/uploads/gi2020-28.pdf)). The latter scores similarity by background subtraction against templates (section 5).
- **Pikalo, "Latte Art Machine," SIGGRAPH 2008** ([ACM](https://dl.acm.org/doi/abs/10.1145/1401615.1401637)): inkjet printing onto foam. Not a simulation.
- **App Store "Latte Art Game"** ([listing](https://apps.apple.com/us/app/id6761272317)): an iPad free-pour simulator that claims custom physics and star scoring. I couldn't verify how realistic it is. It's the closest competitor found.

---

## 3. Performance budget and Metal specifics

### 3.1 Device facts [src: [Metal Feature Set Tables PDF, Oct 2026](https://developer.apple.com/metal/Metal-Feature-Set-Tables.pdf)]

| | A12 (XS/XR) | A13 | A14 | A15/A16 | A17 Pro / A18 |
|---|---|---|---|---|---|
| GPU family | Apple5 | Apple6 | Apple7 | Apple8 | Apple9 |
| Metal 3 / 4 | **No** ("Metal") | No | Yes | Yes | Yes |
| Max threads per threadgroup | 1024 | 1024 | 1024 | 1024 | 1024 |
| Threadgroup memory | 32 KB | 32 KB | 32 KB | 32 KB | 32 KB |
| Nonuniform threadgroups | Yes (Apple4+) | Yes | Yes | Yes | Yes |
| Read/write textures in functions | Yes (Apple4+) | Yes | Yes | Yes | Yes |
| SIMD-scoped permute (shuffle) | **No** (Apple6+) | Yes | Yes | Yes | Yes |
| SIMD-scoped reduction | No | No | Yes (Apple7+) | Yes | Yes |
| Filtering of 32-bit float textures (R32F/RG32F/RGBA32F) | **No** | No | No (some iPadOS exceptions) | No (some iPadOS exceptions) | **Yes** |
| Filtering/write of R16F, RG16F, RGBA16F | Yes ("All") | Yes | Yes | Yes | Yes |

Other platform facts:

- iOS 18 is the last release for the XS, XS Max, and XR. iOS 26 requires an iPhone 11 / A13 or later ([MacRumors](https://www.macrumors.com/2025/06/09/ios-26-supports-iphone-11-and-newer/); [9to5Mac](https://9to5mac.com/2025/07/24/ios-26-supports-these-recent-iphones-but-drops-three-models/)). The A12 floor therefore stays frozen at iOS 18 capabilities.
- XS and XR displays are 60 Hz. iPhone 15 and 16 (non-Pro) are also 60 Hz. Only the Pro models have 120 Hz ProMotion.
- To unlock above 60 Hz on iPhone, set `CADisableMinimumFrameDurationOnPhone = YES` in Info.plist and request a higher `preferredFrameRateRange` / `preferredFramesPerSecond` ([Apple forums summary](https://developer.apple.com/forums/thread/783493); [WWDC21 10147](https://developer.apple.com/videos/play/wwdc2021/10147)).

**Implications:**

- Store anything you sample with bilinear filtering (velocity, materials) as half float: RG16Float or RGBA16Float. Hardware filtering of 32-bit formats isn't available on A12–A16.
- Keep pressure in R32Float and access it with `read()` (no filtering needed), because half precision is marginal for Poisson residuals.
- Don't rely on `simd_shuffle` or SIMD reductions in the A12 path. Do any reductions (fill level, foam coverage) with threadgroup memory, or once at end of pour on the CPU.
- Don't plan on Metal 3 features (mesh shaders, MetalFX temporal) for the floor devices.

### 3.2 Resolution needed [derived/practice]

- An 8–12 oz latte cup surface is about 80–95 mm across [practice].
- Finest features: rosetta leaves and the gaps between them are about 1–2 mm; heart lobes are 20–40 mm [practice].
- Texel size across 90 mm:

| Grid | Texel size |
|---|---|
| 256² | 0.35 mm |
| 512² | 0.18 mm |
| 1024² | 0.09 mm |

- A 1 mm line needs at least about 4–6 texels to survive advection without visibly blurring. So **512² is the minimum for the material layer**, 1024² is preferred, and **256² is enough for velocity**: the flow structures that shape foam are several millimetres across.

### 3.3 Budget per device tier [estimate]

| Tier | Devices | Physics (all tiers identical) | Materials | Render | Display |
|---|---|---|---|---|---|
| Floor | XS/XR (A12), 11 (A13) | 256² velocity, dt 1/60, 40 Jacobi (warm start) or 20 RB-SOR, 10–20 viscosity iterations, 128² height field | 512² RGBA16F | Cup region at native resolution | 60 Hz |
| Mid | 12–14, 15/16 non-Pro (A14–A18) | same | 1024² | native | 60 Hz |
| High | 15 Pro / 16 Pro (A17 Pro, A18 Pro) | same | 1024² | native, more lighting samples | 120 Hz render and touch; physics stays at dt 1/60 (interpolate materials for display) |

**Rationale for identical physics:** scores and mastery must mean the same thing on every phone. Changing the grid or dt changes the outcome of a pour. Only visual fidelity scales. If the floor can't hold 256² at 60 fps, drop all tiers to 192², not just the floor.

**Per-frame cost model on the floor** [estimate]:

- Velocity work is about 70 dispatches over 65k cells, roughly 4.5M simple kernel invocations of a few texture reads each. Materials add about 0.8M MacCormack texel updates at 512².
- The working set: velocity RG16F at 256² is 256 KB; pressure R32F is 256 KB × 2 (ping-pong); materials RGBA16F at 512² are 2 MB × 2. That's about 5 MB, of the order of the A12's 8 MB cache (per [Wikipedia: Apple A12](https://en.wikipedia.org/wiki/Apple_A12); the GPU-side cache hierarchy isn't documented publicly).
- The bottleneck is likely dispatch serialization of many small passes, not ALU. To reduce dispatch count, fuse passes and do several Jacobi iterations per dispatch on threadgroup-memory tiles with halos (a 16×16 tile plus a 4-cell halo is under 5 KB of the 32 KB).
- Budget: physics ≤ 6 ms and shading ≤ 4 ms, leaving at least 6 ms for UI and thermal headroom on a 16.7 ms frame.

### 3.4 What isn't known

- I found no published measurement of a Metal grid fluid solver on an iPhone. The Swift/Metal stable-fluids port [aidancornelius/fluidSolver](https://github-users.yhajoa.workers.dev/aidancornelius/fluidSolver) claims about 60 fps at very large grids, but only on macOS.
- Other iOS Metal fluid repos to study: [andreipitis/FluidDynamicsMetal](https://github.com/andreipitis/FluidDynamicsMetal), [hagmas/MobileFluidSimulation](https://awesome.ecosyste.ms/projects/github.com%2Fhagmas%2FMobileFluidSimulation). None of them reports frame rates.
- Apple doesn't publish GPU FLOPS for the A12 (the Wikipedia article gives none). Hence the spike below.

### 3.5 Benchmark spike (do this first)

1. Build the bare solver: 256² velocity, 512² materials, 40 Jacobi, MacCormack, and a trivial shade.
2. Run it on a physical XS or XR (the Simulator is meaningless for this).
3. Measure with Xcode's Metal System Trace / GPU counters, and with `MTLCommandBuffer.gpuStartTime` / `gpuEndTime`.
4. Run a 60 s continuous pour to observe thermal state (`ProcessInfo.thermalState`).
5. **Pass criteria:** p95 frame time under 16.7 ms and sim GPU time under 6 ms after 60 s.

### 3.6 Metal implementation notes

- **Ping-pong.** Allocate two textures per evolving field and swap references after each pass. GPU Gems calls this render-to-texture with swapped IDs, and it costs the same at any texture size. Use `storageMode = .private` and `usage = [.shaderRead, .shaderWrite]`.
- **One command buffer per frame** with one compute encoder for all simulation passes (Metal orders dispatches within a serial compute encoder), then one render pass. Triple-buffer the uniforms with a semaphore.
- **Threadgroups.** Use `dispatchThreads(_:threadsPerThreadgroup:)`, since nonuniform threadgroups are supported on Apple4+ so edge tiles are handled for you. Size the threadgroup from the pipeline's `threadExecutionWidth` × (`maxTotalThreadsPerThreadgroup` / width), or a 16×16 or 32×8 tile; benchmark both ([Apple: Calculating threadgroup and grid sizes](https://developer.apple.com/documentation/metal/calculating-threadgroup-and-grid-sizes)).
- **Math precision.** Do velocity and material math in `half`, and pressure in `float`.
- **Sampling.** Use `sampler(filter::linear, address::clamp_to_edge)` for advection reads of half textures, and `read()` for stencil reads.
- **Determinism for tests.** Compile shaders with safe math: `MTLCompileOptions.mathMode = .safe` (iOS 18+, replaces `fastMathEnabled`) ([Apple docs](https://developer.apple.com/documentation/metal/mtlcompileoptions/mathmode)) or the matching build setting for the default library. Don't assume bit-exact results across GPU generations. Tests compare fields within tolerances, or run the recognizer on stored fixtures (section 5.5).
- **Fixed timestep with an accumulator.** Decouple physics from the display link. Read the final fields back with one blit to a shared buffer at end of pour, never per frame.
- **Function specialization.** Use function constants for quality tiers instead of runtime branches ([Apple sample](https://developer.apple.com/documentation/metal/using-function-specialization-to-build-pipeline-variants)).

---

## 4. Rendering realism

### 4.1 Optical basis [src: [Narasimhan et al. 2006, SIGGRAPH](https://cseweb.ucsd.edu/~ravir/dilution.pdf), Table 1]

The paper measured scattering coefficients for "Coffee (espresso)" and "Milk (lowfat / reduced / regular)" in diluted form:

- **Regular milk:** σs ≈ σt (almost no absorption), with scattering rising toward blue (R/G/B 1.19 / 1.33 / 1.46 × 10⁻² mm⁻¹ diluted) and strongly forward phase (g ≈ 0.68–0.75).
- **Espresso:** single-scattering albedo σs/σt of about 0.62 / 0.55 / 0.49 (R/G/B) [derived from the table]. It absorbs more blue, which is why it reads as reddish-brown.

**Use:** render foam as an optically thick, non-absorbing, slightly blue-white scatterer. Render crema and espresso as an absorbing brown medium. Blend by foam optical depth: white = 1 − exp(−k·F). Thin foam then shows crema through it, which gives naturally soft but defined edges instead of a hard cut-out.

### 4.2 Crema color and tiger-striping

- **Base palette:** reddish-brown crema (arabica) with "tiger skin" mottling from fine particles [src: Illy & Navarini].
- **Mottling:** procedural domain-warped noise in crema-texture coordinates that are advected with the flow, so the stripes stretch and fold as the surface moves. Advecting texture coordinates is the same idea Chentanez & Müller use for their surface detail ("FFT texture coordinate advection", Table 2 caption). Blend two coordinate sets reset out of phase to limit stretching.
- **Canvas lightening:** lerp the crema toward a lighter milk-coffee brown by M, the milk that went under [practice: over-mixing gives a pale, low-contrast canvas]. A ring of darker, older crema persists at the wall.

### 4.3 Microfoam look

- WLAC judges reward a "bubble-free, smooth, glossy rich consistency" ([§14.2.2](https://static1.squarespace.com/static/5c748146d86cc967369b1f7e/t/64dca71d3bb5c639413fe75b/1754879965736/2023+WLAC+Rules+%26+Regulations.pdf)). Good microfoam has no visible bubbles: microfoam bubbles are microscopic, and even crema bubbles are 10–150 µm [src], below the size of a screen pixel at this scale.
- Render foam as glossy satin with a very low-amplitude normal perturbation and subtle thickness-driven shading (thicker foam is slightly raised).
- Show visible bubbles only as **defects**, spawned by the jet model when a pour is too high late or too turbulent. These feed the foam-quality score.

### 4.4 Specular highlight

- Use a standard GGX microfacet specular with Schlick Fresnel (water F0 ≈ 0.02) over a small HDR environment, such as a café window or soft box.
- Because the phone is the cup, tie the environment to world orientation from Core Motion, so the highlight slides across the surface as the user tilts. This is one of the cheapest and strongest "it's real" cues.
- Roughness: lower on espresso and crema, slightly higher on foam.

### 4.5 Meniscus at the cup edge

- Capillary length l_c = √(σ/ρg), with σ ≈ 0.047 N/m [src: Illy] → **≈ 2.2 mm** [derived]. The surface curves up to meet the ceramic over about 2 mm.
- Render a narrow band with normals bending toward the wall (a bright reflected rim line), a thin dark line where the liquid meets the cup, and foam that slightly climbs the wall.

### 4.6 Cup tilt on screen

- Render the cup interior as a simple 3D ceramic bowl mesh, with the camera fixed to the phone.
- Draw the liquid as a plane that stays level in the world, clipped by the bowl. As the phone tilts, the liquid ellipse slides toward the low rim and the exposed ceramic grows on the high side.
- The fill level from the height field sets the plane height. Slosh adds a low-frequency height displacement. The 2D simulation fields are mapped onto this plane.
- Honour Reduce Motion by damping the slosh amplitude (an HIG requirement from CLAUDE.md).

---

## 5. Recognizing and scoring the pattern

### 5.1 What judges score [src: WLAC 2023 Rules §14.2]

| WLAC criterion | Computable metric from the final simulation fields |
|---|---|
| Patterns match the presented picture (§14.2.1) | Drill mode: IoU and symmetric Chamfer distance of the pose-normalized white mask vs. the target template |
| Visual foam quality: bubble-free, smooth, glossy (§14.2.2) | Defect bubbles spawned, foam age/drainage, coverage holes |
| Contrast between ingredients; blurring penalized (§14.2.3) | Mean foam-to-crema optical-depth step across the white boundary; blur width (boundary gradient spread); fraction of area with intermediate F or high M |
| Harmony, size, position; aligned with the handle at 3 o'clock (§14.2.4) | Centroid offset from cup center, white-area fraction, principal-axis angle vs. handle axis, spacing and balance of elements |
| Difficulty successfully achieved (§14.2.5) | Tier of the recognized pattern, only if recognized with confidence |

### 5.2 Options compared

- **Pure image comparison** (pixel difference, background subtraction, SSIM, or a generic embedding such as Vision's `VNGenerateImageFeaturePrintRequest`, iOS 13+ ([Apple docs](https://developer.apple.com/documentation/vision/vngenerateimagefeatureprintrequest))):
  - Simple, and good for drill-mode matching.
  - But Kawai et al. found cases where background-subtraction similarity disagreed with how humans rated similarity ([GI 2020 §4.4.3](https://graphicsinterface.org/wp-content/uploads/gi2020-28.pdf)).
  - Generic embeddings are opaque, aren't trained on latte art, and are hard to unit-test for why a pour failed.
- **Pure gesture-sequence analysis** (for example the [$1 / $P / $Q recognizers](https://depts.washington.edu/acelab/proj/dollar/index.html); $Q is designed for low-powered mobiles):
  - Cheap and explains intent.
  - But in a physical simulation the same gesture can produce a ruined cup (too high, too fast), and an unconventional gesture can produce a perfect heart. Scoring gestures would contradict "what appears in the cup is the result of what the hand did".
- **Hybrid (recommended).** The surface decides class and score. The gesture log gives a prior, breaks ties, and produces coaching text.

### 5.3 Recommended pipeline

1. **Input:** the final F (foam optical depth) and M fields, downsampled to a fixed 256² in cup coordinates. Same on every device.
2. **Segment** the white mask at an optical-depth threshold and remove specks.
3. **Normalize pose:** centroid; principal axis from second moments, with the sign set by the side with more mass (the head of a heart or tulip); scale by cup radius. Keep the raw values for the size/position score.
4. **Structural features:**
   - width profile w(s) along the axis;
   - number of white/brown alternations along the axis (rosetta leaf count, ripple count);
   - connected components and their order along the axis (tulip stack count, stacked hearts);
   - a thin axial line at the tail (cut-through present: heart vs. monk's head);
   - mirror-symmetry IoU about the axis;
   - lateral crescents enclosing the base (wings);
   - an off-axis curved thin component ending in a small blob (swan neck and head).
5. **Templates:** for each of the 12 v1 patterns, produce several canonical results by running scripted reference pours through the simulator itself, so templates are physically achievable. Distance = weighted IoU + boundary Chamfer after alignment. This mirrors FluidLab's Chamfer-distance objective.
6. **Classify:** a rule-based decision on the structural features (counts are robust), refined by nearest-template distance and the gesture prior. Return "unrecognized" below a confidence threshold rather than guessing. A wrong unlock hurts more than a miss.
7. **Score** with the table in 5.1. Weights are calibrated on a small barista-rated set of simulation outputs (about 100–200 cups).
8. **Coaching** from the gesture log, for example: "lifted too early", "wiggle frequency too low (≈2 Hz; leaves merged)", "cup not leveled before the low pour".

### 5.4 Gesture log

Tokenize the input stream:

- **Tokens:** HighFill, Level, LowPush(duration, drift), Wiggle(count, frequency, amplitude, retreat speed), Pause/Lift, CutThrough(length, speed), Stop.
- **Per-pattern grammars** [practice]:
  - heart = LowPush → CutThrough
  - ripple heart = LowPush+Wiggle → CutThrough
  - tulip(k) = (LowPush → Pause){k} → CutThrough
  - rosetta = Wiggle(n ≥ 5, retreating) → CutThrough
  - swan = Wiggle(off-axis) → curved CutThrough → small LowPush
- Use $P-style point-cloud matching only for free-form strokes such as the swan neck.

### 5.5 Making it reliable and testable (fits the "fast tests only" rule in CLAUDE.md)

- **Input traces as the unit of truth.** Record every pour as a timestamped trace of touches, device motion, and the automatic height/flow. Replaying a trace through the simulation reproduces the pour (within GPU-generation tolerance).
- **Fixture library.** Run scripted reference traces for each pattern, plus perturbed variants (timing jitter, amplitude ±30%, tilt errors, late high pour), through the simulator once. Store the resulting 256² F/M fields as fixtures (half-float arrays or 16-bit PNG).
- **Recognizer and scorer as pure Swift** over these arrays, so unit tests run in milliseconds without a GPU. Assert on:
  - class (and abstain on garbage fixtures);
  - monotonicity (a more blurred version of a fixture never scores higher on contrast);
  - invariances (rotating or translating a fixture leaves class and symmetry unchanged).
- **Confusion matrix as a gate:** for example ≥ 95% correct on clean scripted fixtures, ≥ 85% on perturbed ones, and a false-unlock rate under 2% on garbage. Re-run it whenever the simulator is retuned, because tuning the physics shifts the fixtures.

### 5.6 Optional later

Train a small Core ML classifier on thousands of synthetic simulation outputs, which the simulator can generate offline and label for free. Use it as an extra feature, not a replacement for the explainable rules.

---

## 6. Haptics and audio

### 6.1 Core Haptics [src: [Apple HapticPalette sample](https://developer.apple.com/documentation/corehaptics/updating-continuous-and-transient-haptic-parameters-in-real-time)]

- **Support:** the sample runs on iPhone 8, 8 Plus, X, XR, XS, and XS Max with iOS 13 or later, so the A12 floor is covered. Check `CHHapticEngine.capabilitiesForHardware()` at runtime ([docs](https://developer.apple.com/documentation/corehaptics/chhapticengine/capabilitiesforhardware())).
- **Continuous texture:** create one `.hapticContinuous` event with a long duration (the sample uses 100 s), play it on a `CHHapticAdvancedPatternPlayer`, and modulate it with `CHHapticDynamicParameter` through `sendParameters(_:atTime:)`.
  - `hapticIntensityControl` multiplies the intensity by 0–1, so it can only reduce it. Author the event at maximum intensity.
  - `hapticSharpnessControl` adds −1…+1.
  - Use `CHHapticParameterCurve` for gradual ramps.
- **Transients:** pattern players are cheap to create and discard. Starting and stopping the engine is expensive, so start it once per pour session.
- **Audio session:** create the engine with `CHHapticEngine(audioSession: AVAudioSession.sharedInstance())` if the app also plays audio, so muting and routing stay consistent ([docs](https://developer.apple.com/documentation/corehaptics/chhapticengine/init(audiosession:))).

**Mapping** [design proposal]:

| Simulation state | Haptic |
|---|---|
| Flow Q (pressing) | Continuous intensity ∝ Q^0.7, floor at about 0.15 so a trickle is still felt |
| Stream height / impact speed (high fill vs. low pour) | Sharpness: high and thin = crisper (+), low and heavy = duller (−). The "drop" from high to low pour should feel like a clear change to a softer, heavier hum |
| Foam first surfaces (F crosses threshold under the stream) | One soft transient (intensity 0.5, sharpness 0.2): the "catch" baristas feel and see |
| Each wiggle direction reversal | Light transient (0.3 / 0.5), rate-limited so fast wiggles don't buzz |
| Cut-through | Short sharpness ramp up over 150 ms, then stop |
| Tilt slosh hitting the wall | Low-sharpness transient scaled by height-field wall impact |
| Cup nearly full / overflow risk | Rising intensity pulse train as a warning |

Keep haptic decisions on the main/simulation thread tied to the same fixed-step state the visuals use, so feel and sight stay in sync.

### 6.2 Audio

- **Physical basis:**
  - Liquid sound is mostly the ringing of newly formed bubbles. Minnaert's formula gives a bubble's resonant frequency from its radius, and a stochastic model synthesizes streams and pouring in real time from many single-bubble events ([van den Doel 2005, *ACM TAP* 2(4)](https://repository.gatech.edu/entities/publication/dcc121b6-5fdb-42db-b758-971522f01c70)). Later work coupled bubble sound to fluid solvers, including a real-time shallow-water simulator ([Harmonic Fluids](https://research.cs.cornell.edu/HarmonicFluids/harmonicfluids-lowres.pdf); [Sounding Liquids, UNC](https://gamma.cs.unc.edu/SoundingLiquids/soundingliquids.pdf)).
  - A filling vessel also produces an air-column resonance, like a pipe closed at one end, whose pitch rises as the air column shortens ([arXiv 2411.11222](https://arxiv.org/pdf/2411.11222); [arXiv 1903.00650](https://arxiv.org/pdf/1903.00650)).
  - In a wide, short latte cup this resonance is weak. Keep it subtle: f ≈ c/4L, with L the air gap from surface to rim [derived].
- **Implementation:** an `AVAudioEngine` with an `AVAudioSourceNode` render block ([docs](https://developer.apple.com/documentation/avfaudio/avaudiosourcenode)). The block generates:
  1. a bubble-grain layer: rate ∝ plunge energy (high pour = dense, bright, larger bubbles; low pour = sparse, soft), radius distribution shifted by height;
  2. a band-passed noise "stream" layer whose level follows Q;
  3. the faint rising cup resonance.
- Pass only a few smoothed parameters from the simulation to the render thread with atomics or a lock-free ring. Don't allocate or lock inside the render block.
- **Silent mode:** decide whether the pour respects the ring/silent switch (`.ambient` category) or not (`.playback`). Haptics carry most of the feel either way.

---

## Sources

**Physics and materials**

- Illy, E. & Navarini, L. (2011). Neglected Food Bubbles: The Espresso Coffee Foam. *Food Biophysics*. https://pmc.ncbi.nlm.nih.gov/articles/PMC3140933
- Jimenez-Junca, C. A., Gumy, J. C., Sher, A., Niranjan, K. (2011). Rheology of milk foams produced by steam injection. *J. Food Sci.* 75(9), E569–E575. https://reading-pure-test.eprints-hosting.org/27485/
- KU Leuven / Nestlé in-situ milk-foam rheology (gas fraction, yield stress, bubble size). https://lirias.kuleuven.be/retrieve/646968
- Abbott, S. Practical Surfactants: Latte foams. https://www.stevenabbott.co.uk/practical-surfactants/latte.php
- Xue, N. et al. (2017). Laboratory layered latte. *Nature Communications* 8:1960. https://eprints.whiterose.ac.uk/158294/1/10_2017_Nature%20Communication_Laboratory%20Layered%20Latte.pdf ; Princeton release: https://www.princeton.edu/news/2017/12/13/coffee-physics-layering-cafe-lattes-yields-insights-engineering-medicine-and
- Kiger, K. T. & Duncan, J. H. (2012). Air-Entrainment Mechanisms in Plunging Jets and Breaking Waves. *Annu. Rev. Fluid Mech.* 44:563–596. https://annualreviews.org/content/journals/10.1146/annurev-fluid-122109-160724
- Live Science, How Does Latte Art Work? (popular; quotes E. Dressaire). https://www.livescience.com/55696-how-does-latte-art-work.html
- Wikipedia: Microfoam (secondary). https://en.wikipedia.org/wiki/Microfoam ; Latte art (secondary). https://en.wikipedia.org/wiki/Latte_art
- US Patent 11800950, Multi spout latte art pitcher. https://image-ppubs.uspto.gov/dirsearch-public/print/downloadPdf/11800950
- World Coffee Events, 2023 World Latte Art Championship Rules & Regulations, §14.2. https://static1.squarespace.com/static/5c748146d86cc967369b1f7e/t/64dca71d3bb5c639413fe75b/1754879965736/2023+WLAC+Rules+%26+Regulations.pdf

**Simulation**

- Stam, J. (1999). Stable Fluids. SIGGRAPH '99. https://pages.cs.wisc.edu/~chaol/data/cs777/stam-stable_fluids.pdf
- Harris, M. (2004). Fast Fluid Dynamics Simulation on the GPU. *GPU Gems* ch. 38. https://developer.nvidia.com/gpugems/gpugems/part-vi-beyond-triangles/chapter-38-fast-fluid-dynamics-simulation-gpu
- Selle, A., Fedkiw, R., Kim, B., Liu, Y., Rossignac, J. (2008). An Unconditionally Stable MacCormack Method. *J. Sci. Comput.* 35. https://yingjie.math.gatech.edu/publications/SFKLR.pdf
- Chentanez, N. & Müller, M. (2010). Real-time Simulation of Large Bodies of Water with Small Scale Details. SCA 2010. https://matthias-research.github.io/pages/publications/hfFluid.pdf
- Müller, M. Ten Minute Physics (#17 Eulerian fluid, #18 FLIP, #20 height-field water). https://matthias-research.github.io/pages/tenMinutePhysics/index.html
- Curtis, C. et al. (1997). Computer-Generated Watercolor. SIGGRAPH '97. https://www.cs.princeton.edu/courses/archive/fall00/cs597b/papers/curtis97.pdf
- Xian, Z. et al. (2023). FluidLab. ICLR 2023. https://ar5iv.labs.arxiv.org/html/2303.02346
- Zhou & Man, realtime multigrid 2D fluid. https://shizhezhou.github.io/projects/RealtimeMultigrid2DFluid/multigridrealtimefluid.pdf
- Hu, C.-C. & Chi, M.-T. (2013). Digital latte art. SIGGRAPH Asia 2013 Posters. https://dl.acm.org/doi/pdf/10.1145/2542302.2542344
- Kawai, M., Kodama, S., Takahashi, T. (2020). Support System for Etching Latte Art by Tracing Procedure Based on Projection Mapping. GI 2020. https://graphicsinterface.org/wp-content/uploads/gi2020-28.pdf
- Pikalo, Latte Art Machine, SIGGRAPH 2008. https://dl.acm.org/doi/abs/10.1145/1401615.1401637
- p-sun/typescript-fluid-simulator. https://github.com/p-sun/typescript-fluid-simulator
- PavelDoGreat/WebGL-Fluid-Simulation. https://github.com/PavelDoGreat/WebGL-Fluid-Simulation
- iOS Metal fluid repos: https://github.com/andreipitis/FluidDynamicsMetal , https://github-users.yhajoa.workers.dev/aidancornelius/fluidSolver , https://awesome.ecosyste.ms/projects/github.com%2Fhagmas%2FMobileFluidSimulation

**Apple platform**

- Metal Feature Set Tables (PDF). https://developer.apple.com/metal/Metal-Feature-Set-Tables.pdf
- Calculating threadgroup and grid sizes. https://developer.apple.com/documentation/metal/calculating-threadgroup-and-grid-sizes
- MTLCompileOptions.mathMode. https://developer.apple.com/documentation/metal/mtlcompileoptions/mathmode
- Using function specialization to build pipeline variants. https://developer.apple.com/documentation/metal/using-function-specialization-to-build-pipeline-variants
- Getting processed device-motion data. https://developer.apple.com/documentation/coremotion/getting-processed-device-motion-data
- Updating continuous and transient haptic parameters in real time. https://developer.apple.com/documentation/corehaptics/updating-continuous-and-transient-haptic-parameters-in-real-time
- CHHapticEngine init(audioSession:). https://developer.apple.com/documentation/corehaptics/chhapticengine/init(audiosession:)
- AVAudioSourceNode. https://developer.apple.com/documentation/avfaudio/avaudiosourcenode
- VNGenerateImageFeaturePrintRequest. https://developer.apple.com/documentation/vision/vngenerateimagefeatureprintrequest
- ProMotion / CADisableMinimumFrameDurationOnPhone: https://developer.apple.com/forums/thread/783493 , https://developer.apple.com/videos/play/wwdc2021/10147
- iOS 26 device support (drops XS/XR): https://www.macrumors.com/2025/06/09/ios-26-supports-iphone-11-and-newer/ , https://9to5mac.com/2025/07/24/ios-26-supports-these-recent-iphones-but-drops-three-models/
- Wikipedia: Apple A12. https://en.wikipedia.org/wiki/Apple_A12

**Rendering, recognition, audio**

- Narasimhan, S. et al. (2006). Acquiring Scattering Properties of Participating Media by Dilution. SIGGRAPH 2006. https://cseweb.ucsd.edu/~ravir/dilution.pdf
- Wobbrock, J., Wilson, A., Li, Y. (2007). $1 Recognizer (and $N, $P, $Q). https://depts.washington.edu/acelab/proj/dollar/index.html
- van den Doel, K. (2005). Physically based models for liquid sounds. *ACM TAP* 2(4). https://repository.gatech.edu/entities/publication/dcc121b6-5fdb-42db-b758-971522f01c70
- Zheng, C. & James, D. Harmonic Fluids. https://research.cs.cornell.edu/HarmonicFluids/harmonicfluids-lowres.pdf
- Sounding Liquids (UNC). https://gamma.cs.unc.edu/SoundingLiquids/soundingliquids.pdf
- The Sound of Water: Inferring Physical Properties from Pouring Liquids. https://arxiv.org/pdf/2411.11222
- Making Sense of Audio Vibration for Liquid Height Estimation in Robotic Pouring. https://arxiv.org/pdf/1903.00650
- App Store: Latte Art Game (competitor). https://apps.apple.com/us/app/id6761272317
