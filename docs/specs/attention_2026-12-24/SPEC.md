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

Last Updated: 2026-12-24 | Version: 1.1 (after its review)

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
11. [Review Notes](#11-review-notes)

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
| G1 | Green means "finished, not seen" | In ten live spot checks against the app's own log of front terminals: no green session has a valid mark, and every one that fulfilled 4.2 is purple within 35 s of its mark | Must |
| G2 | No wait is missed | Each question, permission prompt or API error that waits 5 minutes unseen is part of exactly one notification, within 30 s of the fifth minute or of the end of a pause, lock or sleep | Must |
| G3 | No noise | None for a wait that was looked at, for a finished turn or for a checkpoint; none while TAVS is paused or locked | Must |
| G4 | One key to the next session | From the key press to the right window in front: at most 1 s at a load below 40. Pressing again goes to the next one | Must |
| G5 | Safe without the app | When the app is off, older or not allowed to ask Ghostty, colours behave as today | Must |
| G6 | Still quiet | With 35 sessions the app stays below 1 % of a core on average, the board's own limit. A worker that waits for a mark starts no process per tick except its `sleep` | Must |

## 3. Architecture and Design

| Component | Purpose | Location (new unless noted) |
|---|---|---|
| Focus watch | Knows which terminals are in front, and whether somebody is there | `Sources/TAVSApp/focus-watch.swift` |
| Seen marks | Writes the mark per terminal and the dialog list (4.1) | `Sources/TAVSApp/seen-marks.swift` |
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
front tab once a second, and only while Ghostty is in front **and** a record is unseen (4.2), or waits as
`question`, `permission` or `error` and has not been seen. Otherwise it asks nothing.

## 4. Contracts

### 4.1 What the app remembers, and one more key in the record

Both files lie in `$HOME/.cache/tavs/seen/` (folder 0700, files 0600). Only the app writes them, by a rename.

**The mark, `ttysNNN.env`,** says that a finished turn was seen. The waiting worker reads it.

| Key | Value |
|---|---|
| `v` | `1` |
| `tty`, `pid`, `started`, `since` | copied from the record the person looked at |
| `seen` | time of the mark, unix seconds |

It is **valid** when `tty`, `pid` and `started` equal the record's and its `since` is not older than the end of that turn. A
later `since` within the same rest (a checkpoint report, the end of a background shell) keeps it valid.

**The dialog list, `dialogs.json`,** is read by the app alone. One entry per dialog or API error: `tty`, `pid`, `started`,
`asked`, `seen`, `notified` (each of the last two empty until it happened). It answers "seen?" and "already told?", also
after a restart. A terminal's entries go when its `waits` becomes empty. One mark per terminal would not do: a question
that covers a permission prompt for a minute would overwrite what is known about the prompt.

**New key `asked` in the record** (aligned titles 4.3; readers ignore unknown keys, so `v` stays `1`): when the
shown dialog was opened, or when the API error came; else empty. Each pair of the dialog set keeps its opening
time. `since` cannot name a wait: a second permission prompt under a still open one leaves it unchanged, and a
question that comes and goes moves it.

The app removes files and entries of terminals that have no record.

**The app says that it watches** with one more key in the file it writes every minute anyway:
`WATCHES_FOCUS="1"` in `~/.tavs/mute.state`, in quotes (the Python reader refuses the whole file otherwise). It
leaves the key out while it may not ask Ghostty.

### 4.2 Unseen and seen

**Unseen** is a record with `state=complete` and `waits` empty or `final`, in a Ghostty terminal, while the app
watches, without a valid mark. Every part of TAVS uses this one definition.

A finished turn, a dialog, an error or a session with background work counts as **seen** when all of these hold
for 3 s in a row:

1. Ghostty is the app in front, and the session's terminal is in the selected tab of its front window. In a
   split tab every visible terminal counts.
2. Somebody is there: the screen is not locked, the display is on, and the last key press or mouse movement of
   the hardware is at most 2 minutes old.
3. The record keeps its `tty`, `pid`, `started`, `since` and `asked`.

A dialog or an error also counts as seen at once when a key is pressed while its terminal is the focused one:
otherwise a prompt answered within 2 s would give a notification while the approved command runs. A jump or a
click does not count by itself. Marks are written also while TAVS is paused or locked.

### 4.3 Green until seen

| Situation | Behaviour |
|---|---|
| Turn finished, unseen | stays 🟩, `state` stays `complete`, a worker waits |
| The mark arrives | at the worker's next tick (at most 15 s) the fade starts at its first purple step |
| `idle_prompt` notification, unseen | paints green again and starts a fresh waiting worker with its own delivery. `since` stays when the state was `complete`, `idle` or `reset`; otherwise the turn ended now. This repairs a lost or refused `Stop` |
| `idle_prompt` with a valid mark | as today |
| The app stops watching | after 20 ticks in a row in which `WRITTEN_EPOCH` did not change (about 5 minutes awake), or once the key is gone: the fade starts as today. One change sets the count to zero |
| The app does not watch when the turn ends | as today |
| The terminal is not Ghostty itself (`TERM_PROGRAM` is not `ghostty`; inside tmux it is `tmux`) | as today |
| A large session's prompt cache nears cold | the waiting worker paints the cache tint itself; the eyes stay 🟩. Cold brings back green, not `reset` |
| A mark while a tint is on | eyes, title and record change; the tint stays |
| Background work falls back to "finished" and has a mark | straight to purple |
| Final checkpoint (`🟩 🌟`) | like a finished turn |
| Question, permission, error, waiting checkpoint, background work | unchanged: they do not fade |
| Next prompt, session's end | as today |

Rules for the waiting worker:

1. It stays in its own loop until the mark. The clock of the fade and today's limit of 450 s start there.
2. Neither cold, nor a missing signal file, nor failed renders, nor the 8 hours of the cache phase end the wait.
3. A tick reads the mark and the heartbeat with shell builtins. Pause and lock are checked only before a paint.
4. Every 5 minutes it asks the helper whether its delivery still counts, as the cache phase does, and ends if not.
5. A paint that fails after a mark is repeated after a second, not at the next tick.
6. After 70 hours without a mark it fades. macOS cleans `/tmp` after about three days, and with it the files that
   allow the worker to paint; a weekend still passes.

### 4.4 The notification

- **Due** when a record's `waits` is `question`, `permission` or `error`, its `asked` is at least 5 minutes ago, and its
  entry in the dialog list has neither `seen` nor `notified`. Checkpoints and finished turns never are: they have the person's own
  channel.
- **Several due within 10 s** give one notification: "4 sessions need you". Its number follows the waits that
  are left.
- **After waking, unlocking or a pause** the app waits 30 s before it judges, so that the person can look first.
- **Text:** the project and name as in the title, and one of "Question", "Permission prompt" or "API error"
  with the minutes. Never the content of the question or the command: it can appear on a locked screen.
- **Click:** the board's jump, for a bundle to the session that has waited longest at the moment of the click. When
  no terminal is left, the notification disappears.
- **Withdrawn** as soon as none of its waits is left or unseen.
- **Silent** while TAVS is paused, in a quiet period or locked. Waits that still last afterwards are then due.

### 4.5 The jump

`tavs jump` prints one line (project, name, what waits, minutes) and brings that window to the front. The running
app does the work, so it also knows its last jump.

- **List:** first the board's group "Needs you", longest waiting first, then the unseen sessions, oldest first. Equal
  times are ordered by `tty`. Only terminals that Ghostty knows are in it.
- **Choice:** when the focused terminal is in the list, the entry after it. When it is the target of the last jump and has
  left the list since (the person answered), the entry after its old place. Else the first. After the last comes
  the first.
- **A window that cannot be raised** is left out with its name in the line, and the next one is tried.
- **Exit code:** 0 jumped; 1 nobody waits; 2 not possible, with the reason (app off, no permission, no window could be
  raised).

### 4.6 The board

A fourth group, "Finished, not seen", stands between "Needs you" and "Working", newest first: the unseen sessions
of 4.2. The number in the menu bar stays the size of "Needs you".

## 5. Decisions and Rationale

"Person" marks a decision of 2026-12-23 (roadmap), "lead" one made while writing this spec, open to a veto.

| # | Decision | By | Why |
|---|---|---|---|
| D01 | Seen means: in front for 3 seconds. Green stays until then and turns purple afterwards | Person | Green gets one meaning: there is a result you do not know yet |
| D02 | The menu bar app watches the focus | Person | Nothing else can see it |
| D03 | One notification for a question, a permission prompt or an API error after 5 unseen minutes; a click opens the window; nothing for finished turns and checkpoints | Person | Those already have their own channel |
| D04 | A command jumps to the longest waiting session; a Hyper key calls it | Person | Agents and scripts can use it too |
| D05 | Waiting time shows only on the board | Person | Titles stay still |
| D06 | A mark file per terminal for turns, one list of the app for dialogs | Lead | The record keeps one writer, and a late mark cannot touch a newer turn |
| D07 | The idle worker repaints, not the app | Lead | It already holds the context that refuses stale paints |
| D08 | Seen also needs somebody at the Mac | Lead | Otherwise the session left in front turns purple while the person makes coffee |
| D09 | The app announces its watching in `mute.state` | Lead | One heartbeat instead of two |
| D10 | The jump goes on to unseen sessions after those that wait | Lead | The key always answers "what next?", also while a checkpoint waits for days |
| D11 | Notifications never quote the question or command | Lead | They show on locked and shared screens |
| D12 | Green fades unseen after 70 hours | Lead | After three days macOS may have removed what the worker needs to paint; green would then stay for good |
| D13 | A key press in the focused terminal counts as seen for a dialog | Lead | Quick answers are the normal case with the jump key |

## 6. Implementation Phases

### Phase 1: Three trials with the person

**Scope:** Small throwaway probes. Each answers one question the design rests on.

1. **Notification.** The installed app is signed ad hoc. macOS then sees every new build as another app and may
   refuse notifications or ask again. `cmd-install-macos-app.sh` tries a self-signed certificate first: find out why
   the installed app does not carry it. Then compare that certificate, ad hoc, and a notification sent through
   Ghostty (`OSC 777` to the terminal). For each: does it appear, what does a click do, does it survive a
   reinstall? If only Ghostty's way works, withdrawing and bundling fall away, and the checkpoint asks the person.
2. **Front tab.** What does one question "which TTYs are in the selected tab of the front window, and which is
   focused" cost, in the app without starting a process, and in Ghostty itself? Limit: one per second stays below
   0.5 % of a core in the app.
3. **The key.** Who needs the permission to control Ghostty when BetterTouchTool runs `tavs jump`: the
   command itself, or the running app that it asks? And does the board's way bring a covered, a minimized and an
   other-Space window to the front while the app is **not** active: from the key, and from a click on a
   notification? Choose the way that works and needs one permission only.

**Acceptance criteria:**
- [ ] Each trial's result stands in PROGRESS.md with numbers and with what the person saw.
- [ ] One way is chosen for each. If no way gives a notification with a working click, the checkpoint asks
      the person.

### Phase 2: Focus watch and marks

**Scope:** 4.1 and 4.2 in the app.

**Acceptance criteria:**
- [ ] With an injected clock, front tab and input time, one test per condition of 4.2, each failing alone.
- [ ] No mark after 2.9 s, one after 3 s; leaving and coming back starts the 3 s again. A key press marks a dialog
      at once, but not a finished turn.
- [ ] Ghostty is not asked while another app is in front, or while nothing is unseen and every open dialog was seen.
- [ ] Without the permission the key `WATCHES_FOCUS` is missing and the menu says why.

### Phase 3: Green until seen

**Scope:** 4.3 in the shell.

**Acceptance criteria:**
- [ ] One test per row and per rule of 4.3, through the real adapter and the worker.
- [ ] A `Stop` whose observation was lost, and one refused by the grace period, end green and turn purple after a mark.
- [ ] Cold cache, then a mark: purple. A wake after 8 hours with a heartbeat that comes 30 s late leaves green alone.
- [ ] A mark of the turn before leaves a newer green alone; a final checkpoint reported 15 s after the mark brings
      no green back.
- [ ] With an app that does not watch, titles, colours and times are exactly as before.
- [ ] The process starts of a waiting worker are counted over ten ticks: only `sleep`.

### Phase 4: The reminder

**Scope:** 4.4, with the way chosen in Phase 1.

**Acceptance criteria:**
- [ ] One test per rule of 4.4 on the pure function, with made-up records.
- [ ] A restart of the app between the fifth and the sixth minute sends no second notification.
- [ ] A second permission prompt under an approved, still running one is notified; a prompt that a question
      covered for a minute is notified once and on time; one answered within 2 s never.
- [ ] The person saw a real one in a scratch session, clicked it, and landed in the right tab.

### Phase 5: The jump and the board's group

**Scope:** 4.5 and 4.6.

**Acceptance criteria:**
- [ ] Three waiting sessions and four key presses visit A, B, C, A. With A passed over and B answered, the next press
      goes to C. An unseen session is reached while a checkpoint waits. A window that stays behind is skipped.
- [ ] Each exit code has a test; the texts name project and reason.
- [ ] The person has picked the look of the new group from rendered pictures.

### Phase 6: Landing (needs the person's yes)

1. Independent reviews by `claude-reviewer` and `codex-reviewer`; findings checked before any fix.
2. Merge with `--no-ff`, keep the branch.
3. `tavs sync` first, then the app: the new shell without a watching app behaves as today.
4. The person allows notifications and sets the Hyper key in BetterTouchTool to `tavs jump`.
5. One day of real work with a local log of the front terminals and its changes, then G1 to G6 are measured. The log is
   switched off afterwards.

**Way back:** the board's documented command puts the previous app back. The shell side then falls back to
today's fade by itself, because the key is missing.

**Acceptance criteria:**
- [ ] G1 to G6 hold; every deviation is recorded.
- [ ] The way back was tried once.

## 7. Constraints and Boundaries

**Out of scope:** snooze, sounds, notifications for finished turns or checkpoints, dimming or moving windows
(the paused organizer), waiting time in titles, breaks and study (the next spec).

**Known limits:** only Ghostty can be watched; sessions in other terminals fade as today, their waits always give a
notification, and the jump leaves them out. A window that lies visible beside the app in front does not count as
seen. A terminal hidden behind a zoomed split counts as visible. A permission that another hook approves without the
person can still give a notification while its command runs.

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
| Bind a wait to `since` | It neither starts with a second dialog nor survives a covered one |
| Ignore `idle_prompt` while green | It is the only repair of a lost `Stop` |
| Notify at once, or after 1 s as cmux and Herdr do | With 35 sessions that is noise; the person chose 5 minutes |

## 9. Verification Strategy

- **Tests first**, one per behaviour. Focus, input time, clock and notification centre are injected.
- **Live only with the person:** the trials of Phase 1, the click in Phase 4, the key in Phase 5.
- **Cost:** CPU time of the test build and of Ghostty over ten minutes with 35 changing records and Ghostty in front;
  process starts of a waiting worker.
- The full suites run once per phase, one part after another, on a calm Mac.

## 10. Open Questions

- D08, D10, D12 and D13 are the lead's. A veto changes one condition or one line, not the design.
- Should the fade start at once when the window is seen while the person still reads the answer? The
  decision D01 says yes. If the change of colour disturbs, a minimum of 60 s green is one number.

## 11. Review Notes

**Reviewed by:** claude-reviewer, 2026-12-24 (4 critical, 12 important, 5 minor findings; 5 of 10). The code claims behind the
critical ones were checked before the change.

**Changes from the review:** the late `idle_prompt` renews green instead of being ignored; the waiting worker stays in its own
loop and paints the cache tint itself; a lost heartbeat or a sleep no longer starts the fade; a wait is bound to the opening
of its dialog (`asked`), and the app keeps a list of what was seen and told; one definition of "unseen"; one list for the jump, which skips
what it cannot raise and goes on from its old place; terminals other than Ghostty are named in every contract; the limit
of 24 hours became 70 and is listed as a decision; goals that can be measured; two more questions for Phase 1.

**Solved differently than proposed:** the worker counts ticks without a new heartbeat instead of comparing times (bash 3.2 has
no clock without starting a process); the app remembers its last jump instead of reading the old place from the mark.

**Not adopted:** nothing.
