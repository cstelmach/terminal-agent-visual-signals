---
type: spec
spec-id: session-board_2026-12-23
title: Session board in the menu bar
status: draft
phase:
created: 2026-12-23
updated: 2026-12-23
author: Claude (Opus 5.6), decided with Christian Stelmach
---

# Session board in the menu bar: Specification

Last Updated: 2026-12-23 | Version: 1.3 (answers of the evening Q&A)

## Read first

- **Ownership.** This chain owns the Swift app (`src/macos/TAVSApp`), `src/core/helper-selection.sh` and
  `tests/run-isolated.sh`. Hooks, titles, the record and the command `tavs board check` belong to the sister
  chain [aligned-titles_2026-12-23](../aligned-titles_2026-12-23/SPEC.md). Its section 4.3 is the
  **contract** of the record this board reads, 4.1 the meaning of the eyes, 4.4 the fields the app's own
  intake must print too. Both chains touch `docs/ROADMAP.md`, `docs/API_REFERENCE.md` and
  `docs/BUG_REFERENCE.md`: titles merge first, then this chain merges `main` into its branch.
- **Base and start.** `main` after the interim landing of the titles chain (its Phase 4): then the records are
  live. Tests still use `tests/fixtures/board-records/`.
- **Already done before this chain:** the shell side of the organizer switch (4.4, first row) and the variable in
  `tests/run-isolated.sh`, as a repair on `main`. Check them, do not build them again.
- **Live sessions.** `/Applications/TAVS.app` is the build of 3 October 2026. Installing a new build is
  Phase 6 and needs the person's yes. Never drive the real Ghostty windows or the installed app from a
  test.
- **Public repository.** No real project names, session ids, names or private paths in committed files
  or pictures. `docs/specs/` is git-ignored: commit PLAN.md and PROGRESS.md with `git add -f`.
- **Evidence.** `/Volumes/external/agent-data/reports/2026-12-23/tavs-board-discovery_*_1600.md`, above all
  `organizer`, `specs` and `check` (which wins), and `tavs-board-specs_review-claude_1725.md`.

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

**Name:** Session board

**Summary:** The TAVS menu bar app shows how many sessions need the person. A click opens a list of
all sessions in real columns, those that need them first. A click on a row brings that window to the
front.

**Core purpose:** From anywhere on the Mac, answer "does anything need me?" and get there in two
clicks.

**Today:** The installed app only pauses and schedules. The source also has an unfinished organizer (a
Sessions window with priorities and focus) whose "Go To" failed twice on real windows. The app rewrites
`~/.tavs/mute.state` about ten times a second and uses about 11 % of a core.

## 2. Goals and Success Criteria

| # | Goal | Success criterion | Priority |
|---|---|---|---|
| G1 | The count is right | The count equals the number of live records whose `waits` is `permission`, `question`, `error`, `checkpoint` or `questions`, within 2 s of a change; on ten spot checks in an hour of real work the titles agree | Must |
| G2 | The list is readable | 35 rows of one line each, plus the footer, fit into the `visibleFrame` height of the person's main display, in real columns | Must |
| G3 | One click to the window | A click brings the right Ghostty window and tab to the front, also when covered, minimized or on another Space; tried live by the person | Must |
| G4 | The app is quiet | Below 1 % of a core on average with 35 sessions and the list closed; `mute.state` is written about once a minute | Must |
| G5 | Installing changes no live session | After the install, hooks still use the portable helper, every title is unchanged, and the hooks' render time-outs per hour do not rise | Must |
| G6 | It can be undone | One documented command puts the previous app back | Must |

## 3. Architecture and Design

| Component | Purpose | Location (new unless noted) |
|---|---|---|
| Record reader | Reads and checks the record files | `Sources/TAVSApp/session-board-records.swift` |
| Board model | Drops dead sessions, groups, sorts, counts; a pure function of records, processes and time | `Sources/TAVSApp/session-board-model.swift` |
| Board view | The list and the menu bar label | `Sources/TAVSApp/session-board-view.swift` |
| Jump | Brings the Ghostty terminal with a given TTY to the front | `Sources/TAVSApp/session-board-jump.swift` |
| Scene | Window-style menu bar extra; the old menu items move into its footer | `TAVSApp.swift`, `MenuContent.swift` (existing) |
| Quiet scheduler | Stops the self-triggered `mute.state` loop | `Scheduler.swift`, `MuteState.swift` (existing) |
| Organizer switch | One file turns the native helper and the organizer on | `helper-selection.sh`, `Scheduler.swift`, `MenuContent.swift` (existing) |

```mermaid
graph LR
  R[Record files, one per terminal] --> M[Board model]
  P[Process table] --> M
  M --> C[Count in the menu bar]
  M --> L[List]
  L -->|tty| J[Ghostty to the front]
```

The board is a **reader**. It paints no terminal, writes no record, and selecting a row has no side
effect. The existing Sessions window previews a colour on selection; the board must not share that code.

Watching: one watch on the record folder plus a one-minute tick for ages and dead processes. The app
creates the folder when it is missing. `FileWatcher` restarts its waiting time at every event today; a
change must show within 2 s also under constant events. No process is started while the list is closed.

## 4. Contracts

### 4.1 Input

- The records of aligned-titles 4.3 in `$HOME/.cache/tavs/board/`, nothing else. They carry the shown
  texts for eyes, cache and usage.
- Refuse a file whose name does not match its `tty`, whose `tty` is not `/dev/ttys<digits>`, whose `v` is
  not 1, that lacks a key, that is a link or writable by others, or that holds a control character.
- A session is alive when its process exists, has the recorded start time, and still owns the TTY.

### 4.2 Groups and order

| Group | Records with | Order inside |
|---|---|---|
| Needs you | `waits` is `permission`, `question`, `error`, `checkpoint` or `questions` | longest waiting first |
| Working | `waits` is `auto`, or `state` is `processing`, `subagent`, `compacting`, `tool_error` or `background` | by project, then start |
| Resting | everything else | newest first |

The count in the menu bar is the size of "Needs you". At 0 only the TAVS symbol shows.

### 4.3 Columns

Eyes, cache, project, worktree mark, name, usage, subagents, time since `since`, id. Same symbols and
texts as in the title, so nothing has to be learned twice.

### 4.4 The organizer switch

`${TAVS_ORGANIZER_SWITCH:-$HOME/.tavs/organizer.enabled}`; only its existence counts.

| Without the switch | With it |
|---|---|
| `helper-selection.sh` neither starts nor picks the app's native helper | as today |
| The app registers terminals only at the first pause, lock or Restore Visibility, not at launch | at launch, as today |
| Sessions window and focus commands are hidden | shown |

"Restore Visibility" stays visible in both cases, because it is the way back from any restriction.
`tests/run-isolated.sh` points the variable at an existing file, because ten test files use a fixture that
answers as the native helper; only the new tests of the switch unset it.

### 4.5 The jump

Match the terminal by its `tty` in Ghostty's AppleScript. The TTY enters the script only after it matched
`/dev/ttys<digits>`. What comes after the match is decided by Phase 1's live trial. No match, or a window
that stays behind, gives a visible line in the row. loophub's way (read-only reference):
`~/.acms/mods/global_loophub/current/loophub/hooks/core/window-focus.ts`.

## 5. Decisions and Rationale

"Person" marks a choice made in the Q&A of 2026-12-23, "lead" one made by the lead session.

| # | Decision | By | Why |
|---|---|---|---|
| D01 | The board lives in the menu bar app | Person | Visible from everywhere; loophub already offers a terminal list |
| D02 | Unfinished focus features and the native writer stay off at first | Person | The new build must not change how 30 sessions paint |
| D03 | Data comes only from TAVS's own records | Lead | Same source as the title, no undocumented Claude Code file, no process per look |
| D04 | Three groups: needs you, working, resting | Lead | They match the colours: red and blue, orange and yellow, the rest. A finished turn is not "needs you": with 30 sessions the count would never be 0. "Finished, not seen" is the Attention spec's topic |
| D05 | One switch file for native helper and organizer | Lead | The shell can test it without starting a process |
| D06 | The look is chosen in rounds of rendered pictures | Lead | The person decides by eye, as with the title layout |
| D07 | The jump is tried live before anything is built on it | Lead | The first Go To used `focus` alone, the second added an activation, and both failed on covered windows |
| D08 | This chain starts after the titles chain has built the record | Person | Real data from the start, fewer conflicts, and an overloaded Mac carries one chain less |
| D09 | Waiting time is a column here and nowhere else | Person | The titles stay still |

## 6. Implementation Phases

### Phase 1: The jump, tried live

**Scope:** A small script with the candidate ways, which the person tries on scratch windows: `focus` alone;
`focus`, then activate Ghostty; the same from an app that yields its activation first
(`NSApp.yieldActivation(to:)`, macOS 14 and later).

**Acceptance criteria:**
- [ ] For each way the result on a covered, a minimized and an other-Space window, each with a second tab,
      stands in PROGRESS.md.
- [ ] One way is chosen. If none works for a case, the checkpoint says so and proposes the visible fallback.

### Phase 2: A quiet app, the switch and the intake

**Scope:** Fix the `mute.state` loop; add the app's side of the switch (4.4, second and third row); print the
fields of aligned-titles 4.4 from the app's own intake; add `Interrupt` and `StopFailure` to the event lists of `organizer-intake.swift` and
`terminal-visual-state.swift` (today both arrive as an unknown event).

**Acceptance criteria:**
- [ ] A test with a watcher that fires on every write shows that one outside change leads to one write.
- [ ] `WRITTEN_EPOCH` is never older than 120 s (the shell then treats the app as dead).
- [ ] Each row of 4.4 has a test.
- [ ] `tavs lock now`, `unlock` and `lock status` work with the new build without the switch.
- [ ] The app's intake and `portable_helper.py` print the same fields for the same payloads.
- [ ] `docs/todo/tPC17_20261214_stop-tavsapp-…` is closed with its measured result.

### Phase 3: The model

**Scope:** Record reader, liveness, groups, order and count, on the shared samples.

**Acceptance criteria:**
- [ ] Every file under `valid/` lands in its group, every one under `refused/` is dropped without affecting
      the others.
- [ ] A link, a file others may write, a dead process and a reused process id are refused.
- [ ] A change shows within 2 s under constant events; 100 records are read and sorted in under 20 ms.

### Phase 4: The view

**Scope:** Menu bar label and list. Render at least three distinct designs as pictures from the same
35 made-up sessions, dark and light, and ask the person to pick; then refine.

**Acceptance criteria:**
- [ ] The person has picked a design; the pictures and the verdict are named in PROGRESS.md.
- [ ] G2 holds; every symbol has a spoken label, and no state is told by colour alone.
- [ ] Pause, schedule, lock, preferences and quit are still reachable.

### Phase 5: Jump and check in the app

**Scope:** The way chosen in Phase 1 behind each row; a menu entry that runs `tavs board check` and shows its
answer.

**Acceptance criteria:**
- [ ] The script builder refuses every TTY text that is not `/dev/ttys<digits>`.
- [ ] A failed jump says why in the row and changes nothing.
- [ ] The person tried the cases of Phase 1 from an isolated test build with hand-written records.
- [ ] While `tavs board check` does not exist yet, the entry is hidden.

### Phase 6: Install and acceptance (needs the person's yes)

The order matters:

1. Merge `main` into the branch. Independent reviews by `claude-reviewer` and `codex-reviewer`; findings
   checked before any fix.
2. Keep the present app under `/Volumes/external/agent-data/retained/tavs/` and write the way back into
   `docs/reference/macos-menubar-app.md`.
3. Merge with `--no-ff` and keep the branch.
4. Run `tavs sync`. **Stop** unless every plugin copy and `~/.tavs/shell-helper` contain the switch, and a
   hook in a scratch session still picks `portable_helper.py`.
5. Only then install the app. Note before and after: the helper the hooks use, all live titles, render
   time-outs per hour.
6. Try the way back once, then install again.
7. The person works with it for a day; G1, G3 and G4 are measured.

**Acceptance criteria:**
- [ ] G1 to G6 hold on the installed app; every deviation is recorded.

## 7. Constraints and Boundaries

**Out of scope:** notifications, sounds, snooze, "finished, not seen", a hotkey to the next session (the
later Attention spec); priorities, dimming and focus (the paused organizer spec); steering loops
(loophub); terminals other than Ghostty for the jump (the list still shows their sessions).

**Known limits:** sessions over ssh or without a terminal do not appear. A new ad-hoc signature can make macOS
ask again for the permission to control Ghostty.

**Technical constraints:** macOS 13 and later, SwiftUI and Foundation only; the 691 existing Swift tests stay
green; a window-style menu bar extra has no public call to close it, so the jump must check that it closes.

**Where the work lives:** worktree
`/Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals/session-board`, branch
`feat/session-board`. Build output under `/Volumes/external/agent-data/builds/`.

## 8. Rejected Alternatives

| Alternative | Why rejected |
|---|---|
| Add columns to the existing Sessions window | Selecting a row there paints terminals, and its rows need three to five lines |
| A terminal board | loophub's `ls` and `watch` already list the sessions |
| Extend loophub | Another project, and only visible when opened |
| Poll `claude agents --json` | 0.4 to 0.9 s per account; three accounts every few seconds would cost a good part of a core. It serves the check on demand |
| Read claude-statusband's signal files in the app | The rules for cache, food and icons would exist twice |
| Ship the organizer together with the board | Its live acceptance is open since October |

## 9. Verification Strategy

- Model and reader: Swift tests on the shared samples with an injected clock and process table.
- View: rendered pictures from made-up sessions, compared by the person.
- Shell: Bats tests for `helper-selection.sh` through `tests/run-isolated.sh`.
- Cost: CPU time of the isolated build over ten minutes with 35 changing records.
- Live: only in Phases 1, 5 and 6, with the person.

## 10. Open Questions

- Should the board also show plain shells without an agent? Default: no.
- The paused organizer: finish it on top of the board, or retire it? Decide after a week of use.

## 11. Review Notes

**Reviewed by:** claude-reviewer, 2026-12-23, together with the sister spec.

**Changes from the review:** `tavs sync` and a check of the switch come before the install, otherwise all live
hooks would have moved to the native helper; the jump is tried first; no terminal registration at launch;
the app reads only the records; three groups that match the eyes; the switch path can be set for tests; the
app's intake prints the same fields; the check command moved to the sister chain.

**Accepted risk:** registering terminals only at the first pause or lock makes that first action slower.
