---
title: "Show the session's own name in the title"
description: "A {SESSION_TITLE} token from the hooks' session_title, so idle tabs of parallel sessions in one folder tell apart beside their cache countdown."
created: 2026-12-19T20:07:37
modified: 2026-12-28T16:17:10
tags:
  - t/todo/task
  - c/todo/task/done
cssclasses:
  - custom_todo-note
  - custom_todo-task
status: done
priority: normal
projects: "[[[[IPC17_terminal-agent-visual-signals]]]]"
source: /Users/cs/.acms/docs/specs/cache-keepalive_2026-11-28/PROGRESS.md (Q&A after Phase 12b, 2026-12-19)
---

# Show the session's own name in the title

> [!info] Planned after the cache-keeper spec's COMPLETION (the person's answer, 2026-12-19).
> Recorded in the Q&A after cache-keeper Phase 12b's live looks; kept out of that spec so its Phase 13a is built
> before the 2026-12-24 reading.

## Description

TAVS's idle title shows the session only by the first 8 characters of its id and the folder
(`🇲🇹 Ǝ[🟧 🟧]E 🍵 «🍫302945» d04b651b …/mods/global_cache-keeper`). Parallel specex sessions often share
a folder (at 20:00 on 2026-12-19, two Claude sessions in `…/mods/global_specex-loop`, two in
`…/scripts/keep-running-during-commute` and three in `…/projects/intelligence-relations-atlas`), so their
idle tabs look alike, exactly when the person scans
them for a cache about to go cold. The session's name shows in the tab only during a turn, in Claude
Code's own title (`◐ <name>`), because `CLAUDE_CODE_DISABLE_TERMINAL_TITLE` stays `0` (the person's
answer of 2026-12-19; the known limit in `docs/reference/dynamic-titles.md`).

Claude Code hands hooks the session's own name: the SessionStart and UserPromptSubmit inputs carry
`session_title` when the session has a custom title (`--name`, `/rename`, a hook's `sessionTitle`,
Claude Code hooks docs, "SessionStart input"). Generated titles are not passed. Over the 30 days to
2026-12-19, 740 of 829 real sessions (transcripts over 1 MB) had a custom title, mostly specex-loop's
`<spec> · phase <N>` names; 89 had only a generated one.

## Entry Point

- `src/core/portable_metadata.py` (around line 80): the intake's field list, where `TAVS_SESSION_ID`
  comes from the payload's `session_id`; add `session_title`, length-bounded and checked like the
  other strings.
- `src/core/organizer-state.sh`: exports the intake's fields to the hook.
- `src/core/title-management.sh` (around line 403): where `{SESSION_ID}` resolves; add
  `{SESSION_TITLE}`.
- Workers and the other hooks get no `session_title`, so the name is kept per session where TAVS
  keeps its title state (`/tmp/tavs`, as `prompt.<session id>`), written whole by a rename.

## Dependencies & Prerequisites

- None in code. The cache-keeper spec's COMPLETION first (the person's order).

## Acceptance Criteria

- [ ] `{SESSION_TITLE}` shows the session's custom title in every state, the 8-character id when it has
      none; a `/rename` shows at the next prompt (no hook runs at the rename itself).
- [ ] The name is checked like other title text (control characters, length; a long name is cut);
      a session's end drops its kept name.
- [ ] Bats tests first; the docs (dynamic-titles token table, API reference); synced to every target;
      the person's `user.conf` format changed only with their yes.

## Implementation Plan

### Approach

Read the field in the intake, keep it per session, compose it in `compose_title`. Whether the name
replaces `{SESSION_ID}` or stands beside it is the person's pick (tab width: a specex name is about 40
characters); a short look round decides.

## Implementation Notes

### State at pause

Done on 2026-12-28: `{NAME}` in the title and the preset `board` (docs/reference/dynamic-titles.md, "Project Tokens"). Facts from cache-keeper Phase 12b's live looks (2026-12-19): Claude Code's own title also
appears at idle after a `/rename` or an Esc interrupt; TAVS's 12b timer takes the tab back within a
minute while the cache is warm.

## Edge Cases (Pre-Mortem)

- A name with characters a terminal title must not carry (escape, newline): refuse or strip.
- A `/branch` inherits `... (Branch 2)`: shown as given.
- Agents other than Claude Code: no such field; the token falls back to the id.

## Resources

- Claude Code hooks docs, SessionStart and UserPromptSubmit inputs (`session_title`).
- cache-keeper PROGRESS, the Phase 12b COMPLETE entry and the Q&A after it.

## Brain Dump

The name at idle helps choose which tab to attend before its cache goes cold; the countdown and tint
already tell how urgent it is.
