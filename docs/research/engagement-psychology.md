# Engagement psychology for Pourfect

Research date: 2026-11-29. Question: what makes apps and games habit-forming in a good way, and how does that turn into concrete mechanics for Pourfect's two-screen design (Home free pour, Gallery of 12 patterns), the daily streak, and the one-a-day reminder, for both the beginner and the professional barista?

The short answer: Pourfect already has the strongest hook a practice app can have. It rewards real skill, and what it shows you is your own pour. Most of the work is to (a) make progress toward the next mastery visible on every result, (b) make each pour feel physically satisfying, (c) make the streak forgiving instead of frightening, and (d) refuse the techniques that borrow from gambling. Every mechanic below fits the existing Home and Gallery screens and the result screen that follows a pour. None adds a new screen or a new task for the user.

Labels: **Must** = in v1. **Should** = in v1 if time allows, cheap and high value. **Could** = later or experimental.

---

## Recommended mechanics for v1 (prioritized)

| # | Mechanic | Principle | Where | Persona | Priority |
|---|----------|-----------|-------|---------|----------|
| 1 | **Honest score plus one specific fix.** Show the 0–100 score with a single actionable cue taken from the pour data (for example "Poured from too high when leveling, so the heart sank"). Scores are deterministic and never adjusted. | SDT competence; knowledge of results | Result | Both | **Must** |
| 2 | **"Pour again" is the primary action.** One tap or swipe back to a fresh cup, aiming for under 2 s from result to pour. | Fogg (ability), Ovsiankina resumption | Result | Both | **Must** |
| 3 | **Goal-gradient progress line on every result.** "Heart 2/3. One more pour at 70+ masters it." After a mastery, point straight at the next-closest pattern so momentum isn't lost after the reward. | Goal gradient; post-reward reset | Result, Home | Both | **Must** |
| 4 | **Mastery reveal with game feel.** Ring fills, success haptic, the silhouette turns into *your* pour with the date. Short, synced with sound and haptics, with a Reduce Motion version. | Juice / game feel; IKEA effect | Result → Gallery | Both | **Must** |
| 5 | **Forgiving streak.** Earn 1 rest day per 7 days poured, hold at most 2, applied automatically. Always show "longest streak" and "days practiced" so a break never erases your record. When a streak breaks, start the next one without blame ("Day 1. Fresh cup."). | Loss aversion with slack (emergency reserves); broken-streak research; fresh start effect | Home | Both | **Must** |
| 6 | **Humane reminder.** Keep the existing rule (at most one a day, only if not yet poured). Use neutral, rotating, inviting copy. Use the `active` or `passive` interruption level, never Time Sensitive. Ask for permission after the first pour, not at launch. Pause on its own after 7 ignored days and say so in the app. | HIG notifications; App Store 4.5.4; notification novelty decay | System, Settings | Both | **Must** |
| 7 | **Honest near-miss.** When a pour scores 60–69 on a pattern, show the true distance ("68. Two points short. Symmetry was the gap."). Never fake or engineer near-misses. | Near-miss effect, used as information rather than gambling | Result | Both | **Must** |
| 8 | **Local event log and derived metrics.** One SwiftData record per pour and per app-open, reminder, and rest-day event. Everything else (retention, mastery pace, success rate per pattern) is computed on the device. | Measurement without a backend | Data layer | — | **Must** |
| 9 | **Layered feedback set by one onboarding question.** "Have you poured latte art before?" sets the default to *Coach* (hints, guide outline, celebratory copy) or *Barista* (detailed breakdown, no guide, quiet celebrations, faster restart). Either can be switched in Settings. Same score and same mastery rules for both. | SDT autonomy; expertise reversal | Onboarding, Result | Both | **Should** |
| 10 | **Personal bests and surprise recognitions.** A distinct beat when you beat your best on a pattern, or when the recognizer finds a pattern you've never poured ("That's a Rosetta. First one."). | Variable reward from skill ("rewards of the self / hunt") | Result | Both (beginner especially) | **Should** |
| 11 | **Endowed progress that's real.** The guided onboarding pour is a real pour and counts. A ring appears on any pattern the moment it's first recognized, so the Gallery never looks empty after day one. | Endowed progress effect | Onboarding, Gallery | Beginner | **Should** |
| 12 | **Fading guide in drills.** The faint guide outline fades as your recent average on that pattern rises, and is off by default in Barista mode. | Guidance hypothesis (motor learning) | Drill | Both | **Should** |
| 13 | **Consistency stats for drills.** On a mastered tile's drill result, show the average and spread of the last 10 scores, plus best. "Consistency" is what pros practice for. | SDT competence; deliberate practice | Drill result | Pro | **Should** |
| 14 | **Streak milestones** at 3, 7, 30, and 100 days: a brief celebration once, no rewards attached. | Duolingo milestone animation result | Home | Both | **Should** |
| 15 | **Natural stopping point.** After about 10 pours or 15 minutes in a session, a short session summary ("3 hearts at 70+, best 84. Good place to stop.") with "Keep pouring" still one tap away. | Humane design; massed practice depresses performance | Result | Both | **Should** |
| 16 | **Watch and share your best pour.** Long-press a mastered tile for a replay of your own pour and a system share sheet (image or short clip). The tap still starts the drill. | IKEA effect; SDT relatedness without a backend | Gallery | Both | **Should** |
| 17 | **System rating prompt after a mastery reveal**, never during a pour or in onboarding, using `requestReview`. | HIG ratings; App Store 3.2.2(x) | Result | Both | **Could** |
| 18 | **Suggested focus chip on Home.** "Closest: Heart 2/3", or for pros the pattern whose recent success rate is lowest but not hopeless. It's a hint and never a gate. | Goal gradient; ~85% success band | Home | Both | **Could** |
| 19 | **Streak repair.** If a streak broke yesterday with no rest day available, pouring on 2 separate occasions today restores it. | Repairable streaks soften the broken-streak effect | Home | Both | **Could** |
| 20 | **Home Screen widget** showing today's status, the streak, and the closest mastery. | Fogg prompt (passive, not interruptive) | Widget | Both | **Could** |
| 21 | **Game Center achievements** that mirror the 12 masteries, opt-in, no own server. Leaderboards deferred. | SDT relatedness | System | Both | **Could** |

**Do not build** (detail in section 3): guilt or shame copy, sad-mascot notifications, confirmshaming on the reminder toggle, paid or purchasable streak freezes, loot boxes or randomized rewards, faked near-misses or score nudging, energy or wait timers, "playing by appointment" events, more than one notification a day, Time Sensitive reminders, incentivized ratings, and leaderboards that rank strangers in v1.

---

## 1. Core principles and how each maps to Pourfect

### 1.1 The overall loop: Fogg Behavior Model and the Hook Model

- **Fogg Behavior Model (B = MAP):** a behavior happens when Motivation, Ability, and a Prompt come together at the same moment. When ability is high (the task is easy), it takes less motivation to act. ([behaviormodel.org](https://behaviormodel.org/); Fogg 2009, *A behavior model for persuasive design*, [doi:10.1145/1541948.1541999](https://doi.org/10.1145/1541948.1541999); Stanford Behavior Design Lab [summary](https://behaviordesign.stanford.edu/resources/fogg-behavior-model))
- **Hook Model** (Nir Eyal, *Hooked*, 2014): Trigger → Action → Variable Reward → Investment. Eyal names three kinds of variable reward: rewards of the *tribe* (social), of the *hunt* (resources or information), and of the *self* (mastery, competence, completion). ([nirandfar.com/hooked](https://www.nirandfar.com/hooked/))

**For Pourfect:** the *Action* is already as cheap as it can be: one tap, straight to the pour, with espresso and steaming deferred (DECISIONS, "Straight to the pour"). The lever that's left is *ability between pours*: how fast "Pour again" gets you back to a fresh cup (mechanic 2). The *Reward* is the score and the recognition, which is a reward of the self. The *Investment* is the Gallery filling with your own pours (1.10). The *Trigger* is the single reminder and, later, a widget (mechanics 6 and 20). Eyal's ethics test (section 3) is a good check: the maker would use the product, and it materially improves the user's life by building a real skill. That puts Pourfect in his "Facilitator" quadrant ([Eyal, "The Morality of Manipulation"](https://www.nirandfar.com/morality-of-manipulation/)).

### 1.2 Variable rewards

- **Evidence:** dopamine neurons signal *reward prediction error*. They respond most to outcomes that are better than expected, not to rewards that are fully predictable (Schultz, Dayan & Montague 1997, *Science*, [doi:10.1126/science.275.5306.1593](https://doi.org/10.1126/science.275.5306.1593)). That's the mechanism behind Eyal's "variable reward".
- **The caution:** the same mechanism drives slot machines. Variability that isn't tied to skill (random drops, loot) is the gambling version (section 3).

**For Pourfect: variability that comes from skill.** A pour simulation is variable by nature. You never know exactly what score you'll get, and that's honest. Amplify it with:
- **Personal-best beat** (mechanic 10, Should): a different, stronger feedback when a score beats your best on that pattern.
- **Surprise recognition** (mechanic 10, Should): free pours are recognized against all 12 patterns (open ladder, DECISIONS "Open ladder, no gating"), so a beginner aiming for a heart who pours a rosetta-like shape gets a "first one" moment. That's a reward of the hunt that the user earned.
- **No random cosmetic drops, no mystery boxes.** Every reward is something the user's hand caused.

### 1.3 Goal-gradient effect

- **Evidence:** in a real café reward program, customers bought coffee faster as they got closer to the free coffee. The time between purchases shrank about 20% from the first stamp to the last. After the reward, they slowed down again and then sped up toward the next one. The authors model effort as a function of the *proportion of distance remaining* (Kivetz, Urminsky & Zheng 2006, *Journal of Marketing Research* 43(1):39–58, [PDF](https://business.columbia.edu/sites/default/files-efs/pubfiles/1200/goalgradient.pdf); [Chicago Booth Review summary](https://www.chicagobooth.edu/review/going-goal)).

**For Pourfect:**
- **Mechanic 3 (Must):** every result shows the progress that pour made: "Heart 2/3". The pattern ladders are short (3/5/7/10), so the proportion remaining shrinks quickly. That's the steep part of the gradient.
- **Post-reward reset (Must, part of 3):** right after a mastery reveal, name the next-closest pattern ("Next closest: Winged heart 3/5"). This targets the slowdown after the reward that Kivetz et al. observed.
- **Suggested focus chip on Home (mechanic 18, Could):** the same information, one line under the start button.

### 1.4 Endowed progress effect

- **Evidence:** car-wash loyalty cards that needed 8 washes were finished more often, and sooner, when they were presented as 10-stamp cards with 2 stamps already filled. The effect comes from seeing the task as already *started*, not from avoiding waste. It depends on the *reason* given for the head start (Nunes & Drèze 2006, *Journal of Consumer Research* 32(4):504–512, [IDEAS/RePEc](https://ideas.repec.org/a/oup/jconrs/v32y2006i4p504-512.html)). Kivetz et al. (above) found the same thing with a 12-stamp card that had 2 bonus stamps: 12.7 days to finish versus 15.6 days.

**For Pourfect: real endowed progress only.** Mastery counts must stay true. The mastery rules are a product decision, and inflating them would undermine the Gallery's meaning.
- **Mechanic 11 (Should):** the onboarding pour is a real pour. If it's recognized and scores 70+, it counts ("Monk's head 1/3, and you've already started"). The head start has an honest reason: *you actually poured it*.
- Show a ring on a silhouette as soon as a pattern has been recognized once, even below 70, as a "started" state. The 0/3 → 1/3 transition happens on day one.

### 1.5 Zeigarnik effect and collection completion

- **Evidence, with a caveat:** the popular claim that unfinished tasks are *remembered* better (Zeigarnik 1927) didn't hold up in a 2025 meta-analysis. The authors conclude it "lacks universal validity". What *did* hold up is the **Ovsiankina effect**: a general tendency to *resume* interrupted tasks (Ghibellini & Meier 2025, *Humanities and Social Sciences Communications*, [doi:10.1057/s41599-025-05000-w](https://doi.org/10.1057/s41599-025-05000-w); [IDEAS](https://ideas.repec.org/a/pal/palcom/v12y2025i1d10.1057_s41599-025-05000-w.html)).

**For Pourfect:** don't rely on "open loops" nagging at people. Rely on *resumption* and on the visible collection.
- The Gallery's 12 silhouettes in 4 tiers, with progress rings, are already the collection (DECISIONS, "Gallery = locked silhouettes"). Keep the count visible ("5 of 12 mastered").
- **Mechanic 2 (Must):** resumption needs to be effortless. "Pour again" is the dominant action on the result screen.
- Don't add "incomplete!" badges, red dots, or notifications about unfinished patterns. That's nagging (section 3).

### 1.6 Loss aversion, streaks, and streak freezes

- **Loss aversion:** losses loom larger than equivalent gains (Kahneman & Tversky 1979, *Econometrica* 47(2), [doi:10.2307/1914185](https://doi.org/10.2307/1914185)). Their later work estimates the ratio at roughly 2:1. A streak turns "skip a day" into "lose something".
- **Duolingo's published results:**
  - Learners who reach a 7-day streak are 3.6× more likely to complete their course. A new milestone animation raised the chance a new learner was still active 7 days later by **+1.7%**. Letting learners hold **up to two** Streak Freezes raised daily active learners by **+0.38%**, and Duolingo says it "did not" make people take more days off. Duolingo also acknowledges that a broken streak can demotivate and that fear of losing one can stop some people from starting ([Duolingo blog, "How the streak builds habit"](https://blog.duolingo.com/how-duolingo-streak-builds-habit)).
  - Separating the streak from the daily XP goal (so any lesson keeps the streak) gave **+3.3% Day-14 retention** and +1% DAU ([Duolingo blog, "Improving the streak"](https://blog.duolingo.com/improving-the-streak)).
  - Former Duolingo CPO Jorge Mazal: the "streak saver" notification was the first big streak win, and the share of DAU on a 7+ day streak grew almost 3×. He also flags that the correlation between streak length and retention is partly selection bias ([Lenny's Newsletter](https://www.lennysnewsletter.com/p/how-duolingo-reignited-user-growth)). These are company-reported A/B results, not peer-reviewed, but they come from the source that ran them.
- **Peer-reviewed broken-streak research:** across seven studies, people shown a log with an *intact* streak engaged more afterward than people shown a *broken* one, even when their actual activity was identical. The effect was weaker when the break could be *repaired*, and stronger when people blamed themselves (Silverman & Barasch 2023, *Journal of Consumer Research* 49(6):1095–1117, [doi:10.1093/jcr/ucac029](https://doi.org/10.1093/jcr/ucac029); [CU Boulder summary](https://www.colorado.edu/business/faculty-research/2023/04/19/or-track-how-broken-streaks-affect-consumer-decisions)).
- **Slack helps:** goals with an *emergency reserve* (pre-set slack that costs a little to use) led to better performance and better persistence after a failure than rigid hard goals (Sharif & Shu 2017, *Journal of Marketing Research* 54(3), [doi:10.1509/jmr.15.0231](https://doi.org/10.1509/jmr.15.0231); [UCLA Anderson Review](https://anderson-review.ucla.edu/emergency-reserves/)). This is the Penn/UCLA study Duolingo cites.
- **Fresh starts:** temporal landmarks (a new week, month, or birthday) increase people's aspirational behavior because they separate the person from past failures (Dai, Milkman & Riis 2014, *Management Science* 60(10), [doi:10.1287/mnsc.2014.1901](https://doi.org/10.1287/mnsc.2014.1901)).

**For Pourfect (mechanic 5, Must):**
- **Earned rest days:** 1 per 7 days poured, holding at most 2 (Duolingo's cap), applied automatically on a missed day. Using one has a small cost (you spend it), which matches Sharif & Shu's "slack with a cost". They're never sold, since selling them would monetize loss aversion.
- **Show the record that can't be lost:** "Longest streak 23 · 41 days practiced" next to the current streak. A break then changes one number, not the whole history. This is the "repairable or reframed log" lever from Silverman & Barasch.
- **Blameless restart copy:** "Day 1. Fresh cup." Never "You lost your 23-day streak." Using fresh-start framing on Mondays and the 1st of the month is a Could.
- **Streak milestones** (mechanic 14, Should): one brief celebration at 3, 7, 30, and 100 days, which mirrors the Duolingo milestone result.
- **Streak repair** (mechanic 19, Could): an extra effort today (pouring on 2 separate occasions) restores yesterday. This tests the "repairable" moderator.
- **One pour keeps the streak.** Never tie the streak to a score or a quota. Duolingo's +3.3% came from removing exactly that kind of coupling.

### 1.7 Flow channel and difficulty balancing

- **Flow** happens when challenge matches skill. Too hard produces anxiety and too easy produces boredom (Csikszentmihalyi, *Flow*, 1990). Jenova Chen argues that games should keep each player inside their own flow zone, preferably through *player choice* rather than hidden automatic tuning (Chen 2007, "Flow in Games (and Everything Else)", *Communications of the ACM* 50(4), [PDF](https://khoury.northeastern.edu/~lieber/courses/csu670/f08/materials/p31-chen-flow-in-games.pdf)).
- **The "85% rule":** for simple binary learning tasks, the error rate that maximizes learning is about 15.87%, so roughly 85% correct. The authors caution that it's derived for simple two-choice tasks (Wilson et al. 2019, *Nature Communications* 10:4646, [PMC6831579](https://pmc.ncbi.nlm.nih.gov/articles/PMC6831579)). Use it as a heuristic: practice is best when you succeed *most* of the time but not always.

**For Pourfect:** the free pour has no difficulty setting, and it shouldn't, because the realism bar is non-negotiable (DECISIONS). Balance difficulty through *what is suggested* and *how much help is shown*, never by bending the physics or the score.
- **The open ladder is the flow mechanism.** Beginners naturally live in Tier 1 and pros drill Tier 3–4. Thresholds of 3/5/7/10 mean early wins come fast.
- **Fading guide** (mechanic 12, Should), see 1.8.
- **Suggested focus** (mechanic 18, Could): choose the pattern whose recent 70+ rate is in a productive band (roughly 30–85%). Avoid suggesting patterns the user is at 0% on (anxiety) or at 100% on (boredom). It's always a suggestion and never a gate.

### 1.8 Self-Determination Theory: competence, autonomy, relatedness

- **SDT:** intrinsic motivation depends on three needs: competence, autonomy, and relatedness (Ryan & Deci 2000, *American Psychologist* 55(1), [doi:10.1037/0003-066X.55.1.68](https://doi.org/10.1037/0003-066X.55.1.68)). Across four studies, games that satisfied these needs predicted enjoyment and future play (Ryan, Rigby & Przybylski 2006, *Motivation and Emotion* 30:344–360, [doi:10.1007/s11031-006-9051-8](https://doi.org/10.1007/s11031-006-9051-8)).
- **Rewards can backfire:** tangible, expected rewards tied to doing, completing, or performing a task undermined intrinsic motivation across 128 experiments (d = −0.40, −0.36, and −0.28). Positive *informational* feedback did not (Deci, Koestner & Ryan 1999, *Psychological Bulletin* 125(6), [PubMed](https://pubmed.ncbi.nlm.nih.gov/10589297/)). So scores and mastery should read as *information about skill*, not as payment.
- **Motor-learning specifics:**
  - *Guidance hypothesis:* feedback that is too frequent or too easy to use helps performance during practice but hurts retention, because learners lean on it instead of their own sensory feedback (Salmoni, Schmidt & Walter 1984, *Psychological Bulletin* 95(3), [doi:10.1037/0033-2909.95.3.355](https://doi.org/10.1037/0033-2909.95.3.355)).
  - *OPTIMAL theory:* enhanced expectancies, autonomy, and an external focus support motor learning (Wulf & Lewthwaite 2016, *Psychonomic Bulletin & Review* 23(5), [PubMed](https://pubmed.ncbi.nlm.nih.gov/26833314/)). Feedback after *good* trials improved retention in one study (Chiviacowsky & Wulf 2007, [doi:10.1080/02701367.2007.10599402](https://doi.org/10.1080/02701367.2007.10599402)).
  - **Caveat:** a bias-corrected meta-analysis found the self-controlled-practice benefit small and "not currently distinguishable from zero" (McKay et al. 2022, *Meta-Psychology*, [link](https://conferences.lnu.se/index.php/metapsychology/article/view/2803)). Treat the autonomy and expectancy claims as plausible and cheap to honor, not as proven boosts to learning.

**For Pourfect:**
- **Competence (mechanic 1, Must):** one specific, actionable cue per pour, computed from what the simulation already knows (pour height at leveling, flow rate, tilt timing, wiggle frequency, centering). Lead with what went right when there is something (supports enhanced expectancy). Use *external-focus* wording about the milk and cup, not the body: "Bring the stream closer to the surface", not "Lower your wrist".
- **Fading guide (mechanic 12, Should):** this is the guidance hypothesis applied. The drill outline's opacity drops as the 10-pour average on that pattern rises, and it's off by default in Barista mode.
- **Autonomy:** the open ladder, no gating, an optional reminder with a user-set time, and an optional streak display. A Settings toggle to hide the streak is a Should: it costs nothing, and some pros won't want it. The Coach/Barista default can be changed at any time (mechanic 9).
- **Relatedness without a backend:** share your best pour through the system share sheet (mechanic 16, Should), opt-in Game Center achievements (mechanic 21, Could), and a warm "barista voice" in the copy. Leaderboards against strangers are out for v1 (section 3).

### 1.9 Juice and game feel

- "Juice" is the redundant audiovisual feedback that makes interaction satisfying: things that wobble, squirt, and bounce (Jonasson & Purho, "Juice It or Lose It", GDC Europe 2012, [GDC Vault](https://gdcvault.com/play/1016789/Juice-It-or-Lose)). Steve Swink, *Game Feel* (Morgan Kaufmann, 2008), is the standard text on real-time control, simulated space, and polish.
- **Evidence:** visual embellishments reliably raised how appealing a game looked, but improved *competence* experience only in some conditions (Hicks et al. 2019, CHI PLAY, [doi:10.1145/3311350.3347171](https://doi.org/10.1145/3311350.3347171)). Juice makes good feedback feel better. It doesn't replace good feedback.
- **Apple HIG on haptics:** use them consistently so each pattern means one thing, keep them in harmony with the visuals and sound, avoid overuse, make them optional, and *"ensure that haptic vibrations don't disrupt experiences involving device features like the camera, gyroscope, or microphone"* ([HIG, Playing haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics)).

**For Pourfect:**
- **During the pour:** a subtle, continuous haptic tied to flow rate, plus a pour sound. **Important:** Pourfect reads device tilt through Core Motion, and HIG warns that haptics can disturb the gyroscope. Test whether continuous haptics add noise to the tilt input. If they do, use light transient taps only (for example at the "level the cup" moment), or filter the motion data.
- **Result:** the score counts up (fast, under 0.6 s), the pattern name lands, and the progress ring ticks forward. Use the system `success` notification haptic *only* for a mastery or a personal best so that it keeps its meaning.
- **Mastery reveal (mechanic 4, Must):** the dramatic moment. The silhouette dissolves into the user's pour, the date appears, and the haptic is synced to the animation. Provide a Reduce Motion fallback (a crossfade) and keep VoiceOver announcements ("Heart mastered. Your best pour scored 86.").
- **Keep it short:** pros will see this hundreds of times. Barista mode shortens the celebrations and hides confetti-like effects.

### 1.10 IKEA effect

- **Evidence:** people value things they made themselves more, *but only when the labor succeeds*. When the creation was destroyed or left unfinished, the effect disappeared (Norton, Mochon & Ariely 2012, *Journal of Consumer Psychology* 22(3):453–460, [doi:10.1016/j.jcps.2011.08.002](https://doi.org/10.1016/j.jcps.2011.08.002); [Harvard DASH](https://dash.harvard.edu/handle/1/12136084)).

**For Pourfect:** this is the core of the existing Gallery decision: a mastered tile shows *your* best pour, not stock art.
- **Watch your pour** (mechanic 16, Should): store the input trace (finger position and flow over time, plus tilt), not video. That's a few KB per pour. If the simulation is deterministic, replay re-renders the trace. If it isn't, save a short clip or an image of the best pour only.
- **Showcase successes, not failures:** the Gallery shows bests. History lists can exist in detail views, but failed pours shouldn't be put on display.
- **A best pour can be replaced by a higher drill score** (already decided). Treat the replacement as a small celebration ("New best Heart: 91").

### 1.11 Near-miss effect

- **Evidence:** in a simplified slot-machine task, near-misses were rated *less pleasant* than full misses but *more motivating*. They activated reward circuitry that also responds to wins, especially when the player had personal control (Clark et al. 2009, *Neuron* 61(3):481–490, [PMC2658737](https://pmc.ncbi.nlm.nih.gov/articles/PMC2658737)). In gambling, near-misses are engineered and carry no information. That's the manipulative part.

**For Pourfect (mechanic 7, Must):** in a skill task, a near-miss is *real information*. A 68 really is close to the 70 that counts.
- Show the true gap and the reason: "68. Two points short. Symmetry was the gap."
- **Hard rule:** the score is a pure function of the pour. Never adjust it toward 69, never fake "so close" messages, and never vary the threshold. Put this in a unit test: identical input traces produce identical scores.

---

## 2. Concrete mechanics (detail)

All mechanics fit Home, Gallery, the result screen after a pour, Settings, and onboarding. None adds a screen or a user task.

### Must (v1)

1. **Honest score plus one fix (Result).** Score 0–100, recognized pattern, one actionable cue. Lead with a strength if there is one. Barista mode can expand to a breakdown (symmetry, definition/contrast, centering, flow consistency, timing). Principle: SDT competence; informational feedback (Deci et al. 1999).
2. **"Pour again" (Result).** It's the primary button, and a swipe gesture also works. The target is under 2 s to a fresh cup. Drills restart the same pattern. Principle: Fogg ability; Ovsiankina resumption.
3. **Progress line plus next-closest pointer (Result, Home).** "Heart 2/3" on every recognized pour. After a mastery, show "Next closest: Winged heart 3/5". Principle: goal gradient and post-reward reset (Kivetz et al. 2006).
4. **Mastery reveal (Result → Gallery).** Already decided. Add synced haptics and sound, Reduce Motion, and VoiceOver. Principle: juice; IKEA effect.
5. **Forgiving streak (Home).** Rest days (earn 1 per 7, hold at most 2, applied automatically), longest streak and total days always shown, blameless restart, any single pour counts. Principle: loss aversion tempered by slack (Sharif & Shu 2017), broken-streak research (Silverman & Barasch 2023), and Duolingo's two-freeze result.
6. **Humane reminder (system).** See 3.3 for the copy and rules.
7. **Honest near-miss (Result).** For pours 60–69 on a pattern, state the gap and the reason. Scores are deterministic (with a unit test).
8. **Local event log (data).** See section 5.

### Should (v1 if time allows)

9. **Coach / Barista defaults** from one onboarding question (see section 4).
10. **Personal-best beat and first-recognition surprise.**
11. **Real endowed progress:** the onboarding pour counts, and a "started" ring appears on first recognition.
12. **Fading guide outline in drills.**
13. **Drill consistency stats:** last-10 average, spread, and best.
14. **Streak milestones** at 3, 7, 30, and 100.
15. **Natural stopping point:** a session summary after about 10 pours or 15 minutes. Massed practice reliably depresses *performance* in the moment, while the learning benefit of spacing is small and debated (Lee & Genovese 1988, *Research Quarterly for Exercise and Sport* 59(4), [doi:10.1080/02701367.1988.10609373](https://doi.org/10.1080/02701367.1988.10609373)). So frame it as "good place to stop", not as a rule.
16. **Watch and share your best pour** (long-press on a mastered tile).
- Also Should: a **Settings toggle to hide the streak**.

### Could (later or experimental)

17. **System rating prompt** after a mastery reveal. HIG: ask "only after people have demonstrated engagement", avoid interrupting a task, and the system limits prompts to 3 per 365 days ([HIG, Ratings and reviews](https://developer.apple.com/design/human-interface-guidelines/ratings-and-reviews)).
18. **Suggested focus chip on Home.**
19. **Streak repair** by pouring on 2 separate occasions the next day.
20. **Home Screen widget** showing today's status, the streak, and the closest mastery.
21. **Game Center achievements** for the 12 masteries. Leaderboards later, if ever.
- Also Could: **fresh-start framing** on Mondays and the 1st of the month, and a **weekly recap** ("4 days, 37 pours, Heart average up 6").

---

## 3. The ethical line: dark patterns to avoid, and humane alternatives

### 3.1 Definitions and sources

- **Dark game design pattern:** "a pattern used intentionally by a game creator to cause negative experiences for players which are against their best interests and likely to happen without their consent". Named categories include *temporal* patterns (grinding, **playing by appointment**), *monetary* patterns (pay to skip, monetized rivalries), and *social* patterns (Zagal, Björk & Lewis 2013, FDG, [Chalmers record](https://research.chalmers.se/en/publication/177148)). For a critique of the concept, see Deterding et al., DiGRA 2020 ([PDF](https://eprints.whiterose.ac.uk/156460/1/DiGRA_2020_paper_189.pdf)).
- **UX dark-pattern taxonomy:** nagging, obstruction, sneaking, interface interference, forced action (Gray et al. 2018, CHI, [doi:10.1145/3173574.3174108](https://doi.org/10.1145/3173574.3174108)).
- **US regulator view:** FTC staff report *Bringing Dark Patterns to Light* (Sept 2022), which also notes that dark patterns do more harm in combination ([PDF](https://www.ftc.gov/system/files/ftc_gov/pdf/P214800%20Dark%20Patterns%20Report%209.14.2022%20-%20FINAL.pdf)).
- **Loot boxes:** spending on loot boxes is linked to problem-gambling severity (Zendle & Cairns 2018, *PLOS ONE*, [doi:10.1371/journal.pone.0206767](https://doi.org/10.1371/journal.pone.0206767)).
- **Apple App Store Review Guidelines** ([link](https://developer.apple.com/app-store/review/guidelines/)):
  - **5.6:** "Apps should never prey on users … or engage in any other manipulative practices within or outside of the app." "Repeated manipulative or misleading behavior … will lead to your removal from the Apple Developer Program."
  - **3.1.1:** loot boxes "must disclose the odds of receiving each type of item to customers prior to purchase."
  - **4.5.4:** push notifications "must not be required for the app to function" and should not be used for promotions "unless customers have explicitly opted in", with an opt-out.
  - **3.2.2(x):** apps "must not force users to rate the app" to access functionality.
- **Apple HIG notifications:** "Build trust by accurately representing the urgency of each notification". Use Time Sensitive only for events happening now or within an hour. Never use it for marketing. Provide in-app notification settings ([HIG, Managing notifications](https://developer.apple.com/design/human-interface-guidelines/managing-notifications)).

### 3.2 Avoid → humane alternative

| Avoid | Why it crosses the line | Pourfect alternative |
|-------|-------------------------|----------------------|
| **Streak shaming** ("You lost your 23-day streak", sad or crying mascot) | Turns loss aversion into guilt. Self-blame deepens the broken-streak drop-off (Silverman & Barasch 2023). | "Day 1. Fresh cup." The longest streak and total days stay visible. |
| **Guilt notifications** ("Your milk is getting cold… 😢", "We miss you") | Emotional manipulation; nagging (Gray et al.). | Neutral, inviting, rotating copy (3.3). |
| **Multiple or escalating reminders**, Time Sensitive reminders | Violates HIG urgency guidance and erodes the channel. Duolingo's rule was to "protect the channel" ([Lenny's](https://www.lennysnewsletter.com/p/how-duolingo-reignited-user-growth)). | At most one a day, only if not poured, `active`/`passive` level, auto-pause after 7 ignored days. |
| **Confirmshaming** on the reminder or streak toggle ("No thanks, I don't want to improve") | Interface interference. | Plain "Reminders: On / Off". |
| **Paid streak freezes / buy back your streak** | Monetizes loss aversion. Zagal's "pay to skip". | Rest days earned by practicing, never sold. |
| **Loot boxes, mystery rewards, random cosmetic drops** | Gambling mechanics (Zendle & Cairns 2018). Apple 3.1.1 odds rules. | Rewards only from skill: mastery, personal bests, recognitions. |
| **Fake near-misses, score nudging, rubber-banding scores** | The slot-machine near-miss (Clark et al. 2009). Deceptive, and fatal for pro trust. | Deterministic scores and an honest gap with its reason, with a unit test. |
| **Energy systems, cooldowns, "come back in 4 h"** | Zagal's "playing by appointment". Also contradicts "users will open the app as often as possible". | Unlimited pours, with a gentle optional stopping point (mechanic 15). |
| **Time-limited FOMO events** ("Swan unlock ends Sunday!") | Artificial scarcity; temporal dark pattern. | Everything is permanently available (open ladder). |
| **Infinite loop with no stopping cue** | Pushes usage past the point of benefit. | Session summary after about 10 pours or 15 min. |
| **Leaderboards ranking strangers** (v1) | Social comparison demotivates beginners. Score gaming. Needs a backend or moderation. | Compete with your past self: personal bests and consistency. |
| **Incentivized or forced rating prompts**, prompts in onboarding | Apple 3.2.2(x) and section 3 integrity rules; HIG ratings guidance. | System `requestReview` after a mastery reveal only. |
| **Permission ambush** at first launch | Nagging; lowers the opt-in rate. | Ask for notification permission after the first pour, with a reason ("Want a nudge at 8:00 if you haven't poured?"). |
| **Hiding progress or deleting it after inactivity** | Punishes a break. | Progress is permanent. |

### 3.3 Reminder copy rules (mechanic 6)

- One line, factual, inviting. Examples: "A cup's ready when you are." "Your Heart is at 2/3." "One pour keeps the streak at 12." "New cup, new chance at a Rosetta."
- **Rotate templates.** Duolingo found that repeated templates lose effectiveness and built a bandit that penalizes recently seen ones (Yancey & Settles 2020, KDD, ["A Sleeping, Recovering Bandit Algorithm for Optimizing Recurring Notifications"](https://research.duolingo.com/papers/yancey.kdd20.pdf); [Duolingo blog](https://blog.duolingo.com/hi-its-duo-the-ai-behind-the-meme/)). On the device, a simple "don't repeat the last 5" rotation is enough.
- **Personalize from local data:** closest mastery, current streak, rest days available.
- **Never** guilt, emoji tears, or a fake urgency level. Use `UNNotificationInterruptionLevel.active` (or `.passive`).
- **Auto-pause** after 7 consecutive days with the reminder fired and no pour. Show a quiet note on Home: "Reminders paused. Turn back on in Settings." This is a judgment call based on "protect the channel" and HIG's trust guidance.
- **Permission timing:** request after the first completed pour, not during the initial onboarding screens.

---

## 4. Serving both personas at once

The same core (realistic simulation, honest score, same mastery rule) with **different defaults for presentation**. The one onboarding question chooses the default, and both settings stay editable. In motor learning, *what helps a novice can slow an expert*, as the guidance hypothesis predicts. That's why the guide and hints fade or switch off instead of being forced on everyone.

| Dimension | Coach (beginner, no machine) | Barista (pro, practices with soapy water) |
|-----------|------------------------------|--------------------------------------------|
| Onboarding answer | "Never / a few times" | "I pour at work / regularly" |
| Result feedback | Score, pattern, **one** tip, encouraging tone | Score plus breakdown (symmetry, definition, centering, flow, timing), terse tone |
| Drill guide outline | On, fades with skill | Off by default |
| Locked-tile "how to pour" card | Prominent | Available, compact |
| Celebrations | Full mastery reveal, milestone moments | Shortened; mastery reveal kept, others minimal |
| Restart speed | Fast | Fastest: swipe to repour, skip animations |
| Progress emphasis | "2/3 to master", collection count | Consistency: last-10 average and spread, personal best |
| Streak | Shown | Shown, with an easy "hide streak" toggle |
| Suggested focus (Could) | Closest-to-mastery pattern | Lowest-consistency mastered pattern |

**Why this doesn't split the product:** the score, mastery thresholds, Gallery, and data are identical. Only feedback density, guide opacity, and animation length differ. A beginner who improves can flip to Barista. A pro can turn the guide back on for a new pattern.

**Beginner fun levers:** fast Tier 1 wins (3 pours), the onboarding pour counting for real, the first-recognition surprise, a full mastery reveal, warm copy.
**Pro rigor levers:** realism (already the bar), deterministic and explainable scores, a breakdown that matches what a trainer would critique, consistency stats, fast repetitions with minimal ceremony, no gamey fluff. Deliberate practice is effortful practice with immediate feedback, aimed at specific weaknesses (Ericsson, Krampe & Tesch-Römer 1993, *Psychological Review* 100(3), [doi:10.1037/0033-295X.100.3.363](https://doi.org/10.1037/0033-295X.100.3.363)). Drills plus the breakdown plus consistency stats are exactly that.

---

## 5. Measuring it locally (no backend)

### 5.1 What Apple gives you without your own server

- **App Store Connect App Analytics:** sessions, active devices, retention, crashes, and deletions, from users who agreed to share diagnostics with developers ("Usage data includes only users who have agreed to share their diagnostics and usage information with you"). No SDK is mentioned ([Apple, App Analytics](https://developer.apple.com/app-store/app-analytics/)). Use it for *cross-user* retention (D1/D7/D28 by install cohort and app version).
- **Xcode Organizer / TestFlight:** crash, hang, and energy reports and tester feedback from opted-in devices. Useful because the fluid simulation is heavy.
- **Privacy label:** Apple defines "collect" as "transmitting data off the device" in a way the developer can access beyond real-time handling ([Apple, App privacy details](https://developer.apple.com/support/app-privacy-on-the-app-store)). A purely on-device log isn't "collected", so the label can stay "Data Not Collected". A user-initiated export changes nothing as long as it's a file the user chooses to share. Still, mention it in the privacy policy.

### 5.2 On-device event log (mechanic 8, Must)

A SwiftData model, append-only, small:

- `PourEvent`: id, timestamp, mode (free / drill / onboarding), target pattern (drill only), recognized pattern or none, score, counted-toward-mastery (bool), duration, restart latency (time from result to next pour start), coach/barista mode, guide opacity.
- `AppEvent`: app open (cold or warm, and whether it came from a notification), reminder scheduled or fired, notification opened, rest day earned or used, streak broken or repaired, mastery, personal best, session summary shown and then "keep pouring" or app closed.

It's local only, never transmitted, prunable, and exportable.

### 5.3 Derived metrics (computed on the device)

| Question | Metric | Healthy signal |
|----------|--------|----------------|
| Is the habit forming? | Days active per week; current and longest streak; share of days covered by rest days | Active 4+ days/week by week 3 |
| Is the loop fast? | Median restart latency; pours per session | Restart under 2 s; 3–10 pours per session |
| Is difficulty in the flow band? | Rolling 70+ rate per pattern being practiced | Mostly 30–85%; long stretches at 0% suggest frustration |
| Is progress visible? | Days to first mastery; days between masteries; post-mastery dip (sessions in the 3 days after a mastery vs. before) | First mastery within days 1–3; little dip after a mastery |
| Is skill improving (pros)? | Last-10 average and spread per drilled pattern over time | Average rising, spread shrinking |
| Is the reminder helping or nagging? | Share of reminder-fired days with a pour within 2 h; consecutive ignored days | High conversion; auto-pause rarely triggers |
| Is the streak humane? | After a broken streak: share of users who pour again within 7 days | High recovery |
| Is usage healthy? | Sessions over 30 min; share of session summaries followed by "keep pouring" | Rare long sessions; stopping cue respected often |

### 5.4 Getting signal across users without a server

- **On-device metrics describe one person (n = 1).** They're good for in-app features (consistency stats, suggested focus) and for your own dogfooding. They aren't good for product decisions on their own.
- **For cross-user decisions:** (1) App Store Connect retention by app version, so you compare releases before and after a mechanic ships, as a rough pre/post test; (2) TestFlight groups with different build flags as poor-man's A/B cohorts; (3) a **"Share practice stats"** button in Settings that writes an anonymized JSON summary (the derived metrics above, no timestamps finer than a day) to the share sheet, so beta testers can send it voluntarily. Keep it off the main screens.
- **Don't** add a third-party analytics SDK. That changes the privacy label, adds a backend dependency, and conflicts with the no-account, no-iCloud decision.

---

## Source list

Peer-reviewed and academic
- Clark, Lawrence, Astley-Jones & Gray (2009). Gambling near-misses enhance motivation to gamble and recruit win-related brain circuitry. *Neuron* 61(3). [PMC2658737](https://pmc.ncbi.nlm.nih.gov/articles/PMC2658737)
- Chen (2007). Flow in Games (and Everything Else). *CACM* 50(4). [PDF](https://khoury.northeastern.edu/~lieber/courses/csu670/f08/materials/p31-chen-flow-in-games.pdf)
- Chiviacowsky & Wulf (2007). Feedback after good trials enhances learning. *RQES* 78. [doi](https://doi.org/10.1080/02701367.2007.10599402)
- Dai, Milkman & Riis (2014). The Fresh Start Effect. *Management Science* 60(10). [doi](https://doi.org/10.1287/mnsc.2014.1901)
- Deci, Koestner & Ryan (1999). Meta-analytic review of extrinsic rewards and intrinsic motivation. *Psychological Bulletin* 125(6). [PubMed](https://pubmed.ncbi.nlm.nih.gov/10589297/)
- Ericsson, Krampe & Tesch-Römer (1993). Deliberate practice. *Psychological Review* 100(3). [doi](https://doi.org/10.1037/0033-295X.100.3.363)
- Fogg (2009). A behavior model for persuasive design. *Persuasive '09*. [doi](https://doi.org/10.1145/1541948.1541999)
- Ghibellini & Meier (2025). Interruption, recall and resumption: a meta-analysis of the Zeigarnik and Ovsiankina effects. *HSSC*. [doi](https://doi.org/10.1057/s41599-025-05000-w)
- Gray, Kou, Battles, Hoggatt & Toombs (2018). The Dark (Patterns) Side of UX Design. *CHI*. [doi](https://doi.org/10.1145/3173574.3174108)
- Hicks, Gerling, Dickinson & Vanden Abeele (2019). Juicy Game Design. *CHI PLAY*. [doi](https://doi.org/10.1145/3311350.3347171)
- Kahneman & Tversky (1979). Prospect Theory. *Econometrica* 47(2). [doi](https://doi.org/10.2307/1914185)
- Kivetz, Urminsky & Zheng (2006). The Goal-Gradient Hypothesis Resurrected. *JMR* 43(1). [PDF](https://business.columbia.edu/sites/default/files-efs/pubfiles/1200/goalgradient.pdf)
- Lee & Genovese (1988). Distribution of practice in motor skill acquisition. *RQES* 59(4). [doi](https://doi.org/10.1080/02701367.1988.10609373)
- McKay et al. (2022). Meta-analytic findings of the self-controlled motor learning literature. *Meta-Psychology* 6. [link](https://conferences.lnu.se/index.php/metapsychology/article/view/2803)
- Norton, Mochon & Ariely (2012). The IKEA effect. *JCP* 22(3). [doi](https://doi.org/10.1016/j.jcps.2011.08.002)
- Nunes & Drèze (2006). The Endowed Progress Effect. *JCR* 32(4). [RePEc](https://ideas.repec.org/a/oup/jconrs/v32y2006i4p504-512.html)
- Ryan & Deci (2000). Self-determination theory. *American Psychologist* 55(1). [doi](https://doi.org/10.1037/0003-066X.55.1.68)
- Ryan, Rigby & Przybylski (2006). The motivational pull of video games. *Motivation and Emotion* 30. [doi](https://doi.org/10.1007/s11031-006-9051-8)
- Salmoni, Schmidt & Walter (1984). Knowledge of results and motor learning. *Psychological Bulletin* 95(3). [doi](https://doi.org/10.1037/0033-2909.95.3.355)
- Schultz, Dayan & Montague (1997). A neural substrate of prediction and reward. *Science* 275. [doi](https://doi.org/10.1126/science.275.5306.1593)
- Sharif & Shu (2017). The benefits of emergency reserves. *JMR* 54(3). [doi](https://doi.org/10.1509/jmr.15.0231)
- Silverman & Barasch (2023). On or Off Track: How (Broken) Streaks Affect Consumer Decisions. *JCR* 49(6). [doi](https://doi.org/10.1093/jcr/ucac029)
- Wilson, Shenhav, Straccia & Cohen (2019). The Eighty Five Percent Rule for optimal learning. *Nature Communications* 10. [PMC6831579](https://pmc.ncbi.nlm.nih.gov/articles/PMC6831579)
- Wulf & Lewthwaite (2016). OPTIMAL theory of motor learning. *PB&R* 23(5). [PubMed](https://pubmed.ncbi.nlm.nih.gov/26833314/)
- Yancey & Settles (2020). A Sleeping, Recovering Bandit Algorithm for Optimizing Recurring Notifications. *KDD*. [PDF](https://research.duolingo.com/papers/yancey.kdd20.pdf)
- Zagal, Björk & Lewis (2013). Dark Patterns in the Design of Games. *FDG*. [record](https://research.chalmers.se/en/publication/177148)
- Zendle & Cairns (2018). Video game loot boxes are linked to problem gambling. *PLOS ONE*. [doi](https://doi.org/10.1371/journal.pone.0206767)

Books and practitioner sources
- Eyal, *Hooked* (2014). [nirandfar.com/hooked](https://www.nirandfar.com/hooked/); "The Morality of Manipulation" [link](https://www.nirandfar.com/morality-of-manipulation/)
- Fogg Behavior Model. [behaviormodel.org](https://behaviormodel.org/)
- Csikszentmihalyi, *Flow: The Psychology of Optimal Experience* (1990).
- Swink, *Game Feel* (2008).
- Jonasson & Purho, "Juice It or Lose It", GDC Europe 2012. [GDC Vault](https://gdcvault.com/play/1016789/Juice-It-or-Lose)
- Duolingo: [How the streak builds habit](https://blog.duolingo.com/how-duolingo-streak-builds-habit), [Improving the streak](https://blog.duolingo.com/improving-the-streak), [Hi, it's Duo](https://blog.duolingo.com/hi-its-duo-the-ai-behind-the-meme/); Mazal on Duolingo growth, [Lenny's Newsletter](https://www.lennysnewsletter.com/p/how-duolingo-reignited-user-growth)
- FTC (2022), *Bringing Dark Patterns to Light*. [PDF](https://www.ftc.gov/system/files/ftc_gov/pdf/P214800%20Dark%20Patterns%20Report%209.14.2022%20-%20FINAL.pdf)

Apple
- [App Store Review Guidelines](https://developer.apple.com/app-store/review/guidelines/) (1.1.6, 3.1.1, 3.2.2(x), 4.5.4, 5.1.1, 5.6)
- HIG: [Managing notifications](https://developer.apple.com/design/human-interface-guidelines/managing-notifications), [Playing haptics](https://developer.apple.com/design/human-interface-guidelines/playing-haptics), [Ratings and reviews](https://developer.apple.com/design/human-interface-guidelines/ratings-and-reviews)
- [App Analytics](https://developer.apple.com/app-store/app-analytics/), [App privacy details](https://developer.apple.com/support/app-privacy-on-the-app-store)

### Confidence notes
- The Duolingo figures are company-reported A/B results (blog posts and an ex-CPO interview), not peer-reviewed. They're directionally reliable, and the effect sizes are specific to Duolingo.
- The memory version of the Zeigarnik effect is not reliably supported. The design relies on resumption and goal gradient instead.
- The motor-learning motivation effects (autonomy, feedback after good trials) are weaker after bias correction. They're recommended because they cost little and do no harm, not because they're proven.
- The 85% rule is derived for simple binary tasks. Here it's only a heuristic for picking a band.
- Reading for Swink (*Game Feel*) and Csikszentmihalyi (*Flow*) was not re-verified for this note. They're cited as standard references for their general frameworks.
- The 7-day reminder auto-pause, the thresholds of 10 pours or 15 minutes, and "1 rest day per 7, hold at most 2" are design choices informed by the sources, not values taken from them. Tune them with the local metrics in section 5.
