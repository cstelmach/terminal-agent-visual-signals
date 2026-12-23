---
type: spec
spec-id: aligned-titles_2026-12-23
title: Aligned titles
status: draft
phase:
created: 2026-12-23
updated: 2026-12-23
author: Claude (Opus 5.6), decided with Christian Stelmach
---

# Aligned titles: Specification

Last Updated: 2026-12-23 | Version: 1.0 (draft)

## Read first

- This chain owns the **shell and Python** side of TAVS: hooks, titles, the per-session record. The
  menu bar app (Swift) belongs to the sister chain
  [session-board_2026-12-23](../session-board_2026-12-23/SPEC.md). Do not edit files under
  `src/macos/` or `src/core/helper-selection.sh` here.
- About 30 live sessions run the synced plugin copies. Nothing in this chain runs `tavs sync`,
  edits `~/.tavs/user.conf` or the Ghostty config before Phase 7, and Phase 7 needs the person's yes.
- Evidence: `/Volumes/external/agent-data/reports/2026-12-23/tavs-board-discovery_*_1600.md`. The
  `check` report corrects the others; where they differ, it wins.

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
| G1 | Columns line up in the macOS Window menu | In the 13 pt menu font, the project column's start differs by at most 1 pt over the sample sessions and over the 721 real folder names of the check report; the usage column by at most 4 pt, the id by at most 5.5 pt | Must |
| G2 | The eyes tell the truth | Every row of the table in 4.1 has a test through the real adapter; an open dialog is never painted over by another agent's hook | Must |
| G3 | The project is readable in every tab | Everything up to the worktree mark ends within 230 pt in the 11 pt tab font | Must |
| G4 | Titles always arrive | No composed title exceeds 255 bytes (Ghostty ignores a longer one whole) | Must |
| G5 | Nobody else's title changes | With a format that uses no `{TOKEN:N}` and an eye mode other than `waits`, titles are byte for byte the same as before | Must |
| G6 | No slower hooks | Composing an aligned title starts no more processes than today's title and takes at most 5 ms more in `/bin/bash` 3.2 | Must |
| G7 | The board can trust the record | The record of 4.3 always carries the same state and wait as the title | Must |

## 3. Architecture and Design

| Component | Purpose | Location |
|---|---|---|
| Intake | Passes the hook's `session_title` and `agent_id` on | `src/core/portable_metadata.py`, `organizer-state.sh` |
| Session facts | Keeps name, project and worktree per session, steady between prompts | new `src/core/session-facts.sh` |
| Eyes | Left eye from the state, right eye from what is waited for | `src/core/face-selection.sh`, `cache-signal.sh` |
| Columns | Width table, padding, cutting; pure functions, no process start | new `src/core/title-columns.sh` |
| Composer | Reads `{TOKEN:N}` and places each token at its column | `src/core/title-management.sh` (`compose_title`) |
| Board record | One small file per session for the menu bar board | new `src/core/board-record.sh` |
| Preset `board` | The layout as one setting | `src/core/theme-config-loader.sh`, `src/cli/aliases.sh`, wizard |
| Width measurement | Rebuilds and checks the width table on macOS | new `scripts/measure-title-widths.swift` |

```mermaid
graph LR
  H[Hook JSON] --> I[Intake] --> F[Session facts]
  S[statusband signal file] --> E[Eyes]
  F --> C[compose_title]
  E --> C
  W[Width table] --> C
  C --> T[Terminal title]
  F --> R[Board record]
  E --> R
  R --> A[Menu bar board, sister chain]
```

Facts the design rests on (all measured or read in source, see the reports):

- Only the Window menu and the Dock menu stack titles as rows. Both sort by title and re-sort at
  every change. Squares sort 🟥 🟦 🟧 🟨 🟩 🟪; ⚪ sorts before them.
- Digits are proportional in the menu font, so figure spaces alone cannot align. Padding made of
  U+2003, U+2002, U+2004, U+2005, U+2006, U+2009 and U+200A hits a target within 0.42 pt.
- These spaces survive `compose_title`'s clean-up, `sanitize_for_terminal` and the managed writer.
- Every emoji is 19.00 pt wide in the menu font. A sum of single widths predicts a name within about
  1 pt.
- A Bash 3.2 prototype without a process start pads one name in 0.26 ms:
  `/Volumes/external/agent-data/scratch/tavs/board-discovery/1600/layout/slot_test.sh`.

## 4. Contracts

### 4.1 The eyes (mode `waits`)

| Situation | Left | Right | Needs the person |
|---|---|---|---|
| Question dialog open | 🟥 | 💬 | yes |
| Permission prompt open | 🟥 | 🟥 | yes |
| Turn ended by an API error | 🟥 | ⚠️ | yes |
| Checkpoint waits | 🟦 | 🔖 | yes |
| Checkpoint with open questions | 🟦 | ❔ | yes |
| Checkpoint carried on by automation | 🟧 | ⏩ | no |
| Working | 🟧 | 🟧 | no |
| Compacting | 🟧 | 🔄 | no |
| Subagents running | 🟨 | 🟨 | no |
| Tool error (1.5 s flash) | 🟥 | ❌ | no |
| Work complete (final checkpoint) | 🟩 | 🌟 | no |
| Turn finished | 🟩 | 🟩 | no |
| Idle | 🟪 | 🟪 | no |
| New or resumed session | ⚪ | ⚪ | no |
| Session ended | — | — | no |

The icons stay the existing settings (`TAVS_CHECKPOINT_ICON_*`). In this mode `{CHECKPOINT}` is empty,
because the eye already shows it. Window tints stay as they are; an API error takes the question
dialog's calm red.

### 4.2 The layout (preset `board`)

```
{FACE:67} {CACHE:47} {PROJECT:132} {WORKTREE:13} {NAME:84} {USAGE:51} {AGENTS:17} {SESSION_ID}
```

- `{TOKEN:N}`: the token takes N points of the 13 pt macOS menu font. Shorter text is padded, longer
  text is cut in the middle with `…` (two thirds from the start, one third from the end). Each
  column's target is counted from the start of the title, so rounding does not add up. A token wider
  than its slot that cannot be cut (an emoji text) pushes the rest and breaks nothing.
- `{PROJECT}`: the repository's folder name, in a worktree the **main** repository's; outside a
  repository the folder's own name; `~` for the home folder. Taken at the session's start and at each
  prompt. A `cd` during a turn never changes it, and a prompt sent from a folder outside any
  repository keeps the last repository.
- `{WORKTREE}`: `⎇` in a linked worktree, else empty.
- `{NAME}`: in a worktree its folder name; else the part of the session's own name after the last
  ` · ` (`phase 4b`), or the start of the name when it has no ` · `; else empty.
- `{USAGE}`: food icon and context tokens in thousands (`🍫381k`).
- Over 255 bytes, parts drop from the right: agents, usage, then the name; the id stays.

### 4.3 The board record

`${XDG_CACHE_HOME:-$HOME/.cache}/tavs/board/<session id>.env`: folder 0700, file 0600, `key=value`
lines, written whole by a rename. The session id must match `[A-Za-z0-9][A-Za-z0-9-]{0,63}`.

| Key | Value |
|---|---|
| `v` | `1` |
| `session`, `agent` | session id; `claude`, `codex`, `gemini` or `opencode` |
| `pid`, `started` | the agent process and its start time (unix s) |
| `tty` | `/dev/ttysNNN` |
| `state` | `processing`, `subagent`, `compacting`, `tool_error`, `permission`, `question`, `error`, `complete`, `idle`, `reset` |
| `waits` | empty, `permission`, `question`, `error`, `checkpoint`, `questions`, `auto` or `final` |
| `since` | when this pair of `state` and `waits` began (unix s) |
| `project`, `worktree`, `name` | the texts of 4.2, uncut (at most 256 bytes each) |
| `cwd` | the hook's folder |
| `agents` | running subagents |
| `written` | unix s |

- Written by the code that composes the title, whenever one of its fields other than `written`
  changes, also by the idle worker between hooks. It is written with titles off as well.
- Removed at the session's end. A record whose process is gone or has another start time is dead; the
  next hook on that TTY removes it.
- Cache and context stay in claude-statusband's signal file. The record does not copy them.
- Readers ignore unknown keys. A change that breaks readers raises `v`.

## 5. Decisions and Rationale

"Person" marks a choice made in the Q&A of 2026-12-23, "lead" one made by the lead session.

| # | Decision | By | Why |
|---|---|---|---|
| D01 | Layout A: face, battery, project, worktree mark, name, usage, agents, id | Person | Their own order: the folder early, "the chocolate before the IDs" |
| D02 | The right eye shows what is waited for | Person | Needs no extra width; a separate icon column was cut off in 4 of 10 real tabs |
| D03 | Waiting checkpoints are blue | Person | Sorts directly below red and matches the existing window tint |
| D04 | Compacting is orange with 🔄; an automatic carry is orange with ⏩ | Person for compacting, lead for the carry | Both are work that needs nobody |
| D05 | Name column: worktree, else phase or name | Person | Tells sessions of one project apart by meaning |
| D06 | Country flags leave this layout; `{DIR_ICON}` stays available | Person | One mark says worktree or not |
| D07 | Alignment as a general `{TOKEN:N}` syntax, not a fixed composer | Lead | Any format can use it, and old formats stay untouched (G5) |
| D08 | Width table for the macOS 13 pt menu font | Lead | Only menus stack titles. Tabs and title bars need the order, not the columns |
| D09 | The board record is written by TAVS itself | Lead | Board and tab cannot disagree, every agent is covered, and no undocumented Claude Code file is read |
| D10 | Ghostty's `title` bell feature goes away when the titles land | Person | The 🔔 prefix shifts rows by 22.6 pt and splits the list; the eyes now carry that information |
| D11 | `CLAUDE_CODE_DISABLE_TERMINAL_TITLE` stays `0` | Person (2026-12-19) | Kept unless Phase 1 shows that it breaks the layout; then ask |
| D12 | The preset is opt-in for other users | Lead | The public default belongs to the later release spec |

## 6. Implementation Phases

### Phase 1: Facts and intake

**Scope:** Settle two open facts, then carry two more hook fields through the intake.

1. Watch the title of a busy session for one whole turn (read-only, Ghostty's AppleScript). Does Claude
   Code's own title cover TAVS's? The repo docs say so (2.1.352); 18 samples on 2026-12-23 saw none.
2. Measure why renders time out: 3,759 time-outs in 24 h, about 30 % of the end-of-turn renders. Where
   do the 100 ms go (process start, lock, write)?
3. Intake: `session_title` (at most 256 bytes) and `agent_id` (at most 128), checked like the other
   strings, exported as `TAVS_SESSION_TITLE` and `TAVS_HOOK_AGENT_ID`.

**Acceptance criteria:**
- [ ] Both facts are in PROGRESS.md with numbers; if Claude Code covers the title, a question to the
      person with the options is in the checkpoint.
- [ ] A payload with both fields reaches the core; missing, oversized or control-character values end
      as empty, and the other fields still arrive.

### Phase 2: True eyes

**Scope:** Eye mode `TAVS_COMPACT_CONTEXT_EYE="waits"` after 4.1, and the two states still missing.

- API error: `StopFailure` gets its own state `error` (it paints `complete` since the state fix).
- A hook from another agent never paints over an open dialog. The dialog belongs to the agent whose
  `agent_id` opened it (empty for the main agent); only that agent's hook, the end of the turn or a new
  prompt closes it. A subagent's own approved prompt must still return to working.

**Acceptance criteria:**
- [ ] One test per row of 4.1, through the real adapter with JSON on stdin.
- [ ] A background subagent's PostToolUse leaves `🟥 💬` in place; the answer to the dialog removes it.
- [ ] A subagent's permission prompt, once approved, returns to the working state.
- [ ] In the modes `mirror`, `true` and `false` every title is unchanged.

### Phase 3: Session facts and board record

**Scope:** `{PROJECT}`, `{WORKTREE}`, `{NAME}`, `{USAGE}` and the record of 4.3.

**Acceptance criteria:**
- [ ] A `cd` into a temporary folder during a turn changes neither project nor name.
- [ ] Two worktrees of one repository show the same project and different names.
- [ ] A `/rename` shows at the next prompt.
- [ ] The record equals the title's state after every hook of a scripted session, after the idle
      worker's steps and after a checkpoint change between hooks; the session's end removes it.
- [ ] A name with a quote or a backslash survives ten save and load rounds unchanged
      (`title-state-persistence` escapes on save and never unescapes today).

### Phase 4: Columns

**Scope:** `title-columns.sh`, the `{TOKEN:N}` syntax, the byte limit, the measuring script.

**Acceptance criteria:**
- [ ] G1, G3 and G4 pass with a Swift check that measures the composed titles in the real fonts.
- [ ] G5 and G6 pass, in `/bin/bash` 3.2 and zsh.
- [ ] `scripts/measure-title-widths.swift --check` fails when the table no longer fits the menu font.

### Phase 5: Reliable delivery

**Scope:** Act on Phase 1's measurement, so that the end of a turn reaches the terminal under load.

**Acceptance criteria:**
- [ ] With 12 parallel hooks in an isolated run, no end-of-turn render is lost: a timed-out one is
      repeated until it is delivered or a newer hook owns the terminal.
- [ ] A stale render is never delivered late (the existing ordering tests stay green).

### Phase 6: Preset, tools and docs

**Scope:** `tavs set title-preset board`, `tavs status` preview, wizard entry, docs.

**Acceptance criteria:**
- [ ] The preset sets format and eye mode together; switching to another preset restores that one.
- [ ] `docs/reference/dynamic-titles.md`, `API_REFERENCE.md`, `BUG_REFERENCE.md` and the user.conf
      template describe the syntax, the tokens, the eyes and the record.

### Phase 7: Landing (needs the person's yes)

1. Independent reviews by `claude-reviewer` and `codex-reviewer`; findings checked before any fix.
2. Merge with `--no-ff`, keep the branch, run `tavs sync`.
3. Back up `~/.tavs/user.conf`, set the preset, remove the old `TAVS_TITLE_FORMAT` line.
4. Remove `title` from `bell-features` in `~/.config/ghostty/config:147`; the rest of the line stays.
5. The person looks at the live Window menu and confirms.

**Acceptance criteria:**
- [ ] Live titles measured from the real menu entries meet G1 for all TAVS titles.
- [ ] After one hour no session shows a state that differs from `claude agents --json`.

## 7. Constraints and Boundaries

**Out of scope:** the menu bar app; "finished but not seen yet", waiting time, notifications and a
state for background work after a turn (the later Attention spec); Codex and Gemini hooks beyond what
exists; changing the default title of other users.

**Technical constraints:** `/bin/bash` 3.2 and zsh; all hooks stay asynchronous; TAVS never depends on
claude-statusband (without its file the cache slot is empty); tests only through
`tests/run-isolated.sh`; no process may outlive a test run.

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
| Reading `~/.claude*/sessions/<pid>.json` for the board | Undocumented format, Claude Code only |
| One square instead of the face | Offered as option B; the person chose the face |

## 9. Verification Strategy

- **Tests first**, one per behaviour, through the real adapter where a hook is involved.
- **Measured widths:** the Swift check draws no window. It measures composed titles with CoreText in
  the menu, title bar and tab fonts.
- **Live check:** compare titles with `claude agents --json` (documented; lists interactive and
  background sessions of one account in under a second).
- The full suites run once per phase, one part after another when the Mac is busy: they are sensitive
  to timing and fail under load. A failure counts as unrelated only after it failed on `main` too.

## 10. Open Questions

- If Phase 1 shows that Claude Code covers the title during turns: set the variable to `1`, or accept
  that working sessions show Claude's own title? The person decides with the measurement in hand.
- ⚪ sorts above red. If new sessions at the top of the list disturb, a later look round can move them.
