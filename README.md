# Pourfect

A personal iOS app for practicing latte art every day. You hold the phone like a cup of espresso and pour with your finger: **tilt**, **pour height**, **flow** and **wiggle** shape the milk. Pour a pattern well enough times and it is **mastered** and unlocks in the Gallery.

iPhone · iOS 18.0+ · in development

<table>
  <tr>
    <td align="center"><img src="docs/screenshots/home.png" width="200" alt="Home: the picked pattern, Rosetta, with 2 of 5 good pours, above an empty espresso cup, the Pour button and an 11-day streak"></td>
    <td align="center"><img src="docs/screenshots/pour.png" width="200" alt="Rosetta tutorial: the bloom poured, the guide zigzag for the next move and its instruction card"></td>
    <td align="center"><img src="docs/screenshots/result.png" width="200" alt="Finished rosetta with the result card: 83 Good and one tip"></td>
    <td align="center"><img src="docs/screenshots/gallery.png" width="200" alt="Gallery: mastered Monk's head, Heart and Ripple heart with the dates they were mastered"></td>
  </tr>
  <tr>
    <td align="center">Home</td>
    <td align="center">Tutorial pour</td>
    <td align="center">Result</td>
    <td align="center">Gallery</td>
  </tr>
</table>

<sub>Screenshots are from the Simulator with built-in sample data.</sub>

## Project

- **Guided pour:** pick a pattern on Home and pour it. Fill the cup to the band, level it, then follow the guide lines move by move. Following them draws the pattern, and good pours count toward mastering it.
- **Tutorials:** every Gallery tile opens a guided pour. Guide lines on the coffee show each move (push, wiggle, cut through), and a card names it and says how to do it.
- **Honest scores:** a score out of 100 with one tip, such as "Cut faster and thinner". Scores are never nudged.
- **Mastery and Gallery:** 9 patterns in three tiers, from monk's head to 5-layer tulip. A tier sets how many good pours master a pattern (3, 5 or 7). Mastered tiles show your own best pour, which you can save to Photos or share.
- **Daily practice:** a streak with earned rest days and an optional reminder. No loot boxes, energy limits, leaderboards or guilt wording.

## My role and contributions

Sole developer, product owner and designer. I built Pourfect with **Claude Code** as an AI coding agent: I made the product and design decisions and reviewed the work, and the agent wrote much of the code.

- Defined the product in [`docs/DECISIONS.md`](docs/DECISIONS.md): 45 dated decisions, each with its reason, and tracked the work in [`docs/PROGRESS.md`](docs/PROGRESS.md).
- Designed the brand (espresso brown, crema gold and milk white, a serif for the app name and pattern titles, the app icon in light, dark and tinted) and kept every screen to Apple's Human Interface Guidelines: Dynamic Type, Dark Mode, VoiceOver labels and Reduce Motion.
- Built the pour input: tilt from Core Motion with a level calibration, the finger as the milk stream, an automatic pitcher height, and haptics that follow the flow.
- Built the coffee surface in Metal: a 2.5D fluid solver for crema and foam, with the pattern art revealed move by move as you draw.
- Drew the 9 patterns as code (`PatternArt`), traced from real pours, and wrote a choreography for each that the Home pour and the tutorials follow.
- Covered the logic with 554 unit tests: recognition, scoring, mastery, streaks, reminders and storage.

## Technologies and tools

| Area | Used |
|---|---|
| Language and UI | Swift, SwiftUI |
| Apple frameworks | Metal, MetalKit, Core Motion, Core Haptics, SwiftData, UserNotifications, Photos |
| Data | SwiftData (local only), UserDefaults for settings |
| Testing | Swift Testing (554 tests) |
| Tools | Xcode, Xcode MCP, Git, GitHub, Claude Code |

## Run it

1. Open `Pourfect.xcodeproj` in Xcode 27.1+.
2. In Signing & Capabilities, pick your own team and change the bundle ID.
3. Build to an iPhone running iOS 18+ and hold it like a cup. In the Simulator, a debug tilt pad stands in for the phone's tilt. Run the tests on an iOS simulator with ⌘U.
