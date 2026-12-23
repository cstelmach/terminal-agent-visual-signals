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

Last Updated: 2026-12-23 | Version: 1.0 (draft)

## Read first

- This chain owns the **Swift app** (`src/macos/TAVSApp`) and `src/core/helper-selection.sh`. Titles,
  hooks and the per-session record belong to the sister chain
  [aligned-titles_2026-12-23](../aligned-titles_2026-12-23/SPEC.md). Its section 4.3 is the
  **contract** of the record this board reads, its section 4.1 the meaning of the eyes. Build against
  fixtures of that contract until the record is live.
- `/Applications/TAVS.app` is the build of 3 October 2026. Installing a new build is Phase 6 and needs
  the person's yes, because about 30 live sessions are affected.
- Never drive the real Ghostty windows or the installed app from a test.
- Evidence: `/Volumes/external/agent-data/reports/2026-12-23/tavs-board-discovery_*_1600.md`, above all
  `organizer`, `specs` and `check`. Where they differ, `check` wins.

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
| G1 | The count is right | Over one hour of real work, the count equals the sessions whose title shows a red or blue left eye, within 2 s of a change | Must |
| G2 | The list is readable | 35 sessions fit without scrolling on the person's main display, one line each, in real columns | Must |
| G3 | One click to the window | A click brings the right Ghostty window and tab to the front, also when covered, minimized or on another Space; tried live by the person | Must |
| G4 | The app is quiet | Below 1 % of a core on average with 35 sessions and the list closed; `mute.state` is written about once a minute | Must |
| G5 | Installing changes no live session | After the install, hooks still use the portable helper and every title is unchanged | Must |
| G6 | It can be undone | One documented command puts the previous app back | Must |
| G7 | A wrong state is found | A check compares the board with Claude Code's own session list and names every difference | Should |

## 3. Architecture and Design

| Component | Purpose | Location (new unless noted) |
|---|---|---|
| Record reader | Reads and checks the board records and the signal files | `Sources/TAVSApp/session-board-records.swift` |
| Board model | Joins, drops dead sessions, sorts, counts; a pure function of files, processes and time | `Sources/TAVSApp/session-board-model.swift` |
| Board view | The list and the menu bar label | `Sources/TAVSApp/session-board-view.swift` |
| Jump | Focuses the Ghostty terminal with a given TTY | `Sources/TAVSApp/session-board-jump.swift` |
| Scene | Window-style menu bar extra; the old menu items move into its footer | `TAVSApp.swift`, `MenuContent.swift` (existing) |
| Quiet scheduler | Stops the self-triggered `mute.state` loop | `Scheduler.swift`, `MuteState.swift` (existing) |
| Organizer switch | One file turns the native helper and the organizer on | `src/core/helper-selection.sh`, `MenuContent.swift` (existing) |

```mermaid
graph LR
  R[Board records, one per session] --> M[Board model]
  S[statusband signal files] --> M
  P[Process table] --> M
  M --> C[Count in the menu bar]
  M --> L[List]
  L -->|tty| J[Ghostty focus]
```

The board is a **reader**. It paints no terminal, writes no record, and selecting a row has no side
effect. The existing Sessions window previews a colour on selection; the board must not share that code.

Watching: one vnode watch per folder (records, signals) with a short debounce, plus a one-minute tick
for ages and dead processes. No process is started while the list is closed.

## 4. Contracts

### 4.1 Input

- Board records: aligned-titles SPEC, section 4.3. Refuse a record whose `v` is not 1, whose session id
  does not match its file name, or whose file is a link or writable by others.
- Signal file `~/.cache/claude-statusband/signal/<session id>.env`: `expires`, `ttl`, `tokens`, `keep`,
  `keep_text`. Optional; without it the cache and usage columns stay empty.
- A session is alive when its process exists, has the recorded start time, and still owns the TTY.

### 4.2 Groups and order

| Group | Records with | Order inside |
|---|---|---|
| Needs you | `waits` is `permission`, `question`, `error`, `checkpoint` or `questions` | longest waiting first |
| Working | `state` is `processing`, `subagent`, `compacting` or `tool_error`, or `waits` is `auto` | by project, then start |
| Finished | `state` is `complete` | newest first |
| Idle | everything else | by project, then start |

The count in the menu bar is the size of "Needs you". At 0 only the TAVS symbol shows.

### 4.3 Columns

Eyes, cache, project, worktree mark, name, usage, subagents, time in this state, id. Same symbols and
texts as in the title, so nothing has to be learned twice.

### 4.4 The organizer switch

`~/.tavs/organizer.enabled` (existence only). Without it, hooks do not probe or use the app's native
helper, and the app hides the Sessions window and the focus commands. "Restore Visibility" stays
visible in both cases, because it is the way back from any restriction.

### 4.5 Jump

Match the terminal by its `tty` in Ghostty's AppleScript and call `focus`. The TTY enters the script
only after it matched `/dev/ttys<digits>`. No TTY match means a visible line that says so. loophub does
this in `~/.acms/mods/global_loophub/current/loophub/hooks/core/window-focus.ts` (read-only reference).

## 5. Decisions and Rationale

"Person" marks a choice made in the Q&A of 2026-12-23, "lead" one made by the lead session.

| # | Decision | By | Why |
|---|---|---|---|
| D01 | The board lives in the menu bar app | Person | Visible from everywhere; loophub already offers a terminal list |
| D02 | Unfinished focus features and the native writer stay off at first | Person | The new build must not change how 30 sessions paint |
| D03 | Data comes from TAVS's own records | Lead | Same source as the title; no undocumented Claude Code file; costs no process |
| D04 | `claude agents --json` serves only the check on demand | Lead | It takes 0.4 to 0.9 s per account, too much to poll, but it is an independent witness |
| D05 | One switch file for native helper and organizer | Lead | The shell can test it without starting a process |
| D06 | A finished turn is not "needs you" | Lead | With 30 sessions the count would never be 0. "Finished, not seen" is the Attention spec's topic |
| D07 | The look is chosen in rounds of rendered pictures | Lead | The person decides by eye, as with the title layout |
| D08 | The jump matches by TTY only | Lead | The organizer's Go To failed twice; loophub uses this shorter way. Whether it copes with covered windows is Phase 4's live test |

## 6. Implementation Phases

### Phase 1: A quiet app and the switch

**Scope:** Fix the `mute.state` loop; add the organizer switch.

**Acceptance criteria:**
- [ ] A test with a watcher that fires on every write shows that one outside change leads to one write.
- [ ] `WRITTEN_EPOCH` is never older than 120 s (the shell then treats the app as dead).
- [ ] Without the switch file, `helper-selection.sh` picks the portable helper and never starts the
      app, even when the app reports every capability. With the file it behaves as today.
- [ ] `tavs lock now`, `unlock` and `lock status` work with the new build without the switch.
- [ ] `docs/todo/tPC17_20261214_stop-tavsapp-…` is closed with its measured result.

### Phase 2: The model

**Scope:** Record reader, join, liveness, groups, order and count, on fixtures of the contract.

**Acceptance criteria:**
- [ ] One test per group and per refusal rule of 4.1; a reused process id does not revive a session.
- [ ] A change of one record updates only that session, within 1 s in the test.
- [ ] 100 records are read and sorted in under 20 ms.

### Phase 3: The view

**Scope:** Menu bar label and list. Render at least three distinct designs as pictures from the same
fixture of 35 sessions, dark and light, and ask the person to pick; then refine.

**Acceptance criteria:**
- [ ] The person has picked a design; the pictures and the verdict are named in PROGRESS.md.
- [ ] G2 holds for the fixture; every symbol has a spoken label, and no state is told by colour alone.
- [ ] Pause, schedule, lock, preferences and quit are still reachable.

### Phase 4: The jump

**Acceptance criteria:**
- [ ] The script builder refuses every TTY text that is not `/dev/ttys<digits>`.
- [ ] A failed jump says why in the list and changes nothing.
- [ ] The person tried a covered, a minimized and an other-Space window from an isolated test build,
      each with a second tab.

### Phase 5: The check

**Scope:** `tavs board check` and a menu entry: compare the records with `claude agents --json` of every
account folder and list the differences (session, TAVS state, Claude Code status).

**Acceptance criteria:**
- [ ] A fixture with a session that is idle for Claude Code and `processing` for TAVS is reported.
- [ ] Without a `claude` command the check says so and exits non-zero.

### Phase 6: Install and acceptance (needs the person's yes)

Depends on the landing of aligned-titles, because the live records come from there.

1. Independent reviews by `claude-reviewer` and `codex-reviewer`; findings checked before any fix.
2. Keep the present app under `/Volumes/external/agent-data/retained/tavs/` and write the way back
   into `docs/reference/macos-menubar-app.md`; try it once.
3. Merge with `--no-ff`, keep the branch, install. Before and after: which helper the hooks use, and
   all live titles.
4. The person works with it for a day; G1, G3 and G4 are measured.

**Acceptance criteria:**
- [ ] G1 to G6 hold on the installed app; every deviation is recorded.

## 7. Constraints and Boundaries

**Out of scope:** notifications, sounds, snooze, "finished, not seen", a hotkey to the next session (the
later Attention spec); priorities, dimming and focus (the paused organizer spec); steering loops
(loophub); terminals other than Ghostty for the jump (the list still shows their sessions).

**Technical constraints:** macOS 13 and later, SwiftUI and Foundation only; 691 existing Swift tests
stay green; a new ad-hoc signature can make macOS ask again for the permission to control Ghostty; a
window-style menu bar extra has no public call to close it, so the jump must check that it closes.

**Where the work lives:** worktree
`/Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals/session-board`, branch
`feat/session-board`. Build output under `/Volumes/external/agent-data/builds/`.

## 8. Rejected Alternatives

| Alternative | Why rejected |
|---|---|
| Add columns to the existing Sessions window | Selecting a row there paints terminals, and its rows need three to five lines |
| A terminal board `tavs board` | loophub's `ls` and `watch` already list the sessions |
| Extend loophub | Another project, and only visible when opened |
| Poll `claude agents --json` | Three accounts every few seconds would cost a good part of a core |
| Ship the organizer together with the board | Its live acceptance is open since October |

## 9. Verification Strategy

- Model and reader: Swift tests on fixture folders with an injected clock and process table.
- View: rendered pictures from fixtures, compared by the person.
- Shell: Bats tests for `helper-selection.sh` through `tests/run-isolated.sh`.
- Cost: CPU time of the isolated build over ten minutes with 35 changing fixture records.
- Live: only in Phases 4 and 6, with the person.

## 10. Open Questions

- Should the board also show plain shells without an agent? Default: no.
- The paused organizer: finish it on top of the board, or retire it? Decide after a week of use.
