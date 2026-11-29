# Pourfect

An iOS app for practicing latte art every day. The user simulates pouring milk into espresso on screen. Repeating a pattern enough times "masters" it and unlocks it in a gallery.

- Product decisions: `docs/DECISIONS.md`. Read it before you change scope or behavior. Add a new entry whenever a decision is made.
- Current state and next steps: `docs/PROGRESS.md`. Update it at the end of every work session.

## How to work

- **Orchestrate, don't do everything inline.** Act as the orchestrator: hand self-contained work (research, implementation of an isolated feature, asset/brand exploration, review) to subagents, then integrate and verify their output yourself.
- **Build and verify with the Xcode MCP.** Build through the Xcode MCP and check the result after each meaningful change (build succeeds, previews/screenshots look right). Don't report something as done until you've seen it working.
- **Design follows the Apple Human Interface Guidelines.** Use native SwiftUI components, system typography, Dynamic Type, Dark Mode, and accessibility (VoiceOver labels, Reduce Motion fallbacks).
- **Motion and animation:** before building pouring, liquid, or other motion work, run `/find-skills` to find a skill that covers it, and use it.
- **Pouring must feel physical.** The user should be able to treat the phone like a cup of espresso they're holding while pouring real milk. Tilt, pour height, flow rate, and wiggle should drive the result.
- **Brand:** the app has its own brand identity (name, palette, icon, type). Keep every screen consistent with it.

- **Design for the author.** The only real user is the author: a coffee lover who has never poured latte art. Keep the app intuitive and simple. Practicing the pour is the point, so don't add layers around it.
- **Never add:** loot boxes or random rewards, energy limits or cooldowns, paid streak saves, limited-time events, leaderboards, fake near-misses or nudged scores, rating prompts during onboarding, guilt or shame wording.
- **Devices:** iPhone 15 must be smooth first. iPhone XR (the iOS 18 floor) is checked after.

## Git workflow

- Never commit to `main` directly. Work on a feature branch, push it, and open a PR with `gh`.
- The author always **squash-merges** PRs. Don't merge them yourself.

## Testing

- During development, write and run **fast tests only** (unit tests for pure logic: pattern recognition, mastery counting, unlock rules, persistence).
- **UI tests are written at the end**, once the app is feature-complete. Don't add UI tests before then. This holds even if a skill (for example axiom-xcode-mcp or swift-testing-pro) suggests UI or simulator-driven tests.
- **Verification split:** Claude builds through the Xcode MCP and checks visuals in the Simulator (a debug-only drag control stands in for tilt). The author judges the feel on a real iPhone.
