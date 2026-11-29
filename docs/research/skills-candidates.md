# Agent skill candidates for Pourfect

Searched 2026-11-29 with `npx skills find` (skills CLI 1.9.1, skills.sh index). Repos were checked with the GitHub API, and the SKILL.md of each leading candidate was read. **Nothing has been installed.**

Install counts come from skills.sh telemetry and can be inflated. Stars and last-push dates come from GitHub on the same day.

## Recommended to install (shortlist)

| # | Skill | Install command | Why |
|---|---|---|---|
| 1 | `swiftui-pro` (Paul Hudson / twostraws) | `npx skills add twostraws/swiftui-agent-skill@swiftui-pro` | The most used SwiftUI best-practices skill (39.9K installs, 6.6K stars, updated 2026-10). It has references for accessibility, API currency and data flow, which covers the "native SwiftUI, Dynamic Type, accessibility" rules in CLAUDE.md. |
| 2 | `axiom-graphics` (Charles Wiltgen / Axiom) | `npx skills add charleswiltgen/axiom@axiom-graphics` | The only well-maintained skill for Metal on iOS: MTKView/CAMetalLayer setup, CADisplayLink and render loops, ProMotion 120 Hz, GPU debugging and thermal throttling. This is the base the fluid renderer runs on (1.3K installs, 1.3K stars, updated 2026-11). |
| 3 | `core-motion` (dpearson2699) | `npx skills add dpearson2699/swift-ios-skills@core-motion` | Covers CMMotionManager device motion, attitude, update intervals and battery, the Info.plist key, and common mistakes, for the cup-tilt input. Detailed (381 lines), targets iOS 26 / Swift 6.3 (4K installs, 1.3K stars). |
| 4 | `swiftui-liquid-glass` (Thomas Ricouard / Dimillian) | `npx skills add dimillian/skills@swiftui-liquid-glass` | Liquid Glass is new, so the model's own knowledge of it is the least reliable. Concise skill covering `glassEffect`, `GlassEffectContainer` and glass button styles, with a review workflow (6.5K installs, 4K stars). |
| 5 | `swift-testing-pro` (twostraws) | `npx skills add twostraws/swift-testing-agent-skill@swift-testing-pro` | Swift Testing (`@Test`, `#expect`, parameterized tests) for the fast unit tests CLAUDE.md asks for: pattern recognition, mastery counting, unlock rules (11.2K installs, 484 stars). |
| 6 | `axiom-xcode-mcp` (Axiom) | `npx skills add charleswiltgen/axiom@axiom-xcode-mcp` | CLAUDE.md says to build and verify through the Xcode MCP. This skill covers Apple's built-in Xcode MCP (`xcrun mcpbridge`: BuildProject, RunSomeTests, RenderPreview), including setup and troubleshooting. No MCP server is configured for this project yet. **If you choose XcodeBuildMCP instead, use `getsentry/mobilebuildmcp@mobilebuildmcp` in this slot** (the official skill for that server, Sentry org, 6.6K stars). |

Next in line if you want more: `twostraws/swiftdata-agent-skill@swiftdata-pro` (SwiftData), `dpearson2699/swift-ios-skills@swiftui-animation` (UI motion with Reduce Motion), `athevon/genjutsu@swiftui-graphics` (SwiftUI `.layerEffect`/`.colorEffect` Metal shaders), `charleswiltgen/axiom@axiom-media` (contains the best Core Haptics guide found, but as one of about 20 media sub-skills).

## Gaps: what the search did not find

- **No fluid-simulation skill for Metal or iOS.** All "fluid simulation" results are one of these:
  - Scientific Python (`k-dense-ai/scientific-agent-skills@fluidsim` and about 15 copies of it). This is the FluidSim CFD Python package, not real-time graphics.
  - WebGL/GLSL (`minimax-ai/skills@shader-dev`, `fluid-simulation.md` technique). Its stable-fluids/Navier-Stokes structure (advect, divergence, pressure solve, project) carries over in concept, but the code is WebGL2/JS.
  - Three.js or React (`avnehsbhatia/ultraui@three-fluid-simulation`, 8 installs; `react-spring-physics`).

  The grid or SPH solver, two-fluid (milk/espresso) mixing, and surface/foam advection will have to come from primary sources (Stam "Stable Fluids", GPU Gems ch. 38, Apple's Metal compute samples). `docs/research/latte-art-simulation.md` may already cover some of this.
- **No skill for crema or microfoam rendering**, or for rendering liquid surfaces on Metal in general. The closest are general shader skills (GLSL/ShaderToy-oriented).
- **No good Core Haptics skill on its own.** `prisma-labs-dev/apple-skills@corehaptics` is a 22-line index over two doc files. `johnrogers/claude-swift-engineering@haptics` (189 installs) and `axiom-haptics` (188, apparently folded into `axiom-media` now) are small. Core Haptics is a stable, older API, so the model's own knowledge is probably enough. Continuous pour haptics with `CHHapticAdvancedPatternPlayer` and dynamic parameters will need Apple's docs.
- **No AVAudioEngine or real-time audio skill** for audio that follows the pour stream. The closest is `charleswiltgen/axiom@axiom-avfoundation-ref` (221 installs, AVFoundation reference). The other results are speech recognition, CarPlay or MusicKit.
- **No skill for Metal 3 compute on iOS 18.** Apple's official Metal skills (below) target Metal 4, which needs iOS 26. That conflicts with the iOS 18 minimum.
- **No app icon skill specific to Pourfect's case** beyond Icon Composer tooling. Brand-identity skills are generic or web-focused.

## All candidates by area

Relevance: **H** = directly useful to Pourfect, **M** = useful in part or overlaps, **L** = off target.

### Metal, GPU shaders, compute

| Skill | Install | Covers | Source / trust | Rel. | Notes |
|---|---|---|---|---|---|
| axiom-graphics | `npx skills add charleswiltgen/axiom@axiom-graphics` | Router: Metal setup, MTKView/CAMetalLayer, render loops, ProMotion, GPU debugging, RealityKit, OpenGL→Metal migration | Charles Wiltgen, 1.3K installs, 1.3K stars, active | **H** | Shortlisted. Router skill; much of it is migration and RealityKit material Pourfect won't use. |
| axiom-ios-graphics / axiom-metal-migration(-ref/-diag) | `npx skills add charleswiltgen/axiom@axiom-ios-graphics` | Older or split versions of the above | Axiom, 160–190 installs | L | Redundant with axiom-graphics. |
| metal-shader-expert | `npx skills add curiositech/some_claude_skills@metal-shader-expert` | MSL, TBDR, half precision, function constants, compute, GPU profiling | curiositech, 552 installs, 278 stars | M | **Low-quality signals:** a "20 years Weta/Pixar" persona, philosophy filler, and a vague "evolution timeline". The useful tips (default to `half`, function constants, memoryless targets) are generic. Its `allowed-tools` references a firecrawl MCP. Use with caution. |
| creating-metal4-shader-pipelines, managing-metal4-resources, managing-metal4-synchronization, presenting-metal-drawables, using-gpucapture, debugging-rendering-issues | `npx skills add apple/game-porting-toolkit@creating-metal4-shader-pipelines` (etc.) | Metal 4 PSOs, MTL4Compiler, residency, sync, drawables, GPU capture | **apple** (official Apple org), 10–14 installs, 236 stars | M | Very trustworthy and detailed (252–326 lines), but written for **porting games to Metal 4**, often macOS-first. Metal 4 needs iOS 26, and Pourfect's minimum is iOS 18. `using-gpucapture` and `debugging-rendering-issues` may be useful whatever the Metal version. |
| shader-dev | `npx skills add minimax-ai/skills@shader-dev` | 36 GLSL/ShaderToy techniques, including fluid simulation, particles, noise, post-processing | MiniMax AI org, 2.9K installs, 13.9K stars | M | GLSL/WebGL only, but the fluid, noise and particle techniques carry over to MSL. Good reference to port from, not to install as-is. |
| metal-kernel | `npx skills add pytorch/pytorch@metal-kernel` | PyTorch MPS kernels | PyTorch, 3.2K | L | For ML kernels, not rendering. |
| apple-silicon | `npx skills add mohitmishra786/low-level-dev-skills@apple-silicon` | Apple Silicon low-level | mohitmishra786, 409, 304 stars | L | Systems programming, not GPU. |
| metal-shaders (lev-os), swiftui-shaders (anoop-design), shaderskit | various | MSL / SwiftUI shaders | 2–3 installs | L | Too few installs to trust. |

### Fluid / physics simulation

| Skill | Install | Covers | Source / trust | Rel. | Notes |
|---|---|---|---|---|---|
| fluidsim | `npx skills add k-dense-ai/scientific-agent-skills@fluidsim` | The FluidSim Python CFD framework | K-Dense AI, 2.2K installs, 58.9K stars | L | Scientific Python, not real-time. About 15 forks of it (`davila7`, `ovachiever`, `hkphysics`, ...) are copies. |
| three-fluid-simulation / cursor-fluid-simulation | `npx skills add avnehsbhatia/ultraui@three-fluid-simulation` | Three.js fluid effects | 7–8 installs | L | Web, and too few installs to trust. |
| physics-simulation | `npx skills add omer-metin/skills-for-antigravity@physics-simulation` | Generic game physics | omer-metin, 196 | L | Generic; not verified. |
| react-spring-physics | `npx skills add freshtechbro/claudedesignskills@react-spring-physics` | React spring animation | 2.9K | L | Web UI springs, not fluids. |

### SwiftUI animation, motion, and Metal shader effects

| Skill | Install | Covers | Source / trust | Rel. | Notes |
|---|---|---|---|---|---|
| swiftui-animation | `npx skills add dpearson2699/swift-ios-skills@swiftui-animation` | Springs, transitions, PhaseAnimator, KeyframeAnimator, matched geometry, SF Symbol effects, Reduce Motion | dpearson2699, 6K installs, 1.3K stars | **M** | Next in line. Good for UI motion around the simulator (gallery, unlocks), not for the pour itself. |
| swiftui-graphics | `npx skills add athevon/genjutsu@swiftui-graphics` | SwiftUI `.colorEffect/.layerEffect/.distortionEffect` Metal shaders, `.visualEffect`, Canvas, Liquid Glass | AThevon/genjutsu, 957 installs, 906 stars, re-verified 2026-09 | **M** | Next in line. Good for shader overlays on SwiftUI views (crema sheen, steam), but not the compute sim. Marked `internal: true`: it's meant to load from genjutsu's `paint` router, so it may depend on sibling files. |
| swiftui-motion | `npx skills add athevon/genjutsu@swiftui-motion` | Base layer for the above | genjutsu, 957 | M | Pair with swiftui-graphics if you install it. |
| swiftui-animation (jamesrochabrun) | `npx skills add jamesrochabrun/skills@swiftui-animation` | SwiftUI animation + Metal shader examples | 577 installs, 236 stars, last push 2026-01 | L | Older and less active; dpearson2699 is better. |
| guide-swiftui-animations | `npx skills add prisma-labs-dev/apple-skills@guide-swiftui-animations` | Animation guide | Prisma Labs, 353 | L | Sits in the repo's `disabled-skills/` folder, so the author has turned it off. |
| axiom-swiftui-animation-ref | `npx skills add charleswiltgen/axiom@axiom-swiftui-animation-ref` | Animation reference | Axiom, 212 | L | Overlaps with dpearson2699's skill. |
| swiftui-microinteractions | `npx skills add iamvishal16/swiftui-microinteractions@swiftui-microinteractions` | Micro-interactions + haptics | 288 installs, 141 stars | L | Small; overlaps. |
| swiftui-gestures | `npx skills add dpearson2699/swift-ios-skills@swiftui-gestures` | Drag/gesture composition | dpearson2699, 4.4K | M | Useful for the finger-as-milk-stream drag input if gesture handling gets tricky. |

### Core Haptics

| Skill | Install | Covers | Source / trust | Rel. | Notes |
|---|---|---|---|---|---|
| axiom-media (contains `haptics.md`, 822 lines) | `npx skills add charleswiltgen/axiom@axiom-media` | Haptics + AVFoundation, camera, CarPlay, MusicKit, Now Playing | Axiom, 1.5K | **M** | Best haptics content found, but bundled with a lot of unrelated media material. |
| corehaptics | `npx skills add prisma-labs-dev/apple-skills@corehaptics` | API doc index (CHHapticEngine) | Prisma Labs, 631 installs, 360 stars | L | Thin: a 22-line router over two doc files, run as an Explore fork. |
| haptics | `npx skills add johnrogers/claude-swift-engineering@haptics` | Haptics patterns | John Rogers, 189, 235 stars, last push 2026-01 | L | Small and less active. |
| axiom-haptics | `npx skills add charleswiltgen/axiom@axiom-haptics` | Haptics | Axiom, 188 | L | Appears superseded by `axiom-media/haptics.md` in the current repo layout; may install a stale copy. |
| core-haptics (thienqo), haptics-design (mwd1234), ios-gestures-and-haptics (jpoindexter) | various | Haptics | 4–9 installs | L | Too few installs to trust. |

### CoreMotion

| Skill | Install | Covers | Source / trust | Rel. | Notes |
|---|---|---|---|---|---|
| core-motion | `npx skills add dpearson2699/swift-ios-skills@core-motion` | Device motion, attitude, intervals, battery, pitfalls | dpearson2699, 4K, 1.3K stars | **H** | Shortlisted. |
| core-motion (opanasiuk00 / thienqo / jordancoin / tucarmd) | various | Same | 3–9 installs | L | Look like mirrors of dpearson2699. Avoid. |

### iOS / SwiftUI best practices and Apple HIG

| Skill | Install | Covers | Source / trust | Rel. | Notes |
|---|---|---|---|---|---|
| swiftui-pro | `npx skills add twostraws/swiftui-agent-skill@swiftui-pro` | SwiftUI best practices, accessibility, data flow, API currency | Paul Hudson, 39.9K, 6.6K stars | **H** | Shortlisted. |
| swiftui-expert-skill | `npx skills add avdlee/swiftui-agent-skill@swiftui-expert-skill` | SwiftUI best practices, performance | Antoine van der Lee, 37.5K, 3.9K stars, updated 2026-11 | **H** | Strong alternative to swiftui-pro. Install one, not both, since they overlap heavily. |
| swiftui-performance-audit | `npx skills add dimillian/skills@swiftui-performance-audit` | SwiftUI view-update and perf audits | Dimillian, 10.9K | M | Useful once the sim view is hosted inside SwiftUI. |
| swiftui-performance / debugging-instruments | `npx skills add dpearson2699/swift-ios-skills@debugging-instruments` | Instruments, profiling | dpearson2699, 4.5–5K | M | Useful for frame-time and thermal work on the sim. |
| write-swift | `npx skills add emilkowalski/skills@write-swift` | Modern Swift 6.x language guidance | Emil Kowalski, 192.6K installs, 61K stars | M | Reputable author. General Swift, not iOS-specific. |
| swift-concurrency-pro / swift-concurrency | `npx skills add twostraws/swift-concurrency-agent-skill@swift-concurrency-pro` | Swift 6 concurrency | twostraws 13.6K / avdlee 18.1K (1.7K stars) | M | Relevant: sim loop, motion callbacks and the MainActor need careful isolation. |
| ios-accessibility | `npx skills add dpearson2699/swift-ios-skills@ios-accessibility` | VoiceOver, Dynamic Type, Reduce Motion | dpearson2699, 5.5K | M | CLAUDE.md requires accessibility and Reduce Motion fallbacks. |
| ios-hig-design | `npx skills add wondelai/skills@ios-hig-design` | HIG rules | Wondel.ai, 9.7K, 2.8K stars | M | Org mostly does business/marketing frameworks "from bestselling books"; check the content before relying on it. |
| ios-design-guidelines | `npx skills add ehmo/platform-design-skills@ios-design-guidelines` | 300+ HIG/WCAG rules | ehmo, 2.3K, 658 stars, last push 2026-03 | M | Rule list; may predate iOS 26. |
| apple-hig | `npx skills add nexu-io/open-design@apple-hig` | HIG design | nexu-io (110K stars, design-agent product), 3.6K | M | Part of a large product repo; general. |
| apple-design | `npx skills add dickwu/apple-design-skill@apple-design` | HIG-based UI reviewer (cross-platform) | dickwu, 17.8K, 4K stars | M | Aimed at Flutter/Tauri/Electron "look Apple-like"; less useful for native SwiftUI. |
| sosumi | `npx skills add nshipster/sosumi.ai@sosumi` | AI-readable Apple docs, including HIG | NSHipster, 2.5K, 498 stars | M | Good for checking current API and HIG text, which matters for Metal/haptics gaps. |
| ios-design | `npx skills add uizze.sh@ios-design` | iOS design | uizze.sh, 421K installs | L | **Suspicious:** source is not a GitHub repo, so it can't be verified. The install count is out of line with everything else (`uizze.sh@ui-taste` shows 1.2M). Avoid until inspected. |
| mobile-ios-design | `npx skills add wshobson/agents@mobile-ios-design` | iOS design | wshobson, 25.5K, 43K stars | L | Part of a big general agent pack; generic. |

### Liquid Glass / iOS 26

| Skill | Install | Covers | Source / trust | Rel. | Notes |
|---|---|---|---|---|---|
| swiftui-liquid-glass | `npx skills add dimillian/skills@swiftui-liquid-glass` | glassEffect, GlassEffectContainer, button styles, review | Dimillian, 6.5K, 4K stars | **H** | Shortlisted. Concise (90 lines). Repo last pushed 2026-03. |
| swiftui-liquid-glass (dpearson2699) | `npx skills add dpearson2699/swift-ios-skills@swiftui-liquid-glass` | Same, longer (298 lines) | dpearson2699 | M | Equivalent alternative. |
| liquid-glass-design | `npx skills add affaan-m/ecc@liquid-glass-design` | Liquid Glass design | affaan-m/ECC, 14.5K, 313K stars | M | Huge general "harness" repo; the stars reflect the whole pack, not this skill. |
| ios-liquid-glass | `npx skills add prisma-labs-dev/apple-skills@ios-liquid-glass` | Liquid Glass docs | Prisma Labs, 945 | L | Same doc-index style as their thin haptics skill. |
| axiom-liquid-glass(-ref) | `npx skills add charleswiltgen/axiom@axiom-liquid-glass` | Liquid Glass | Axiom, 193–232 | L | Fine, but redundant. |
| ios-26-platform | `npx skills add johnrogers/claude-swift-engineering@ios-26-platform` | iOS 26 APIs | 247 | L | Small. |

### SwiftData

| Skill | Install | Covers | Source / trust | Rel. | Notes |
|---|---|---|---|---|---|
| swiftdata-pro | `npx skills add twostraws/swiftdata-agent-skill@swiftdata-pro` | SwiftData models, queries, pitfalls | Paul Hudson, 10.2K, 475 stars | **M** | Next in line. Persistence here is small (mastery counts, unlocks, settings). |
| swiftdata | `npx skills add dpearson2699/swift-ios-skills@swiftdata` | Same | dpearson2699, 4.5K | M | Alternative. |
| axiom-swiftdata / -migration | `npx skills add charleswiltgen/axiom@axiom-swiftdata` | SwiftData + migrations | Axiom, 187–294 | L | Migration help matters later, not now. |

### Xcode build / MCP workflows

| Skill | Install | Covers | Source / trust | Rel. | Notes |
|---|---|---|---|---|---|
| axiom-xcode-mcp | `npx skills add charleswiltgen/axiom@axiom-xcode-mcp` | Apple's Xcode MCP (`xcrun mcpbridge`), BuildProject, RunSomeTests, RenderPreview | Axiom, 1.6K | **H** | Shortlisted (if you use Apple's Xcode MCP). |
| mobilebuildmcp (formerly xcodebuildmcp) | `npx skills add getsentry/mobilebuildmcp@mobilebuildmcp` | Official skill for XcodeBuildMCP: build, test, run, logs, UI automation | Sentry org, 1.3K installs, 6.6K stars, pushed today | **H** | Use instead of axiom-xcode-mcp if you use XcodeBuildMCP. The `xcodebuildmcp-*-review` skills (about 48 installs each) are for contributing to the MCP itself. Skip them. |
| xcode-build-orchestrator / -fixer / -benchmark | `npx skills add avdlee/xcode-build-optimization-agent-skill@xcode-build-orchestrator` | Build-time benchmarking and optimization | avdlee, 3.5–3.8K, 1.3K stars | L | Not needed for a small app. |
| xcode-project-setup | `npx skills add firebase/agent-skills@xcode-project-setup` | Xcode setup for Firebase | Firebase, 146.8K | L | Firebase-specific; Pourfect has no backend. |
| limrun-xcode / argent-* | various | Remote/cloud simulators, device automation | 18–46K | L | Vendor products, not needed. |

### App icon / brand design

| Skill | Install | Covers | Source / trust | Rel. | Notes |
|---|---|---|---|---|---|
| compose-app-icon | `npx skills add giginet/apple-icon-composer-skill@compose-app-icon` | Create, validate and render Apple Icon Composer `.icon` packages (the iOS 26 layered/glass icons) | giginet (known iOS OSS dev), 38 installs, 58 stars, CI | **M** | Low numbers, but specific and tool-backed (needs `uv`). Most relevant icon skill for iOS 26. |
| app-icon | `npx skills add code-with-beto/skills@app-icon` | App icon generation | Code with Beto, 2.4K, 160 stars | M | Leans toward Expo/React Native. Check before use. |
| ios-icon-gen | `npx skills add affaan-m/ecc@ios-icon-gen` | iOS icon generation | ECC, 9.1K | L | From the big general pack. |
| logo-design | `npx skills add kaankiziltug/logo-design-skill@logo-design` | Logo design | 4.1K | L | Generic; unverified. |
| paint | `npx skills add athevon/genjutsu@paint` | Art-direction → design-system pipeline (web/Compose/SwiftUI) | genjutsu, 906 stars | M | Possible tool for the brand palette and type exploration. Overlaps with the already-installed `frontend-design`. |
| app-store-screenshots (`101-skills/superpowers`, `magentosh/superpowers`, `skills-shell/superpowers`, ...) | various | Store screenshots | 20K–70K installs on each of about 8 near-identical owners | L | **Red flag:** the same skill under many owners with huge counts looks like clone spam or count inflation. If you need this later, use the original `parthjadhav/app-store-screenshots@app-store-screenshots` (16.7K) after checking it. |

### Swift Testing

| Skill | Install | Covers | Source / trust | Rel. | Notes |
|---|---|---|---|---|---|
| swift-testing-pro | `npx skills add twostraws/swift-testing-agent-skill@swift-testing-pro` | Swift Testing | Paul Hudson, 11.2K, 484 stars | **H** | Shortlisted. |
| swift-testing-expert | `npx skills add avdlee/swift-testing-agent-skill@swift-testing-expert` | Swift Testing, XCTest migration | avdlee, 5.8K, 483 stars | H | Equivalent alternative. Install one. |
| swift-testing (dpearson2699) | `npx skills add dpearson2699/swift-ios-skills@swift-testing` | Same | 4.7K | M | Alternative. |
| swift-protocol-di-testing | `npx skills add affaan-m/ecc@swift-protocol-di-testing` | Protocol-based DI for tests | ECC, 12.2K | L | Narrow. |

### Audio (AVAudioEngine)

| Skill | Install | Covers | Source / trust | Rel. | Notes |
|---|---|---|---|---|---|
| axiom-avfoundation-ref | `npx skills add charleswiltgen/axiom@axiom-avfoundation-ref` | AVFoundation reference | Axiom, 221 | M | Closest match; also included in `axiom-media`. |
| apple-audio | `npx skills add yar177/applenativeskills@apple-audio` | Apple audio | 4 installs | L | Too few installs to trust. |

## Trust notes

- **Reputable iOS authors:** Paul Hudson (twostraws), Antoine van der Lee (avdlee), Thomas Ricouard (Dimillian), Charles Wiltgen (Axiom), and dpearson2699 (one large, consistent pack targeting iOS 26 / Swift 6.3). The **apple** org skills are official but scoped to game porting on Metal 4.
- **Mirror and copy accounts to avoid:** `megastep/codex-skills`, `fotescodev/ios-agent-skills`, `opanasiuk00/swift-ios-skills`, `thienqo/ios-skills`, `jordancoin/ios-skills-collection`, `tucarmd/claude-code-skills`, and `smithery.ai@*` entries re-host Axiom or dpearson2699 skills with single-digit installs. Install from the original repo.
- **Inflated or unverifiable counts:** `uizze.sh@*` (not on GitHub, 400K–1.2M installs) and the `*/superpowers@app-store-screenshots` clones.
- Axiom and dpearson2699 are large packs. `npx skills add owner/repo@skill` installs a single skill. Axiom's router skills (`axiom-graphics`, `axiom-media`) pull in sub-skill files under them.
