# Progress

## Current state (2026-11-30)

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
