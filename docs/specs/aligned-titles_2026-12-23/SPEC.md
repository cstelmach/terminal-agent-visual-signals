---
type: spec
spec-id: aligned-titles_2026-12-23
title: Aligned titles
status: in-progress
phase: 9
created: 2026-12-23
updated: 2026-12-28
author: Claude (Opus 5.6), decided with Christian Stelmach
---

# Aligned titles: Specification

Last Updated: 2026-12-28 | Version: 1.8 (D19 and D20: the person's own layout, and Phase 9)

## Read first

- **Ownership.** This chain owns the shell and Python side of TAVS: hooks, titles, the per-terminal
  record and `tavs board check`. The menu bar app belongs to the sister chain
  [session-board_2026-12-23](../session-board_2026-12-23/SPEC.md), which also owns `src/macos/`,
  `src/core/helper-selection.sh` and `tests/run-isolated.sh`. Both chains touch `docs/ROADMAP.md`,
  `docs/API_REFERENCE.md` and `docs/BUG_REFERENCE.md`: titles merge first, then the board chain merges
  `main` into its branch.
- **Base.** `main` after the merges of `fix/true-states`, `docs/board-specs` and the repairs (test harness,
  organizer switch in `helper-selection.sh`). Stop when `hooks/hooks.json` has no `StopFailure` route or
  `helper-selection.sh` does not name `TAVS_ORGANIZER_SWITCH`.
- **Order.** This chain runs first. The board chain starts after the interim landing at the end of Phase 4.
- **Live sessions.** About 30 sessions run the synced plugin copies. Before Phase 8 nothing here runs
  `tavs sync` or edits `~/.tavs/user.conf` or the Ghostty config, and Phase 8 needs the person's yes.
- **Public repository.** No real project names, session ids, names or private paths in committed files.
  `docs/specs/` is git-ignored: commit PLAN.md and PROGRESS.md with `git add -f`.
- **Evidence.** `/Volumes/external/agent-data/reports/2026-12-23/tavs-board-discovery_*_1600.md` (where
  they differ, `check` wins) and `tavs-board-specs_review-claude_1725.md` beside them.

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

**Name:** Aligned titles

**Summary:** One title layout for every state, in which each part has a fixed place, so that 30
session titles stacked in Ghostty's Window menu read like a table. The two eyes of the face carry the
meaning: the left eye is the state, the right eye is what the session waits for.

**Core purpose:** At one glance down the list, the person sees which sessions need them and which
project each session belongs to.

**Today** (the shape of the live titles on 2026-12-23, with made-up names):

```
🇲🇨→🇳🇴 Ǝ[🟧 🟧]E ❄️ «🍟186702» 1a2b3c4d …/web-shop/checkout-fix
🔔 🇨🇻 Ǝ[🟧 🟧]E ❄️ «🍫381422» 5e6f7a8b …/apps/api-server
```

**Target** (columns; the real padding uses special spaces and lines up in the menu font, not here):

```
Ǝ[🟥 💬]E ❄️    api-server                   🍫381k      5e6f7a8b
Ǝ[🟦 🔖]E ❄️    web-shop        ⎇ checkout-fix  🍟187k      1a2b3c4d
Ǝ[🟧 🟧]E 🔋56m  data-pipeline                🍩196k  +2  9c0d1e2f
```

Picture from real sessions in the menu font, block A (checkpoints still white there; kept outside
this public repository):
`/Volumes/external/agent-data/scratch/tavs/board-discovery/1600/parent/title-options.png`

## 2. Goals and Success Criteria

| # | Goal | Success criterion | Priority |
|---|---|---|---|
| G1 | Columns line up in the macOS Window menu | In the 13 pt menu font, over 3,605 titles made from the name list below: project column at most 1 pt apart, usage 5 pt, id 5.5 pt | Must |
| G2 | The eyes tell the truth | Every row of 4.1 and every case of 4.5 has a test through the real adapter | Must |
| G3 | The project shows in every tab | In the 11 pt tab font the project ends within 220 pt and the worktree mark within 235 pt | Must |
| G4 | Titles always arrive | No composed title exceeds 255 bytes (Ghostty ignores a longer one whole) | Must |
| G5 | Nobody else's title changes | With a format without `{TOKEN:N}` and an eye mode other than `waits`, titles stay byte for byte the same, apart from the dialog repair (Phase 2) and the quote repair (Phase 3) | Must |
| G6 | No slower hooks | Per whole hook, median of 50 runs: at most 10 ms more. A hook that changes no field of the record starts no process for it, one that does starts at most one | Must |
| G7 | The board can trust the record | The record carries the state of the newest accepted hook. The title follows, late at most when a render times out | Must |
| G8 | Who needs you stands on top | In a sorted list with one title per row of 4.1, no row that needs nobody stands above a row that needs the person | Must |

Name list for G1 and G3 (721 real folder names, never to be committed):
`/Volumes/external/agent-data/scratch/tavs/board-discovery/1600/check/names.txt`.

## 3. Architecture and Design

| Component | Purpose | Location |
|---|---|---|
| Intake | Passes the new hook fields of 4.4 on | `src/core/portable_metadata.py`, `portable_helper.py` (its `order` tuple decides what is printed), `organizer-state.sh` |
| Session facts | Project, worktree, name and usage texts, steady between prompts | new `src/core/session-facts.sh`; reuses `_detect_worktree` of `dir-icon.sh` |
| Dialogs | The set of open dialogs of a terminal (4.5) | `src/core/session-state.sh`, `trigger.sh` |
| Eyes | Left eye from the state, right eye from what is waited for | `src/core/face-selection.sh`, `cache-signal.sh` |
| Record | One small file per terminal, also the store of the session facts | new `src/core/board-record.sh` |
| Columns | Width table, padding, cutting; pure functions, no process start | new `src/core/title-columns.sh` |
| Composer | Reads `{TOKEN:N}` and places each token at its column | `src/core/title-management.sh` (`compose_title`) |
| Check | Compares records with Claude Code's own list | new `src/cli/cmd-board.sh` |
| Preset `board` | The layout as one setting | `src/core/theme-config-loader.sh`, `src/cli/aliases.sh`, wizard |
| Width measurement | Rebuilds and checks the width table on macOS | new `scripts/measure-title-widths.swift` |

```mermaid
graph LR
  H[Hook JSON] --> I[Intake] --> F[Session facts]
  S[statusband signal file] --> E[Eyes, cache text]
  D[Open dialogs] --> E
  F --> C[compose_title]
  E --> C
  W[Width table] --> C
  C --> T[Render through the helper]
  T -->|accepted, muted or timed out| R[Record]
  R --> A[Menu bar board, sister chain]
  R --> K[tavs board check]
```

Facts the design rests on (measured or read in source, see the reports):

- Only the Window menu and the Dock menu stack titles as rows. Both sort by title and re-sort at
  every change. The order is: other text and white symbols, then 🟥 🟦 🟧 🟨 🟩 🟪 🟫.
- Digits are proportional in the menu font, so figure spaces alone cannot align. Padding made of
  U+2003, U+2002, U+2004, U+2005, U+2006, U+2009 and U+200A hits a target within 0.42 pt, and these
  spaces survive the title clean-up, `sanitize_for_terminal` and the managed writer.
- Every emoji is 19.00 pt wide in the menu font. A Bash 3.2 prototype pads a name in 0.26 ms:
  `/Volumes/external/agent-data/scratch/tavs/board-discovery/1600/layout/slot_test.sh`.
- `set_tavs_title` composes **before** the helper decides whether the hook is still the newest one
  (result 3 = stale, about 2,000 times a day). Whatever is written before that answer can be wrong.
- After the idle steps (60 s green, 180 s purple) the worker writes the state `reset`, which is also
  the state of a new session.

## 4. Contracts

### 4.1 The eyes (mode `waits`)

| Situation | Left | Right | `state` / `waits` in the record | Needs the person |
|---|---|---|---|---|
| Question dialog open | 🟥 | 💬 | `question` / `question` | yes |
| Permission prompt open | 🟥 | 🟥 | `permission` / `permission` | yes |
| Turn ended by an API error | 🟥 | ⚠️ | `error` / `error` | yes |
| Checkpoint waits | 🟦 | 🔖 | any resting state / `checkpoint` | yes |
| Checkpoint with open questions | 🟦 | ❔ | any resting state / `questions` | yes |
| Checkpoint carried on by automation | 🟧 | ⏩ | any resting state / `auto` | no |
| Working | 🟧 | 🟧 | `processing` | no |
| Compacting | 🟧 | 🔄 | `compacting` | no |
| Tool error, 1.5 s | as before it | as before it | `tool_error` | no |
| Subagents running | 🟨 | 🟨 | `subagent` | no |
| Turn over, background work still runs | 🟨 | ⏳ | `background` | no |
| Work complete (final checkpoint) | 🟩 | 🌟 | any resting state / `final` | no |
| Turn finished, also by Esc | 🟩 | 🟩 | `complete` | no |
| Resting | 🟪 | 🟪 | `idle`, or `reset` once the session had a prompt | no |
| New: no prompt since its start or resume | 🟫 | 🟫 | `reset` | no |
| Session ended | 🟫 | — | no record | no |

Rules:

1. **First match wins:** ended, open dialog, working (processing, compacting, tool error, subagents),
   error, checkpoint, background work, finished, resting, new.
2. `waits` is empty while a turn runs. A checkpoint counts only while no turn runs, and after a turn
   only once the signal file's `written` (milliseconds) is later than the turn's end, or 15 s after it:
   until then the file can still hold the checkpoint from before the turn.
3. `error` stays until the next prompt or the session's end. It does not fade, and the idle
   notification does not replace it. Its tint is the question dialog's calm red. The observation record
   keeps the name `complete` for it, because the helpers refuse unknown states.
4. A `SessionStart` with source `compact` keeps the state it finds.
5. The other eye modes keep their pictures. They show `error` with the face of `complete`.
6. A failed tool call never changes the title: the session goes on working. Only the window flashes, as today.
7. `background` comes from the `background_tasks` of the `Stop` input (4.4). It does not fade, and the idle
   notification does not replace it. It ends with the next prompt or wake-up, which fires a hook. A session
   whose only running tasks are of type `shell` falls back to "finished" 30 minutes after the turn's end:
   a development server never ends. The observation record keeps the name `complete` for it.
8. Icons stay the existing settings (`TAVS_CHECKPOINT_ICON_*`). In mode `waits`, `{CHECKPOINT}` is
   empty, because the eye already shows it.

### 4.2 The layout (preset `board`)

```
{FACE:67} {CACHE:47} {PROJECT:132} {WORKTREE:13} {NAME:84} {USAGE:51} {AGENTS:17} {SESSION_ID}
```

- `{TOKEN:N}`: the token takes N points of the 13 pt macOS menu font. Shorter text is padded, longer
  text is cut in the middle with `…` (two thirds from the start, one third from the end). Each
  column's target counts from the start of the title, so rounding does not add up. A token that cannot
  be cut (an emoji text) pushes the rest and breaks nothing. A cut never splits a character.
- `{PROJECT}`: the repository's folder name, in a linked worktree the **main** repository's; a submodule
  is its own project; a bare repository loses its `.git`; outside a repository the folder's own name; `~`
  for the home folder. Taken at the session's start and at each prompt. A `cd` during a turn never
  changes it, and a prompt sent from outside any repository keeps the last repository.
- `{WORKTREE}`: `⎇` in a linked worktree (its `--git-dir` differs from `--git-common-dir`, and it is no
  submodule), else empty.
- `{NAME}`: in a worktree its folder name; else the part of the session's own name after the last
  ` · ` (`phase 4b`), or the start of the name when it has no ` · `; else empty.
- `{USAGE}`: food icon and context tokens in thousands (`🍫381k`); empty without data.
- Over 255 bytes, parts drop from the right: agents, usage, then the name; the id stays.

### 4.3 The record

`$HOME/.cache/tavs/board/ttysNNN.env`, one file per terminal, as the title. Folder 0700, file 0600,
`key=value` lines, written whole by a rename. The value is everything after the first `=`; line breaks
and control characters become a space. Every key is always written, empty when unknown. Times are unix
seconds unless noted.

| Key | Value |
|---|---|
| `v` | `1`; raised by a change that breaks readers. Readers ignore unknown keys |
| `at` | the hook's delivery time in milliseconds. Under the state table's lock, a writer with an older `at` does not write |
| `tty`, `agent` | `/dev/ttysNNN`; `claude`, `codex`, `gemini` or `opencode` |
| `session` | session id, empty for agents that give none |
| `pid`, `started` | the agent process and its start time |
| `state`, `waits` | see 4.1 |
| `since` | start of `waits` if it is not empty, else of `state`. `complete`, `idle` and `reset` count as one state |
| `eyes`, `cache`, `usage` | the texts as shown: `🟥 💬`, `🔋56m`, `🍫381k` |
| `project`, `worktree`, `name` | the texts of 4.2 before cutting, at most 256 bytes each |
| `cwd` | the hook's folder |
| `agents` | number of running subagents |
| `prompted` | `1` once the session had a prompt since its start or resume, else `0` |
| `written` | time of writing |

- One function writes it, **after** the helper has answered: accepted, muted or timed out, but never for
  a stale hook. It does not depend on the title settings.
- The idle worker writes it when it changes a state, an eye or the cache minutes.
- The session's end removes the file only if it still names that session, or without a session id that
  process. A late end after a `/clear` then cannot delete the next session's record.
- Codex, Gemini and OpenCode records hold what their hooks report today.
- Sample files, shared by both chains and changed only together:
  [`tests/fixtures/board-records/`](../../../tests/fixtures/board-records/).

### 4.4 New hook fields from the intake

| Variable | From | Limit |
|---|---|---|
| `TAVS_SESSION_TITLE` | `session_title` | 256 bytes |
| `TAVS_HOOK_AGENT_ID` | `agent_id`, empty for the main agent | 128 bytes |
| `TAVS_HOOK_TOOL` | `tool_name` | 128 bytes |
| `TAVS_HOOK_CALL` | checksum of `tool_input` (keys sorted) of a permission prompt and a tool's result; empty for `AskUserQuestion` and `ExitPlanMode` | 8 characters |
| `TAVS_HOOK_SOURCE` | `source` of `SessionStart` | 32 bytes |
| `TAVS_HOOK_BACKGROUND` | `background_tasks` of `Stop`: `none`, `shell` (only shells) or `work` (any other type) | one word |
| `TAVS_AGENT_PID`, `TAVS_AGENT_STARTED`, `TAVS_DELIVERED_MS` | the context the helper already builds | numbers |

Unlike the older fields, a bad value here only empties its own field. The board chain makes the app's
own intake print the same fields.

### 4.5 Open dialogs

A terminal has a set of open dialogs, each a pair of `agent_id` and `tool_name` with the mark of its call
(`TAVS_HOOK_CALL`). Where a dialog or a result has no mark, the pair alone decides. A question comes back with its
answers and a plan with an empty input, so these two never have one.

| Event | Effect |
|---|---|
| `PermissionRequest` | adds its pair |
| `PostToolUse`, `PostToolUseFailure` with the same pair and mark | removes it |
| `PostToolBatch` | removes that agent's pairs: it comes when all calls of a message are answered, also after a "No" |
| `SubagentStop` | removes that agent's pairs |
| `Stop`, `StopFailure`, `Interrupt` of the main agent | removes the main agent's pairs |
| New prompt, session's end | removes all |
| `permission_prompt` notification | changes nothing in the set |

While the set is not empty, any other hook updates its counters and leaves **before** the observation
is published, so that the dialog keeps its colour, its title and its timer. The newest pair decides
which dialog is shown.

## 5. Decisions and Rationale

"Person" marks a choice made in the Q&A of 2026-12-23, "lead" one made by the lead session.

| # | Decision | By | Why |
|---|---|---|---|
| D01 | Layout A: face, battery, project, worktree mark, name, usage, agents, id | Person | Their own order: the folder early, "the chocolate before the IDs" |
| D02 | The right eye shows what is waited for | Person | Needs no extra width; a separate icon column was cut off in 4 of 10 real tabs |
| D03 | Waiting checkpoints are blue | Person | Sorts directly below red and matches the existing window tint |
| D04 | Compacting is orange with 🔄, an automatic carry orange with ⏩ | Person | They need nobody. Red and blue together are the person's to-do list |
| D05 | Name column: worktree, else phase or name | Person | Tells sessions of one project apart by meaning |
| D06 | Country flags leave this layout; `{DIR_ICON}` stays available | Person | One mark says worktree or not |
| D07 | New and ended sessions are brown, resting ones stay purple | Person | White sorts above red; brown sorts last |
| D08 | Alignment as a general `{TOKEN:N}` syntax | Lead | Any format can use it, and old formats stay untouched |
| D09 | Width table for the macOS 13 pt menu font | Lead | Only menus stack titles. Tabs and title bars need the order, not the columns |
| D10 | TAVS writes its own record, one per terminal | Lead | Board and tab share one source; the next session on a terminal replaces the last; agents without a session id fit too |
| D11 | The record carries the shown texts | Lead | The app needs no second reader and no copy of the rules for cache, food and icons |
| D12 | Ghostty's `title` bell feature goes away when the titles land | Person | The 🔔 prefix shifts rows by 22.6 pt and splits the list; the eyes now say who waits |
| D13 | `CLAUDE_CODE_DISABLE_TERMINAL_TITLE` stays `0` | Person (2026-12-19) | Kept unless Phase 1 shows that it breaks the layout; then ask |
| D14 | The preset is opt-in for other users | Lead | The public default belongs to the later release spec |
| D15 | A tool error does not show in the title | Person | Too short to read, and the row would jump in the sorted list |
| D16 | Background work after a turn is yellow with ⏳ | Person; the 30 minutes for shells by the lead | Yellow already means helpers at work; green then only means finished |
| D17 | Waiting time shows only on the board | Person | Every title change makes the window list sort again |
| D18 | Parallel calls of one tool are told apart by their input (Phase 7) | Person (2026-12-28) | A permission prompt was hidden for 20 minutes, because the other calls' results closed it |
| D19 | Their own titles show neither the usage nor the session id, and no flags; the freed space goes to the name | Person (2026-12-28, after seeing it live) | The functions stay: it is their own format in `~/.tavs/user.conf` (`{FACE:67} {CACHE:47} {PROJECT:132} {WORKTREE:13} {NAME:200} {AGENTS}`, eyes `waits`). The preset `board` keeps both |
| D20 | A prompt that a parallel result overtakes is repaired in a round of its own, before the board | Person (2026-12-28) | On a busy Mac it shows as "working" for about six seconds |

## 6. Implementation Phases

### Phase 1: Facts and intake

**Scope:** Settle four open facts, then add the fields of 4.4, and `Interrupt` and `StopFailure` to the
event lists of `portable_metadata.py` and `portable_records.py` (today both arrive as an unknown event).

1. Watch the title of a busy session for one whole turn (read-only, Ghostty's AppleScript). Does Claude
   Code's own title cover TAVS's? The repo docs say so (2.1.352); 18 samples on 2026-12-23 saw none.
2. Measure why renders time out: 3,759 in 24 h, about 30 % of the end-of-turn renders. Where do the
   100 ms go (process start, lock, write)?
3. With a logging hook in a scratch session: does `StopFailure` fire for a failing subagent, and with an
   `agent_id`? Does `/branch` fire a `SessionEnd`? What does `background_tasks` hold for a shell, a subagent
   and a workflow, and which hook fires when each of them ends?
4. Busy sessions that are shown as resting: mostly answered on 2026-12-24. All four looked at had ended their turn and
   still ran a background command; Claude Code reports that as `busy`, and 4.1's row "background work" will show it.
   Left to check: does a turn that starts without a prompt (a background task ends, a scheduled wake-up) fire any hook
   before its first tool result?

**Acceptance criteria:**
- [ ] The four facts are in PROGRESS.md with numbers or payload shapes. If Claude Code covers the
      title, the checkpoint asks the person with the options.
- [ ] Each field of 4.4 reaches the core; a missing, oversized or control-character value ends as empty,
      and all other fields still arrive.

### Phase 2: Dialogs and true eyes

**Scope:** 4.5, then eye mode `TAVS_COMPACT_CONTEXT_EYE="waits"` with all rows and rules of 4.1. If Phase 1
showed `StopFailure` for subagents, one with an `agent_id` changes nothing.

**Acceptance criteria:**
- [ ] One test per row and per rule of 4.1, and one per event of 4.5, through the real adapter.
- [ ] A background subagent's tool call, tool error, start and stop (also the first of two) leave
      `🟥 💬` in place, colour and title; answering the dialog removes it.
- [ ] A subagent's permission prompt, approved, returns to the working state; denied, it does not stay red
      after that subagent's stop.
- [ ] A `Stop` with a running workflow shows 🟨 ⏳ until the wake-up; one with only a shell turns green after
      30 minutes; one with an empty list turns green at once.
- [ ] A tool error leaves the title untouched; the window still flashes.
- [ ] G8 holds in a test that sorts one title per row the way macOS does.
- [ ] In the modes `mirror`, `true` and `false` titles are unchanged (G5).

### Phase 3: Session facts

**Scope:** The texts for project, worktree, name and usage as functions, kept steady; the quote repair of
`title-state-persistence.sh` (it escapes on save and never unescapes on load).

**Acceptance criteria:**
- [ ] A `cd` into a temporary folder during a turn changes neither project nor name.
- [ ] Two worktrees of one repository give the same project and different names; a submodule and a bare
      repository follow 4.2.
- [ ] A `/rename` shows at the next prompt.
- [ ] A user title with a quote or a backslash survives ten save and load rounds unchanged.

### Phase 4: The record and the check

**Scope:** 4.3 and `tavs board check`: compare the records with `claude agents --json` of every account
folder that has a TAVS plugin copy, and list the differences.

| Claude Code status | matches `state` |
|---|---|
| `busy` | `processing`, `subagent`, `compacting`, `tool_error`, `background` |
| `waiting` | `permission`, `question` |
| `idle`, `shell` | the rest, and `background` |

A session whose only running tasks are shells stays `busy` for Claude Code after 4.1 rule 7 has turned it to finished. The
record alone cannot tell, so the check lists `busy` against a resting state separately, as "perhaps a background
command", and counts it as no difference.

A difference counts only when two looks 30 s apart both show it.

**Acceptance criteria:**
- [ ] The written files equal the shared fixtures, field by field, for a scripted session.
- [ ] Two hooks of which the older one finishes last leave the newer state. A stale hook writes nothing.
- [ ] `/clear` with both orders of its two hooks, a branch, and the same session in two terminals leave
      exactly one right record per terminal.
- [ ] The check reports a session that is idle for Claude Code and `processing` for TAVS; without a
      `claude` command it says so and exits non-zero.
- [ ] G6 is measured and holds.

**Interim landing** (needs the person's yes): reviews, merge, `tavs sync`. The titles look as before, because the
preset is not set yet; the dialog repair and the records go live. Then the board chain starts.

### Phase 5: Columns

**Scope:** `title-columns.sh`, the `{TOKEN:N}` syntax, the new tokens, the byte limit, the measuring script.

**Acceptance criteria:**
- [ ] G1, G3 and G4 pass with a Swift check that measures the composed titles in the real fonts. The
      committed test uses made-up names; the 721 real ones run locally.
- [ ] Names with an umlaut in both Unicode forms and with an emoji are cut and padded without damage, in
      a UTF-8 and in a C locale.
- [ ] `scripts/measure-title-widths.swift --check` fails when the table no longer fits the menu font.
- [ ] Without a signal file the idle worker's time-out (450 s) leaves the resting title in the same
      layout instead of the bare path.

### Phase 6: Reliable delivery

**Scope:** Act on Phase 1's measurement, so that the end of a turn reaches the terminal under load. Also: a
record folder with a `bound-intent.json` but no `target.json` blocks its TTY for good today ("Unbound visual
intent", error `os-22`; four TTYs on 2026-12-23). The likely cause is macOS cleaning old files in `/tmp`.

**Acceptance criteria:**
- [ ] With 12 parallel hooks in an isolated run, no end-of-turn render is lost: a timed-out one is
      repeated until it is delivered or a newer hook owns the terminal.
- [ ] A stale render is never delivered late (the existing ordering tests stay green).
- [ ] A TTY with an orphaned record paints again at its next hook.

### Phase 7: Preset, tools and docs

**Scope:** `tavs set title-preset board`, `tavs status` preview, wizard entry, docs.

**Acceptance criteria:**
- [ ] The preset sets format and eye mode together; `tavs set title-preset none` brings the own format back.
- [ ] `docs/reference/dynamic-titles.md`, `API_REFERENCE.md`, `BUG_REFERENCE.md` and the user.conf template
      describe the syntax, the tokens, the eyes and the record. The TaskNote
      `docs/todo/tPC17_20261219_show-the-sessions-own-name-in-the-title.md` is closed by `{NAME}`.

### Phase 8: Landing (needs the person's yes)

1. Independent reviews by `claude-reviewer` and `codex-reviewer`; findings checked before any fix.
2. Note the commit that is synced now. Merge with `--no-ff`, keep the branch, run `tavs sync`.
3. Back up `~/.tavs/user.conf` and set the preset. The old `TAVS_TITLE_FORMAT` line stays.
4. Take `title` out of `bell-features` in `~/.config/ghostty/config:147`; the rest of the line stays. The
   person reloads the config (Cmd+Shift+,). Never restart Ghostty: that ends every session.
5. The person looks at the live Window menu and confirms.

**Way back:** `tavs set title-preset none`, then `tavs sync` from the commit noted in step 2.

**Acceptance criteria** (sessions that had a prompt after the sync; for `error` and Esc only sessions
started or reloaded after it, because running sessions keep their old hook routes):
- [ ] The titles read from the real Window menu meet G1.
- [ ] After one hour `tavs board check` names no difference.
- [ ] The way back was tried once.

### Phase 9: The overtaken prompt (D20, added on 2026-12-28)

**Scope:** A prompt whose colour was refused as outdated, because a parallel result overtook its hook, is shown by the next hook. The steps stand in PLAN.md.

**Acceptance criteria:**
- [ ] The next hook shows and rings such a prompt; a prompt that the overtaking hook shows itself is painted and rung once.
- [ ] An answer takes the red away also after a turn's end with background subagents.
- [ ] One independent review and a full run are good; then merge and `tavs sync` (the person's yes of 2026-12-28 covers both).

## 7. Constraints and Boundaries

**Out of scope:** the menu bar app; "finished but not seen yet", waiting time and notifications (the later
Attention spec); Codex and Gemini hooks beyond what
exists; the default title of other users.

**Known limits:** no hook reports that a permission was granted, so a long approved command stays red until
it ends. A tool that changes its input before it runs closes its dialog only with `PostToolBatch`. MCP forms show as
working. A usage limit after which Claude Code continues by itself still shows as an error that needs the
person. Terminals over ssh or inside tmux get a title but no useful record.

**Technical constraints:** `/bin/bash` 3.2 and zsh; hooks stay asynchronous; TAVS never depends on
claude-statusband (without its file the cache slot is empty); new `.py` files must be added to
`_tavs_copy_ordinary_helper_files`; tests only through `tests/run-isolated.sh`, which needs
`TAVS_TEST_HELPER_BIN` (a debug build: `swift build --package-path src/macos/TAVSApp --scratch-path
/Volumes/external/agent-data/builds/terminal-agent-visual-signals/swift-debug/<run>`).

**Where the work lives:** worktree
`/Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals/aligned-titles`, branch
`feat/aligned-titles`.

## 8. Rejected Alternatives

| Alternative | Why rejected |
|---|---|
| Reorder only, no alignment | The project column still drifts by 50 pt |
| Monospace title font in Ghostty | Changes tabs and title bars only, not the menus; the padding then drifts by 25 pt |
| A separate icon column for what is waited for | Cut off in 4 of 10 real tabs |
| Battery as an icon only, minutes at the end | Hides the minutes the person looks for first |
| A record per session id | A branch or a `/clear` leaves a dead session on the board, and agents without an id get none |
| The state table `/tmp/tavs/state` as the board's source | Written before the staleness check, and cleaned by macOS |
| Reading `~/.claude*/sessions/<pid>.json` | Undocumented format, Claude Code only |
| One square instead of the face | Offered as option B; the person chose the face |

## 9. Verification Strategy

- **Tests first**, one per behaviour, through the real adapter where a hook is involved.
- **Measured widths:** the Swift check opens no window. It measures composed titles with CoreText in the
  menu, title bar and tab fonts.
- **Live check:** `tavs board check`, read-only.
- The full suites run once per phase, one part after another: they depend on timing and fail when the Mac
  is overloaded (seen on 2026-12-23 at a load of 80 and more). A failure counts as unrelated only after it
  also failed on `main`, run alone.

## 10. Open Questions

- If Phase 1 shows that Claude Code covers the title during turns: set the variable to `1`, or accept
  that working sessions show Claude's own title? The person decides with the measurement in hand.

## 11. Review Notes

**Reviewed by:** claude-reviewer, 2026-12-23 (4 critical, 17 important, 8 minor findings; 5.6 of 10).

**Changes from the review:** the record is keyed by terminal and written after the staleness check; it
carries the shown texts; resting, new and ended sessions no longer sort above red; rules for several
situations at once, the life of `error`, and several dialogs; base branch and ignored files named;
limits G1 and G3 set to measured values; `tavs board check` moved here; Phase 3 split; a way back.

**Not adopted:** nothing. The reviewer's point that a stop with two or more subagents retitles an open
dialog is part of Phase 2.
