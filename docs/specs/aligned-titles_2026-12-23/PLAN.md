# Implementation Plan: Aligned titles

**Spec:** /Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals/aligned-titles/docs/specs/aligned-titles_2026-12-23/SPEC.md
**Created:** 2026-12-27
**Agent:** execute-spec, run by the lead session itself (the person's word of 2026-12-27: automated, input only for sudo)

---

## Prerequisites

- Branch `feat/aligned-titles`, this worktree, base `main` at `c344e53`. Checked: `hooks/hooks.json` routes
  `StopFailure`, `helper-selection.sh` names `TAVS_ORGANIZER_SWITCH`.
- Tests only through the runner. The Swift sources have not changed since the debug build of 2026-10-15:
  ```bash
  export TAVS_TEST_HELPER_BIN=/Volumes/external/agent-data/builds/terminal-agent-visual-signals/swift-debug/20261015-174233-bd669d/arm64-apple-macosx/debug/TAVSApp
  tests/run-isolated.sh bats tests/integration/<file>.bats
  tests/run-isolated.sh python3 -m pytest -q tests/unit/<file>.py
  ```
- Tests depend on time: heavy ones wait for a load below 40 and 30 % of free memory. While working, only the files of
  the changed code run; the full suites run once per phase, before its last commit.
- Scratch: `/Volumes/external/agent-data/scratch/tavs/aligned-titles/`. Real names never enter a committed file.
- `git add -f` for this folder. No `tavs sync`, no change to `~/.tavs/user.conf` or the Ghostty config before a landing.

## Dependency Graph

```
1 intake -> 2 dialogs, eyes -> 3 session facts -> 4 record, check -> interim landing (the board chain can start)
                                                                  -> 5 columns -> 6 delivery -> 7 preset, docs -> 8 landing
```

**Critical path:** 1, 2, 3, 4, 5, 7, 8. Phase 6 needs Phase 1's measurement and touches no file of Phase 5.

## Phase 1: Facts and intake

### Implementation Steps
1. Scratch session with a logging hook (own config folder, nothing of the person's): payload shapes of `Stop` with a
   shell, a subagent and a workflow; the hooks that fire when each ends; `StopFailure` in a subagent; `/branch`.
2. Read the title of a busy window during a turn through Ghostty's AppleScript (read-only).
3. Measure the parts of a render: interpreter start, imports, wait for the lock, write. Quiet and under load.
4. `portable_metadata.py`: a lenient reader beside `string()`, the fields of 4.4, `Interrupt` and `StopFailure` in
   `EVENTS`. `portable_records.py`: the same two events. `portable_helper.py`: the new names in `order`, pid, start
   and delivery time from the context. `organizer-state.sh`: read, reset and export them.

### Files to Create/Modify
- `src/core/portable_metadata.py`, `portable_records.py`, `portable_helper.py`, `organizer-state.sh`

### Tests to Write
- `tests/unit/test_portable_helper.py`: one payload with every field; bad values end as empty, the others arrive.
- `tests/integration/hook-observations.bats`: the fields reach the core through the real adapter; both new events.

### Definition of Done
- [ ] The facts of SPEC Phase 1 stand in PROGRESS.md with numbers or payload shapes
- [ ] Each field of 4.4 reaches the core; missing, oversized and control-character values end as empty

## Phase 2: Dialogs and true eyes

Design worked out on 2026-12-27 from the code and the payloads of Phase 1.

### First check, before any code (answered on 2026-12-27: the route is needed, see PROGRESS.md)
What fires when the person answers a permission prompt with "No" and Claude goes on in the same turn? If neither
`Interrupt` nor a `PostToolUse` of that tool comes, the pair of 4.5 would stay and the window would stay red while the
session works. Try "No" and "No" with a comment (Tab) in a scratch session (`probe/` of Phase 1, `--permission-mode default`).
If nothing fires, the fix is a route for `PostToolBatch` (documented: runs when a whole batch of tool calls is
resolved): it removes that agent's pairs. It costs one more hook per batch, so take it only if needed.

### Implementation Steps
1. **`src/core/turn-state.sh` (new; `session-state.sh` is long enough).** One file per terminal, `$_TAVS_TMP_DIR/turn.<tty>`, with
   `session`, `prompted` (0 or 1), `ended` (delivery time in ms, empty while a turn runs), `after` (`none`, `shell`, `work`,
   `failed`) and one line per open dialog: time, tool, agent. Read with builtins; changed under a lock like the state table's;
   written only when something changes, with a lock and a rename of its own, because the state table's update starts about
   ten processes. Without a file a session counts as prompted. Another session id starts it afresh.
2. **`trigger.sh`, before the observation, never for synthetic calls:**

   | Hook | Effect |
   |---|---|
   | `StopFailure` with an `agent_id` | is that subagent's end: `subagent-stop` (no `SubagentStop` follows it) |
   | `PermissionRequest` | opens its pair; without a tool name (other agents) nothing is tracked, as today |
   | tool result | closes its pair, only if delivered after it; a main agent's result older than the turn's end leaves |
   | subagent's stop | closes its pairs; when that closed the shown dialog, the working state is painted again |
   | end of a turn | closes the main agent's pairs, notes `ended` and `after` |
   | prompt, `SessionStart` (not `compact`), session's end | clears all; an end that names another session leaves |
   | dialogs still open | counters are updated; if another kind of dialog is on top now, it is painted, else leave |
   | `idle` over `error` or `background` | leaves |
3. **Two new states in the state row, `error` and `background`** (observed as `complete`, priority 20). `error` applies in every eye
   mode with the face of `complete`. `background`, the untouched title at a tool error, the kept state at a compaction
   and "a subagent's hook after the turn's end leaves" apply only in mode `waits`, because G5 protects the other modes.
   After a manual `/compact` at rest the state found is `compacting`, so "keeps the state it finds" (4.1 rule 4) has to mean the
   state from before the compaction: working while a turn runs, else resting.
4. **`src/agents/claude/trigger.sh`, both `hooks.json`:** `StopFailure` passes `failed` instead of `interrupted`.
5. **Eyes:** one function `tavs_waits_eyes <title state>` sets both eyes and `waits` in the order of 4.1 rule 1; `get_compact_face`
   uses it in mode `waits`, the record (Phase 4) always. Rule 2 belongs into `tavs_cache_eval`: in mode `waits` a checkpoint that does not
   count yet is treated as none, so icon, tint and eyes agree. `tavs_cache_load` must read `written`.
6. **Titles:** `error` and `background` use the per-state formats of `complete`; `{CHECKPOINT}` is empty in mode `waits`.
7. **`idle-worker-background.sh`:** the cache phase accepts `error` (like `question`) and `background`; in mode `waits` its token holds the eyes
   too. `background` with only shells becomes `complete` 30 minutes after `ended`, also without a signal file.

### Files to Create/Modify
- `src/core/turn-state.sh` (new), `trigger.sh`, `session-state.sh` (priorities, shared lock), `face-selection.sh`, `cache-signal.sh`,
  `idle-worker-background.sh`, `title-management.sh`, `src/config/defaults.conf`, `src/agents/claude/trigger.sh`,
  `src/agents/claude/hooks.json`, `hooks/hooks.json`

### Tests to Write
- `tests/integration/true-eyes.bats` (new): every row and rule of 4.1, every event of 4.5, through the adapter. The stand-in
  helper of `cache-worker.bats` prints only the session id: let the new one call `portable_metadata.decode_intake`.
- `tests/unit/title-order.bats` (new): G8, one title per row, sorted with `localizedStandardCompare` (`osascript -l JavaScript`).
- `tests/integration/eye-modes-unchanged.bats` (new): G5, titles of the other modes against samples from `main`. Take the samples
  before the first change.

### Definition of Done
- [ ] The seven acceptance criteria of SPEC Phase 2
- [ ] A subagent's API error during a turn leaves the title, the colour and the other subagents' count alone

## Phase 3: Session facts

### Implementation Steps
1. `src/core/session-facts.sh`: project, worktree, name and usage texts as functions without a process where the
   record already holds the answer; one `git rev-parse` call at a session's start and at a prompt.
2. `title-state-persistence.sh`: unescape on load what the save escapes.

### Files to Create/Modify
- `src/core/session-facts.sh` (new), `trigger.sh` (source, call), `title-state-persistence.sh`

### Tests to Write
- `tests/unit/session-facts.bats` (new): worktree, submodule, bare, no repository, home, `cd` in a turn, `/rename`.
- `tests/test_title_state_persistence.py`: ten rounds with a quote and a backslash.

### Definition of Done
- [ ] The four acceptance criteria of SPEC Phase 3

## Phase 4: The record and the check

### Implementation Steps
1. `src/core/board-record.sh`: one writer, called after the helper's answer, under the state table's lock, skipped
   when nothing changed; removal at the session's end by session or process.
2. `idle-worker-background.sh`: the worker writes it with its state, eye and minute changes.
3. `src/cli/cmd-board.sh` with `tavs board check`; route in `tavs`, help text.

### Files to Create/Modify
- `src/core/board-record.sh` (new), `trigger.sh`, `organizer-state.sh`, `idle-worker-background.sh`,
  `src/cli/cmd-board.sh` (new), `tavs`, `src/cli/cmd-help.sh`, `docs/API_REFERENCE.md`

### Tests to Write
- `tests/integration/board-record.bats` (new): the shared samples from a scripted session, stale and late hooks,
  `/clear` in both orders, a branch, one session in two terminals.
- `tests/unit/cmd-board.bats` (new): a difference, a busy session at rest, no `claude` command.
- `tests/bench/hook-cost.sh` (new): G6, median of 50 hooks, against `main`.

### Definition of Done
- [ ] The five acceptance criteria of SPEC Phase 4, G6 with numbers
- [ ] **Interim landing:** two reviews, merge, `tavs sync`, titles unchanged

## Phase 5: Columns

### Implementation Steps
1. `scripts/measure-title-widths.swift`: writes and checks the width table (CoreText, 13 pt menu font).
2. `src/core/title-columns.sh`: width, cut and pad without starting a process, in UTF-8 and C locales.
3. `compose_title`: `{TOKEN:N}`, the tokens `{PROJECT}`, `{WORKTREE}`, `{NAME}`, `{USAGE}`, the 255-byte rule.
4. The worker's time-out keeps the aligned layout.

### Files to Create/Modify
- `src/core/title-columns.sh` (new), `scripts/measure-title-widths.swift` (new), `title-management.sh`,
  `idle-worker-background.sh`

### Tests to Write
- `tests/unit/title-columns.bats` (new), `tests/integration/aligned-titles.bats` (new, with the Swift check)

### Definition of Done
- [ ] The four acceptance criteria of SPEC Phase 5; the 721 real names measured locally

## Phase 6: Reliable delivery

### Implementation Steps
1. Act on Phase 1's numbers: less work before the write, a repeat of a timed-out end-of-turn render while it is current.
   Counted on 2026-12-28 (million instructions of about 3200 per hook): four starts of Python, 300 each, of which an empty `python3 -E` is 178 and
   `python3 -I -S` only 60, and the first start asks for a capability alone; reading the settings 170; `perl` for the clock 52. The `stat` per folder
   is already gone (`9f117ac`).
2. An orphaned `bound-intent.json` no longer blocks its terminal.

### Files to Create/Modify
- `src/core/organizer-state.sh`, `trigger.sh`, `portable_renderer.py` or `portable_ownership.py` (by the numbers)

### Tests to Write
- `tests/integration/render-delivery.bats` (new): 12 parallel hooks; an orphaned record.

### Definition of Done
- [ ] The three acceptance criteria of SPEC Phase 6
- [ ] **Second interim landing** (the person's yes of 2026-12-28): Phases 5 and 6 with the layout still off. Full run good, the last repair
      commit reviewed, merge `--no-ff`, `tavs sync` from the main checkout, `tavs board check` after some minutes and after an hour

## Phase 7: Preset, tools and docs

### Implementation Steps
1. `theme-config-loader.sh` (preset `board`), `src/cli/aliases.sh`, `cmd-status.sh`, the wizard's title step.
2. `docs/reference/dynamic-titles.md`, `API_REFERENCE.md`, `BUG_REFERENCE.md`, `ROADMAP.md`, `user.conf.template`; close
   the TaskNote about the session's name.
3. (built, `tavs_record_follow`) The record goes on while the terminal takes nothing: after the first 20 tries the worker reads the signal file and writes the record between two tries
   (review of 2026-12-28 15:15, finding B). Test: a checkpoint that appears during the standstill is in the record.
4. (built, `cf3ba33`) Dialogs told apart by their `tool_input` (the person's yes of 2026-12-28, SPEC D18). First a probe with parallel calls whether `PermissionRequest` and
   `PostToolUse` carry the same input, also for a path and for `AskUserQuestion` (its answers may come with the result: there the tool's name stays enough).
   Then a short hash from the intake, 4.4 and 4.5 of the SPEC, and a test with two parallel calls of which one asks. A result that matches no dialog
   closes none; `PostToolBatch` closes the rest, so a dialog is at worst shown too long and never hidden.

### Files to Create/Modify
- the files named above

### Tests to Write
- `tests/test_config.py`: the preset sets both, `none` brings the own format back.

### Definition of Done
- [ ] Both acceptance criteria of SPEC Phase 7

## Phase 8: Landing

The person said yes to all of it on 2026-12-28, without a further question, once tests and two reviews are good.
The repairs of Phase 6 after `295b4a0` go live here too: no third interim landing (lead, 2026-12-28).

### Implementation Steps
1. `claude-reviewer` and `codex-reviewer`, findings checked before any fix. 2. Note the synced commit, merge `--no-ff`,
   `tavs sync`. 3. Back up `user.conf`, set the preset. 4. Ghostty's bell line: `no-title` instead of `title`,
   because an omitted feature keeps its default, which is on (checked with Ghostty 1.4.1; SPEC step 4 says "take out"). The person reloads. 5. Live check.

### Files to Create/Modify
- none in the repository besides PROGRESS.md

### Check
- Titles from the real Window menu meet G1; `tavs board check` names no difference after an hour; the way back was tried.

### Definition of Done
- [ ] The three acceptance criteria of SPEC Phase 8

## Phase 9: The overtaken prompt

The person's yes of 2026-12-28 covers the repair, its landing and the sync. Do it before the board chain.

### Implementation Steps
1. Take `f2839aa` in again (`git revert d9e3306`) and add the condition the review tried (`/Volumes/external/agent-data/scratch/tavs/aligned-titles/review-repairs-4e8d6ad/fix2.patch`):
   each line of `hooks.<tty>` gets the hook's state after its time (`_tavs_hook_started`, both `printf`), `_tavs_hook_overtaken [state]` can ask for a newer hook with that
   state, and the permission branch takes its row back only when no newer hook on the list shows a prompt (`! _tavs_hook_overtaken permission`).
2. Check what the review left out: three hooks at once; workers that already run and read the list's old form; the `permission_prompt` notification.
3. Then `docs/BUG_REFERENCE.md` (the known limit of the overtaken prompt goes, the two repairs that did not hold stay named).

### Files to Create/Modify
- `src/core/organizer-state.sh`, `src/core/trigger.sh`, `docs/BUG_REFERENCE.md`

### Tests to Write
- `tests/integration/open-dialogs.bats`: the test of `f2839aa`, and the one in finding 4 of
  `/Volumes/external/agent-data/reports/2026-12-28/tavs-aligned-titles_review-repairs-4e8d6ad_claude_1758.md` (a late prompt that another prompt's hook overtook).

### Check
- The review's driver without artificial delay (`nat.sh` beside the patch), 25 rounds each: nothing rings twice, nothing stays hidden, no red after the answer.

### Definition of Done
- [ ] The three acceptance criteria of SPEC Phase 9, with one independent review and a full run (`verify_lanes.py <commit>`)

## Risk Areas

| Risk | Phase | Mitigation |
|------|-------|------------|
| A new state name reaches an old script during a sync | 2, 4 | `tavs sync` publishes the core before the adapters and hooks.json last |
| The dialog set keeps an entry nobody removes, and a window stays red | 2 | a prompt and the session's end clear it; the main agent's end of turn clears its own |
| Hooks get slower | 3, 4, 5 | builtins only on the hot path; measured with `hook-cost.sh` against `main` |
| Other users' titles change | 2, 5 | samples taken from `main` before the first change |
| The app's own readers refuse the two new events | 1 | the app is off; the board spec's intake phase takes them over (note there) |

## Sequencing & Dependencies

| Phase | Depends On | Can Parallel With |
|-------|-----------|-------------------|
| 1 | - | - |
| 2 | 1 | - |
| 3 | 1 | 2 (other files, except `trigger.sh`) |
| 4 | 2, 3 | - |
| 5 | 3 | 6 |
| 6 | 1 | 5 |
| 7 | 5 | 6 |
| 8 | all | - |
