# Progress Log: Aligned titles

**Spec:** /Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals/aligned-titles/docs/specs/aligned-titles_2026-12-23/SPEC.md
**Plan:** /Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals/aligned-titles/docs/specs/aligned-titles_2026-12-23/PLAN.md
**Status:** In Progress
**Mode:** Manual (the lead session goes from phase to phase, as the person asked on 2026-12-27)
**Started:** 2026-12-27 16:36
**Last Updated:** 2026-12-27 21:02

---

## Session Metadata

| Field | Value |
|-------|-------|
| Agent Model | claude-opus-5-6 |
| Lead session | 0d324610 (since 2026-12-27 19:49); before it 773962ee, 73d06435, ae62e64f |

---

## Phases

| Phase | Status | Started | Completed | Commit | Tests | Duration | Notes |
|-------|--------|---------|-----------|--------|-------|----------|-------|
| Phase 1: Facts and intake | In Progress | 2026-12-27 16:52 | | 7989631 | full run open | | done but for the full run, which runs on 4f82d1f |
| Phase 2: Dialogs and true eyes | In Progress | 2026-12-27 17:50 | | 402290e | 22 new pass, full run open | | built; the same full run |
| Phase 3: Session facts | In Progress | 2026-12-27 18:45 | | 4aaa145 | 9 new pass, full run open | | built; the same full run |
| Phase 4: The record and the check | In Progress | 2026-12-27 19:02 | | 4f82d1f | 19 new pass, full run open | | built and reviewed twice, findings repaired; open: the full run, then the interim landing |
| Phase 5: Columns | Not Started | | | | | | |
| Phase 6: Reliable delivery | Not Started | | | | | | |
| Phase 7: Preset, tools and docs | Not Started | | | | | | |
| Phase 8: Landing | Not Started | | | | | | |

**Status values:** Not Started, In Progress, DONE, Blocked

---

## Log

_(Most recent first)_

### Handoff, 2026-12-27 21:02: Phase 4 is built and reviewed, the full run decides about the landing

**The prompt again named the spec "Attention".** Its start condition does not hold (no `~/.cache/tavs/board/`, the app is the build
of 3 October), so the work went on here.

**Done**
- `204d6b3` `tavs board check` (`src/cli/cmd-board.sh`): asks all accounts at once (4 s instead of 49 s one after another), joins by
  process id and session id. Tried with real sessions: a prompt, a finished turn, a background command, a wrong record.
- `173bdb9` `tests/bench/hook-cost.sh`: elapsed and processor time of whole hooks on a terminal of its own, against another checkout.
- `docs/API_REFERENCE.md`: the record's keys and the command.
- Two reviews of `c344e53..173bdb9`. Claude: request changes, 5 important, 10 minor. Codex: 20 findings, read from the code only.
  Repaired in `ab52c60`, `1b0e4f8`, `8aa3364`, `77fa714`, `4f82d1f`.

**What the first real run of the check found, both also on `main`**
- `ae5415e` **An end of a turn could be refused.** For 400 ms after the last working state a lower one was refused. Under load the hooks of a
  short turn overlap, `Stop` fell into that time and the tab stayed orange. No end of a turn is refused any more.
- `7913922` **At `/exit` the record stayed**, because `claude` is gone before its last hook looks for the terminal. Now the session's id finds it.

**Review findings, repaired** (each with a test, unless it says so)

| Finding | Repair |
|---|---|
| Sessions with old routes stay red after a "No" with a comment | the permission routes end in `batch`; without it no dialog is tracked |
| A wake-up prompt forgets a subagent's open prompt (seen in Claude Code: 27 s after it opened) | the intake marks such prompts as `wakeup` |
| A late prompt removes a newer dialog; a late hook of a session replaced by `/clear` takes the terminal back | both compared by time, under the lock |
| An API error whose render is late stays on "working" | up to three more tries |
| `claude -p` in a tool call paints the outer terminal, removes its record | `TAVS_HOOK_NESTED`; also seen with a real nested session |
| git at every hook without stored facts; the record stays on `tool_error`; a dead lock costs seconds | facts kept once; the restoration writes the record; the lock's age decides |
| Small, without a test of their own: a dialog's record counts subagents, no second bell, an unreadable payload closes the main agent's dialogs, times in the turn file are checked, milliseconds for agents without an intake | |

**Not adopted:** three hooks within a millisecond can set the record's time back (needs a lock per hook, heals at the next one); a late hook
that writes the record of an ended session (readers drop a record whose process is gone); shells alone as `background` (decided before); a
permission hook that starts later than its own answer (known limit in BUG_REFERENCE, heals at the next batch); the app's own intake (board chain).

**Tests of the last state:** `open-dialogs` 13, `true-eyes` 11, `board-record` 13, `cmd-board` 6, `eye-modes-unchanged` 2, `session-facts` 8,
`hook-observations` 26, `title-order` 1, `counter-integrity` 3: all pass. `cache-worker` 39 of 42: "during the idle fade" and "the session's end
ends its timer" fail alone on `main` too (2 of 2); "after the idle stages" passed alone once of two here and twice on `main`.

**Settled:** 🟫 shows at a real start (3 of 3, after about 4 s), then 🟧 and 🟩.
**Scope:** 8 of 8 planned files, plus the files of the repairs above (intake, adapter, routes, turn state, facts).

**Decisions, open to a veto**
- `since` goes on over a tool error's flash (4.3 says "start of the state"), else the board would show a new start after each failed command.
- A session inside another one's tool call shows nothing at all, also no "finished".
- The pool (lab hosts) cannot run these tests: they need macOS.

**For Phase 6** (measured at a load of 80 to 160)
- A hook's delivery time is taken after TAVS's own start. A bare Python hook lags 0.08 s (median), 0.5 s at most; the real adapter lagged about
  3 s at an end of a turn and 9 s at a wake-up prompt. Two hooks can swap their order that way. The start time of the hook's process would be exact.
- A lost render of a permission prompt is not repeated without a warm cache. After `/exit` the terminal keeps its last colour when `claude` is gone first.

**For other chains:** the app's intake has to print `TAVS_HOOK_NESTED` and `wakeup` too. OpenCode's bridge calls the core without naming itself,
so its record says `claude` (roadmap, piece 7).

**What did not work**
- A Codex review in a read-only sandbox cannot start `run-isolated.sh`, and its last message file failed ("Bad file descriptor"). The findings
  stand in `events.jsonl`; copied to `/Volumes/external/agent-data/reports/2026-12-27/tavs-aligned-titles_review-phases-1-4_codex-findings_2040.md`.
- **The external drive dropped out twice**, from 20:31:32 to 20:32:40 ("removed disk" in the system log) and again around 21:15. Each time it
  ended the full run; the worktree is unharmed (`git fsck`). `verify-commit.sh` is now read as a whole before it runs, lists the test files at its
  start and repeats the cost bench at its end when that brought no result. Started again at 21:23. If the drive goes again, every file after it fails:
  look for many `ok=0` in a row.

**Next steps**
1. Read `/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify/summary-4f82d1f.txt` and `hook-cost-4f82d1f.txt` beside it. Good is a last line
   `done`, nothing that fails only on the branch, and at most 10 ms more per hook (G6). No `done` and nothing in `verify/pid`: start it again:
   `python3 -c "import subprocess; subprocess.Popen(['/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify/verify-commit.sh','4f82d1f'],start_new_session=True,cwd='/tmp',stdin=subprocess.DEVNULL)"`
2. If G6 fails: the unchanged case first. `tavs_record_write` puts the whole record together (4 to 6 ms) only to find that it is the same.
3. A short review of `173bdb9..HEAD` (the repairs), then set Phases 1 to 4 to DONE.
4. Interim landing (approved: review, merge, sync without asking; ask before every push): merge `main`, `--no-ff` into `main`, `tavs sync` from the
   main checkout, `tavs board check` after some minutes and after an hour. Note the synced commit first (`c344e53`) for the way back.
5. Then Phase 5, and tell the person that the board chain can start.

**To clean up later** (nothing deleted): `/tmp/tavs-chk*`, `/tmp/tavs-micro.*`, `/tmp/tavs-*.sh`, `/tmp/tavs-*.txt`, `/tmp/tavs-*.py`, the scratch folder's
`phase4/`, `/Volumes/external/agent-data/scratch/tavs/aligned-titles-review-claude-2027/`, and the lists below.

### Handoff, 2026-12-27 19:46: Phase 4, the record is built, the check is next

**Done** (`0f70180`): `src/core/board-record.sh` with `tavs_record_write` and `tavs_record_remove`, called by hooks and the idle worker.
The record does not depend on the title settings, so the board can use it before the new titles are switched on.

**Tests:** `board-record.bats` 9 of 9: every shared sample field by field, both orders of `/clear`, a branch, one session in two terminals,
an older hook that finishes last, a stale hook. `harness_terminal` in `hook_harness.bash` gives a test a terminal of its own.
Of the files around it only `cache-worker.bats` failed: 38 of 42 at a load of 90. The four alone, two rounds: three behave the same on
`main`; "after the idle stages a warm cache keeps the worker on" passed once there and never here (3 tries). The full run has to settle that one.

**What the stress test found** (`record-stress.sh <writers> <rounds>` in `/Volumes/external/agent-data/scratch/tavs/aligned-titles/`). The first version
lost the newest state in 2 of 15 rounds. Three causes, all repaired; then 200 rounds with 20 writers and none wrong:
1. A hook that waited two seconds took the lock from a living writer. Now each new record restarts the two seconds.
2. A hook that changed nothing left no trace, so an older one that finished last wrote its older state. Now it notes its delivery time in
   place, without a process.
3. A hook that waited for the lock decided "it says the same already" while the writer before it was about to replace the record. Now that
   is decided only under the lock.

**Decisions, open to a veto**
- Not "under the state table's lock" (4.3): that would be two processes for a write, and G6 allows one. The new file is the lock.
- Usage and cache come only from claude-statusband's file. Without it they are empty in the record: reading the transcript would cost about
  ten processes per hook.
- In the other eye modes `background` stands in the record only for subagents and workflows. Shells alone count as finished there,
  because no worker would ever end them.

**Scope:** 3 of the 8 planned files so far, plus `cache-signal.sh` and `session-facts.sh` (one function each split in two) and the harness.

**Next steps**
1. `src/cli/cmd-board.sh` with `tavs board check`, its route in `tavs`, the help text in `cmd-help.sh` and `tavs`, tests in `tests/unit/cmd-board.bats`.
   Known for it: `claude agents --json` gives `pid`, `status` (`busy`, `idle`, `waiting`, `shell`), `sessionId`; entries without `pid` are not
   running. Each account folder has to be asked by itself (`_tavs_claude_config_dirs` in `cmd-sync.sh`; `CLAUDE_CONFIG_DIR` unset for
   `~/.claude`). A session has no terminal in that list: join by `pid`. A session without a record had no hook since the sync: name it, but
   count no difference. `tavs sync` copies only `*.sh` from `src/cli`. A model: `/Volumes/external/agent-data/scratch/tavs/true-states/compare-states.py`.
2. `docs/API_REFERENCE.md`: the record's keys and the command.
3. `tests/bench/hook-cost.sh` from `cost.sh` (scratch folder), on a calm Mac, 50 rounds, against `main`. The turn's end is the one to watch
   (148 ms more at a load of 85). A record call costs about 21 ms at a load of 105 when nothing changes, 33 ms when it writes.
4. Read `/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify/summary-0f70180.txt`. `done` and nothing that fails only on the branch: set Phases 1
   to 3 to DONE. If nothing runs (`verify/pid`), start it again with the command of the entry of 16:59.
5. On a calm Mac: 🟫 at a real start (`phase2/probe/e2e.sh`). Then two reviews and the interim landing.

**To clean up later** (nothing deleted): `/tmp/tavs-git-facts.*`, `/tmp/tavs-q.*`, `/tmp/tavs-fc.*`, `/tmp/tavs-rs.*`, `/tmp/tavs-trace`, `/tmp/tavs-quote.sh`,
`/tmp/tavs-facts-cost.sh`, and the list of the entry of 18:29.

### Phase 3: Session facts, 2026-12-27 19:02: built, the full run is open

**The prompt again named the spec "Attention".** Its condition does not hold (no `~/.cache/tavs/board/`, the app is the build of
3 October), so the work went on here.

**Done**
- `60c88dc`: a title with quotes or backslashes is loaded as it was saved. A single quote at its end is no longer cut off, and the save
  no longer uses `echo`, because that of zsh reads backslashes.
- `4aaa145`: `src/core/session-facts.sh`: `tavs_facts_take`, `tavs_facts_load`, `tavs_usage_load`. Phase 5 only has to use them.

**Tests:** `session-facts.bats` 8 of 8 (also in a C locale with an umlaut), ten rounds of a title in both shells. The files around the
change all pass: `open-dialogs`, `true-eyes`, `eye-modes-unchanged`, `title-order`, `hook-observations`, `counter-integrity`,
`test_title*`. In `test_trigger.py` the time limits of 0.5 s fail at a load of 70 to 100, in the same number on `main` (6 of 7 in two
rounds each).
**Scope:** the 3 planned files, plus `turn-state.sh` (the store, see below) and `hook_harness.bash` (`FIXTURE_CWD`).

**Decisions, open to a veto**
- The facts stand in the turn file, not in the record as section 3 of the spec says. A prompt that a newer hook has overtaken writes no
  record, so its folder and a `/rename` would be lost for the whole turn. The record copies them in Phase 4.
- Git is asked at a session's start, and at a prompt only when the folder has changed.
- `_detect_worktree` is not reused: it needs three git calls and takes a submodule for a worktree.
- A hidden bare repository (`notes/.bare`) gives the name of its folder (`notes`).
- The usage comes from claude-statusband's file when there is one (no process), else as before from the bridge or the transcript.
- The record's key `worktree` holds the folder's name, as the shared samples show; the mark `⎇` is only the title's.

**Observations, not touched**
- `dir-icon.sh` shows a submodule with two flags, as if it were a worktree (same cause as above).
- Whole hooks at a load of 85, 12 rounds, medians, branch and `main`: start 1553 and 1515 ms, prompt 1385 and 1302, tool result 1048 and
  1057, turn's end 1214 and 1066. The turn's end could break G6 (10 ms) on a calm Mac. Phase 4 measures it there
  (`/Volumes/external/agent-data/scratch/tavs/aligned-titles/cost.sh`, through `tests/run-isolated.sh`).

**Next steps**
1. Phase 4: The record and the check.
2. When `/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify/summary-4aaa145.txt` ends with `done` and nothing fails only on the
   branch, set Phases 1 to 3 to DONE. If nothing runs any more (`verify/pid`), start it again with the command of the entry of 16:59.
3. On a calm Mac: 🟫 at a real start (see the entry below), and the cost of a hook.

### Handoff, 2026-12-27 18:29: Phase 2 built, one full run open for both phases

**Done** (`8ff7e38`, `402290e`): `src/core/turn-state.sh` (open dialogs, the running turn, work left after it), the route
`PostToolBatch`, `StopFailure` as `complete failed`, the states `error` and `background`, eye mode `waits`, checkpoints that count only
once the file is newer than the turn's end. `docs/BUG_REFERENCE.md` and `docs/reference/architecture.md` are up to date.
**Scope:** 11 of 11 planned source files, plus the event lists of `portable_metadata.py` and `portable_records.py` for `PostToolBatch`.

**Tests**

| What | Result |
|---|---|
| New: `open-dialogs.bats`, `true-eyes.bats`, `eye-modes-unchanged.bats`, `title-order.bats` | 9, 10, 2 and 1, all pass |
| `hook-observations.bats` | 26 of 26 |
| `cache-worker.bats` | 40 of 42; the two are the known load-sensitive ones. Alone: both fail on `main`, one of them on the branch |
| `cache-signal`, `counter-integrity`, `priority-pinning`, `identity-teardown` | all pass |
| Python: records, context, state table | 34 of 36; the two are time limits and pass alone, here and on `main` |
| **Full suites** | **open:** `verify-commit.sh 402290e` waits for a load below 40 since 18:29, at most 10 hours |

`hook_harness.bash` fires a hook through the real routes of hooks.json, the real adapter and the real intake.

**Seen live** in a scratch session of Claude Code 2.1.358 with this code and the real helper (load 70):
- With only the 100 ms render limit raised in a copy, the title went 🟥 🟥, after a "No" with a comment 🟧, 🟩, 🟧, 🟥 💬, 🟧, 🟨 ⏳.
- With the limit as it is, only 🟥 🟥, 🟩 and 🟨 ⏳ arrived. That is Phase 6's subject.
- **Open:** 🟫 at the real start came in neither run. Fired directly in an own terminal, 🟫 and 🟧 are right (a hook takes 2 to 3 s at
  this load). Look again on a calm Mac.

**Correction of Phase 1:** two tests of `hook-observations.bats` have failed since `7989631`, because they asked the Swift app, which
does not know the new fields and events before the board chain. Live hooks use the portable helper, which does. The tests
now name their helper.

**Decisions, open to a veto**
- Two prompts of one tool by one agent count as two dialogs (4.5 speaks of a set), so approving the first no longer hides the second.
- The hook of `PostToolBatch` ends before any process starts unless its session has a dialog open. It reads
  `CLAUDE_CODE_SESSION_ID`, which hooks get (checked, also after `/clear`); without it any terminal's open dialog counts.
- An API error has the calm red in every eye mode; the eyes ⚠️ only in `waits`.

**What worked:** samples of the old titles before the first change; asking the real program before building (`PostToolBatch`).
**What did not work:** `| tail` on a test run hides failures: count `ok` and `not ok` (`t.sh`, `tt.sh` in
`/Volumes/external/agent-data/scratch/tavs/aligned-titles/`). Three test files side by side take 3 to 5 minutes at a load of 60.

**Next steps**
1. Read `/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify/summary-402290e.txt`. Good is a last line `done` and nothing that fails
   only on the branch. Then set Phases 1 and 2 to DONE. No `done` and no process in `verify/pid`: start it again (command in the
   entry of 16:59, with `402290e`).
2. Look at 🟫 at a real start on a calm Mac (`phase2/probe/e2e.sh`; its settings file `e2e.json` names the folder of the hooks).
3. Phase 3, Session facts.

**To clean up later** (nothing deleted): `/tmp/tavs-e2e.*`, the scratch folder's `phase2/`, the worktree `aligned-titles-verify`.

### Phase 2, first check, 2026-12-27 17:57: "No" with a comment fires only `PostToolBatch`

Lead session 73d06435. Claude Code 2.1.358, scratch sessions with a logging hook only
(`/Volumes/external/agent-data/scratch/tavs/aligned-titles/phase2/probe/`, `events.jsonl`; driver `lib.sh`, `start.sh`).

| Answer | What fires |
|---|---|
| Plain "No", main agent | `Interrupt` (source `user`, reason `permission_denied`); the turn ends, no `Stop` |
| "No" with a comment (Tab) | no `PostToolUse`, no `PostToolUseFailure`: only `PostToolBatch`; the turn goes on |
| The same in a subagent | `PostToolBatch` with that subagent's `agent_id` |
| Plain "No" to a subagent's prompt | `PostToolBatch` with that subagent's `agent_id`; neither turn ends |
| Two parallel calls, first refused, second approved | `PostToolUse` of the second, then one `PostToolBatch` for both |
| A question answered | `PostToolUse` of `AskUserQuestion`, then `PostToolBatch` |

So the route for `PostToolBatch` is needed (design below in PLAN.md, "First check"). It closes that agent's pairs. The adapter leaves
before any helper starts when no terminal has an open dialog, because the event fires after every batch of tools.

The run also named this session's prompt mismatch: it asked for the spec "Attention", whose own condition says to stop (no record
folder, no board app). This chain comes first, so the work went on here.

### Handoff, 2026-12-27 16:59: Phase 1 built, its full test run is open

**Done:** the fields of 4.4 and the events `Interrupt` and `StopFailure` (`7989631`); the facts below; the design of Phase 2 in
PLAN.md.

**Tests:** the four new or changed Python tests failed before the code and pass now. `hook-observations.bats`: every line shown passes (the
output was cut to its end; **correction of 18:24:** two tests above the cut failed, see the entry above). Timing-dependent tests of `test_portable_helper.py` fail at a load above 100, on `main` too (3 of 3
in one round there, 0 of 3 on the branch). **The full suites have not run on `7989631`:** the run waited for a calm Mac and was
stopped at 16:58, when macOS could not create a swapfile (0.73 GiB free; a CleanMyMac process had grown to 59 GB and ended
by itself; 25 GB were free afterwards).

**Next steps**
1. When the Mac is calm, start the full run. It detaches, waits for a load below 40 and compares with `main`:
   ```bash
   S=/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify
   python3 -c "import subprocess; subprocess.Popen(['$S/verify-commit.sh','7989631'],start_new_session=True,stdin=subprocess.DEVNULL)"
   cat $S/summary-7989631.txt      # good: a last line "done" and nothing that fails only on the branch
   ```
   It uses the worktree `aligned-titles-verify`, so work can go on here meanwhile.
2. Phase 2, beginning with its "First check".

**What did not work**
- `fd` over the whole scratch drive: it did not end within two minutes. Name the TAVS folder.
- Measuring renders below this session's terminal: the helper finds the wrong process. Detach first, as `run-isolated.sh` does.
- A line with a variable called `token` beside a constant stops the secret scan. It carries a `gitleaks:allow` comment now.

**For the board chain:** the app's list of known events lacks `Interrupt` and `StopFailure` too
(`terminal-visual-state.swift`), so it would refuse those observations.

**To clean up later** (nothing deleted): the worktree `aligned-titles-verify` and
`/Volumes/external/agent-data/scratch/tavs/aligned-titles/`.

### Phase 1, the facts, 2026-12-27 16:52

Measured on Claude Code 2.1.358 with a scratch session of its own (logging hook, none of the person's settings) and
read-only looks at the live windows. Raw data: `/Volumes/external/agent-data/scratch/tavs/aligned-titles/phase1/`.

1. **Claude Code covers the title only in the focused window.** 81 looks in 20 s at 46 windows, 11 busy sessions: in the
   window in front Claude Code alternates `◐` and `◑` every second (79 of 81 looks), in the ten others TAVS's title stood in all
   81. Outside of that it writes once when a turn starts or a name changes, and TAVS's next hook takes the title back. The
   list this spec is for shows the windows one is *not* in, so D13 (`0`) stays and nobody has to be asked. That focus is
   the cause is inferred from one window in front, not tried by switching.
2. **Renders time out while they prepare, not while they write.** Load 125, 25 renders in an own terminal, limit lifted in
   the test copy: fork 45 ms, finding the terminal's records 199 ms, lock and second check 360 ms, write 0.0 ms, together 749 ms
   (medians); 23 of 23 above the limit of 100 ms. The whole process takes 1,157 ms, 200 of them to start Python. No forced disk
   write is involved: many small file and process look-ups wait for the processor. One live terminal has 17 old records to
   walk through, the others at most 4.
3. **Hooks:**

   | Situation | What fires |
   |---|---|
   | Turn ends, internal agent | `Stop`, 1 to 2 s later `SubagentStop` with an `agent_id` and an empty `agent_type` |
   | `Stop` with work left | `background_tasks`: `shell`, `subagent` or `workflow`, each with `status: running` |
   | Background shell or subagent ends | `UserPromptSubmit`; the prompt is a `<task-notification>` or an `<agent-message>` |
   | Background subagent works after the turn | `PostToolUse` with its `agent_id`, then its `SubagentStop` |
   | A subagent's API error | **`StopFailure` with the subagent's `agent_id`**, while the main turn goes on |
   | `/branch` | `SessionEnd` (reason `resume`), then `SessionStart` (source `fork`) with a new session id |
   | `/clear` | `SessionEnd` (reason `clear`), then `SessionStart` (source `clear`) with a new session id |

   So a live session turns green today when one of its subagents has an API error, and loses its subagent count. Phase 2
   ignores a `StopFailure` with an `agent_id`.
4. **A turn that starts without a typed prompt fires `UserPromptSubmit`** (shell and subagent seen; for scheduled wake-ups the
   documentation says the same).

### Planning, 2026-12-27 16:36

Plan written from the spec and the code at `c344e53`. The spec's "Base" conditions hold.

**Next:** Phase 1.
