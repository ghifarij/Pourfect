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

## Testing

- During development, write and run **fast tests only** (unit tests for pure logic: pattern recognition, mastery counting, unlock rules, persistence).
- **UI tests are written at the end**, once the app is feature-complete. Don't add UI tests before then.
