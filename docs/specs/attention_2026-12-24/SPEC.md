---
type: spec
spec-id: attention_2026-12-24
title: Attention
status: draft
phase:
created: 2026-12-24
updated: 2026-12-24
author: Claude (Opus 5.6), decided with Christian Stelmach
---

# Attention: Specification

Last Updated: 2026-12-24 | Version: 1.0 (draft, before its review)

## Read first

- **Base.** `main` after the sister chains [aligned-titles](../aligned-titles_2026-12-23/SPEC.md) and
  [session-board](../session-board_2026-12-23/SPEC.md) have landed and the board's app is installed. Stop
  when no record folder `$HOME/.cache/tavs/board/` exists or the installed app shows no board.
- **Ownership.** This chain runs alone, so it owns the shell side and the app.
- **Live sessions.** Until the landing nothing here runs `tavs sync`, installs an app, or edits
  `~/.tavs/user.conf`. The trials of Phase 1 use scratch windows and a test build with its own bundle name.
- **Public repository.** No real project names, session ids, names or private paths in committed files.
  `docs/specs/` is git-ignored: commit with `git add -f`.
- **Evidence.** `/Volumes/external/agent-data/reports/2026-12-23/tavs-board-discovery_prior-art_1600.md`
  (parts A to C, ideas 2, 4, 6, 7) and `…_platform_1600.md` with the corrections at its top.

## Table of Contents

1. [Project Overview](#1-project-overview)
2. [Goals and Success Criteria](#2-goals-and-success-criteria)
3. [Architecture and Design](#3-architecture-and-design)
4. [Contracts](#4-contracts)
5. [Decisions and Rationale](#5-decisions-and-rationale)
6. [Implementation Phases](#6-implementation-phases)
7. [Constraints and Boundaries](#7-constraints-and-boundaries)
8. [Rejected Alternatives](#8-rejected-alternatives)
9. [Verification Strategy](#9-verification-strategy)
10. [Open Questions](#10-open-questions)

## 1. Project Overview

**Name:** Attention

**Summary:** A finished session stays green until the person has looked at it. A question, a permission
prompt or an API error that waits for five minutes unseen sends one Mac notification. One key goes to the
session that has waited longest.

**Core purpose:** No session waits unnoticed, and nothing asks for attention twice.

**Today:** A finished turn is green for 60 s and then fades to purple, whether the person saw it or not.
Somebody who comes back after ten minutes cannot tell what is new. A waiting prompt shows only in its own
window and, with the board, in the menu bar.

## 2. Goals and Success Criteria

| # | Goal | Success criterion | Priority |
|---|---|---|---|
| G1 | Green means "finished, not seen" | On ten live spot checks every green session was not looked at since its turn ended, and every one looked at for 3 s is purple within 20 s | Must |
| G2 | No wait is missed | Each question, permission prompt or API error that waits 5 minutes unseen gives exactly one notification, within 30 s of the fifth minute | Must |
| G3 | No noise | None for a wait that was looked at, for a finished turn or for a checkpoint; none while TAVS is paused or locked | Must |
| G4 | One key to the next session | From the key press to the right window in front: at most 1 s at a load below 40. Pressing again goes to the next one | Must |
| G5 | Safe without the app | When the app is off, older or not allowed to ask Ghostty, colours behave as today | Must |
| G6 | Still quiet | The app stays below 1 % of a core on average with 35 sessions, the board's own limit | Must |

## 3. Architecture and Design

| Component | Purpose | Location (new unless noted) |
|---|---|---|
| Focus watch | Knows which terminals are in front, and whether somebody is there | `Sources/TAVSApp/focus-watch.swift` |
| Seen marks | Writes one mark per terminal (4.1) | `Sources/TAVSApp/seen-marks.swift` |
| Reminder | Decides which waits are due, sends and withdraws notifications | `Sources/TAVSApp/wait-reminder.swift`; the decision is a pure function |
| Next session | Order and choice of the jump (4.5), a pure function on the board's model | `session-board-model.swift` (existing by then) |
| Green until seen | The idle worker waits for the mark | `src/core/idle-worker-background.sh`, `trigger.sh` (`idle` route) |
| Jump command | `tavs jump` | `src/cli/cmd-jump.sh` |

```mermaid
graph LR
  R[Records of all terminals] --> W[Focus watch]
  G[Ghostty: front tab] --> W
  W --> S[Seen mark]
  S --> I[Idle worker: green to purple]
  R --> N[Reminder]
  S --> N
  N -->|click| J[Jump of the board]
  K[Key or script: tavs jump] --> J
```

The record stays the single truth about a session, and only the shell writes it. The app writes only seen
marks, and it paints nothing: the idle worker holds the terminal's delivery context, so a mark that
comes too late can never repaint a newer turn.

**When the app asks Ghostty.** macOS reports for free which app is in front. The app asks Ghostty for its
front tab once a second, and only while Ghostty is in front **and** at least one session is finished and
unseen, or waits. Otherwise it asks nothing.

## 4. Contracts

### 4.1 The seen mark

`$HOME/.cache/tavs/seen/ttysNNN.env`, written only by the app, by a rename. Folder 0700, file 0600.

| Key | Value |
|---|---|
| `v` | `1` |
| `tty`, `pid`, `started`, `since` | copied from the record the person looked at |
| `seen` | time of the mark, unix seconds |

A mark counts only when `tty`, `pid`, `started` and `since` equal the terminal's record. A mark for an earlier
turn or wait is therefore worthless by itself, and nobody has to delete it. The app removes marks of
terminals that have no record.

The app says that it watches with one more key in the file it writes every minute anyway:
`WATCHES_FOCUS="1"` in `~/.tavs/mute.state`. The shell believes it only while `WRITTEN_EPOCH` is at most 120 s
old. The app leaves the key out while it may not ask Ghostty.

### 4.2 When something counts as seen

All of these hold for 3 s in a row:

1. Ghostty is the app in front, and the session's terminal is in the selected tab of its front window. In a
   split tab every visible terminal counts.
2. Somebody is there: the screen is not locked, the display is on, and the last key press or mouse
   movement is at most 2 minutes old.
3. The record is the same one, with an unchanged `since`.

A jump, a click on a row or on a notification does not count by itself. The 3 s do.

### 4.3 Green until seen

| Situation | Behaviour |
|---|---|
| Turn finished, the app watches, no mark | stays 🟩, `state` stays `complete` |
| The mark arrives | the worker's next tick (at most 15 s) starts the fade at its first purple step |
| `idle_prompt` notification, no mark | changes nothing |
| The app stops watching | the fade starts as today, with 60 s of green from then on |
| The app does not watch when the turn ends | as today |
| A large session's prompt cache nears cold | the cache tint colours the window as today; the eyes stay 🟩 until the mark |
| Next prompt, session's end | as today |
| Final checkpoint (`🟩 🌟`) | like a finished turn |
| Question, permission, error, waiting checkpoint, background work | unchanged: they do not fade |

The worker waits for a mark for at most 24 hours and then fades. So `state=complete` in the record means
"finished, not seen" while the app watches, and the board needs no further field.

### 4.4 The notification

- **Due** when a record's `waits` is `question`, `permission` or `error`, its `since` is at least 5 minutes ago,
  and no mark for this `since` exists. Checkpoints and finished turns never are: they have the person's own
  channel.
- **One per wait** (`tty` and `since`), also across a restart of the app.
- **Several due within 10 s** (after sleep or a pause) give one notification: "4 sessions need you". Its click
  goes to the one that has waited longest.
- **Text:** the project and name as in the title, and one of "Question", "Permission prompt" or "API error"
  with the minutes. Never the content of the question or the command: it can appear on a locked screen.
- **Click:** the board's jump to that terminal. When the terminal is gone, the notification disappears.
- **Withdrawn** as soon as the wait ends or is looked at.
- **Silent** while TAVS is paused, in a quiet period or locked. Waits that still last afterwards are then due.

### 4.5 The jump

`tavs jump` prints one line (project, name, what waits, minutes) and brings that window to the front.

- **List:** the board's group "Needs you", longest waiting first; when it is empty, the finished and unseen
  sessions, oldest first.
- **Choice:** the first of the list. When the terminal in front is itself in the list, the one after it, and after
  the last one the first again. Pressing the key repeatedly thus walks through all of them, without any
  memory of earlier presses.
- **Exit code:** 0 jumped; 1 nobody waits; 2 not possible, with the reason (app off, no permission, window
  stayed behind).

### 4.6 The board

A fourth group, "Finished, not seen", stands between "Needs you" and "Working", newest first: records with
`state=complete` while the app watches. The number in the menu bar stays the size of "Needs you".

## 5. Decisions and Rationale

"Person" marks a decision of 2026-12-23 (roadmap), "lead" one made while writing this spec, open to a veto.

| # | Decision | By | Why |
|---|---|---|---|
| D01 | Seen means: in front for 3 seconds. Green stays until then and turns purple afterwards | Person | Green gets one meaning: there is a result you do not know yet |
| D02 | The menu bar app watches the focus | Person | Nothing else can see it |
| D03 | One notification for a question, a permission prompt or an API error after 5 unseen minutes; a click opens the window; nothing for finished turns and checkpoints | Person | Those already have their own channel |
| D04 | A command jumps to the longest waiting session; a Hyper key calls it | Person | Agents and scripts can use it too |
| D05 | Waiting time shows only on the board | Person | Titles stay still |
| D06 | A mark file per terminal, bound to the turn by `since` | Lead | The record keeps one writer, and a late mark cannot touch a newer turn |
| D07 | The idle worker repaints, not the app | Lead | It already holds the context that refuses stale paints |
| D08 | Seen also needs somebody at the Mac | Lead | Otherwise the session left in front turns purple while the person makes coffee |
| D09 | The app announces its watching in `mute.state` | Lead | One heartbeat instead of two |
| D10 | Without a waiting session the jump goes to unseen finished ones | Lead | The key always answers "what next?" |
| D11 | Notifications never quote the question or command | Lead | They show on locked and shared screens |

## 6. Implementation Phases

### Phase 1: Three trials with the person

**Scope:** Small throwaway probes. Each answers one question the design rests on.

1. **Notification.** The installed app is signed ad hoc. macOS then sees every new build as another app and may
   refuse notifications or ask again. Compare: the self-signed certificate that `cmd-install-macos-app.sh`
   already knows, ad hoc, and a notification sent through Ghostty (`OSC 777` to the terminal). For each:
   does it appear, what does a click do, does it survive a reinstall?
2. **Front tab.** What does one question "which TTYs are in the selected tab of the front window" cost inside
   the app, without starting a process? Limit: 1 question per second stays below 0.5 % of a core.
3. **The key.** Who needs the permission to control Ghostty when BetterTouchTool runs `tavs jump`: the
   command itself, or the running app that it asks? Choose the way that needs one permission only.

**Acceptance criteria:**
- [ ] Each trial's result stands in PROGRESS.md with numbers and with what the person saw.
- [ ] One way is chosen for each. If no way gives a notification with a working click, the checkpoint asks
      the person.

### Phase 2: Focus watch and marks

**Scope:** 4.1 and 4.2 in the app.

**Acceptance criteria:**
- [ ] With an injected clock, front tab and input time, one test per condition of 4.2, each failing alone.
- [ ] No mark after 2.9 s, one after 3 s; leaving and coming back starts the 3 s again.
- [ ] Ghostty is not asked while another app is in front, or while nothing is unseen or waiting.
- [ ] Without the permission the key `WATCHES_FOCUS` is missing and the menu says why.

### Phase 3: Green until seen

**Scope:** 4.3 in the shell.

**Acceptance criteria:**
- [ ] One test per row of 4.3, through the real adapter and the worker.
- [ ] A mark whose `since` belongs to the turn before leaves a newer green alone.
- [ ] With an app that does not watch, titles, colours and times are exactly as before.
- [ ] No worker outlives its terminal, its session or 24 hours.

### Phase 4: The reminder

**Scope:** 4.4, with the way chosen in Phase 1.

**Acceptance criteria:**
- [ ] One test per rule of 4.4 on the pure function, with made-up records.
- [ ] A restart of the app between the fifth and the sixth minute sends no second notification.
- [ ] The person saw a real one in a scratch session, clicked it, and landed in the right tab.

### Phase 5: The jump and the board's group

**Scope:** 4.5 and 4.6.

**Acceptance criteria:**
- [ ] Three waiting sessions and four key presses visit A, B, C, A.
- [ ] Each exit code has a test; the texts name project and reason.
- [ ] The person has picked the look of the new group from rendered pictures.

### Phase 6: Landing (needs the person's yes)

1. Independent reviews by `claude-reviewer` and `codex-reviewer`; findings checked before any fix.
2. Merge with `--no-ff`, keep the branch.
3. `tavs sync` first, then the app: the new shell without a watching app behaves as today.
4. The person allows notifications and sets the Hyper key in BetterTouchTool to `tavs jump`.
5. One day of real work, then G1 to G6 are measured.

**Way back:** the board's documented command puts the previous app back. The shell side then falls back to
today's fade by itself, because the key is missing.

**Acceptance criteria:**
- [ ] G1 to G6 hold; every deviation is recorded.
- [ ] The way back was tried once.

## 7. Constraints and Boundaries

**Out of scope:** snooze, sounds, notifications for finished turns or checkpoints, dimming or moving windows
(the paused organizer), waiting time in titles, breaks and study (the next spec).

**Known limits:** only Ghostty can be watched; sessions in other terminals fade as today and never count as
looked at, so their waits always give a notification. A window that lies visible beside the app in front does
not count as seen. A terminal hidden behind a zoomed split counts as visible.

**Technical constraints:** macOS 13 and later; system frameworks only (`UserNotifications` joins SwiftUI and
Foundation); no permission beyond controlling Ghostty and showing notifications, above all neither
Accessibility nor Input Monitoring; `/bin/bash` 3.2 and zsh; tests only through `tests/run-isolated.sh`.

**Where the work lives:** worktree
`/Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals/attention`, branch
`feat/attention`. Build output under `/Volumes/external/agent-data/builds/`.

## 8. Rejected Alternatives

| Alternative | Why rejected |
|---|---|
| Seen at the next key press in the session | The shell cannot see key presses, and reading alone would not count |
| Focus reports of the terminal (`CSI ? 1004`) | They arrive as input of Claude Code, which TAVS cannot read |
| Watching windows through Accessibility | A second, far-reaching permission for the same answer |
| The app paints purple itself | It has no delivery context: a late paint could cover a newer turn |
| A field "seen" in the record | Two writers for one file |
| Notify at once, or after 1 s as cmux and Herdr do | With 35 sessions that is noise; the person chose 5 minutes |
| Remember the last jump target | The terminal in front already tells where the person is |

## 9. Verification Strategy

- **Tests first**, one per behaviour. Focus, input time, clock and notification centre are injected.
- **Live only with the person:** the trials of Phase 1, the click in Phase 4, the key in Phase 5.
- **Cost:** CPU time of the test build over ten minutes with 35 changing records and Ghostty in front.
- The full suites run once per phase, one part after another, on a calm Mac.

## 10. Open Questions

- D08 and D10 are the lead's. A veto changes one condition or one line, not the design.
- Should the fade start at once when the window is seen while the person still reads the answer? The
  decision D01 says yes. If the change of colour disturbs, a minimum of 60 s green is one number.
