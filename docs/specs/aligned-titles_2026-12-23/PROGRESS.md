# Progress Log: Aligned titles

**Spec:** /Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals/aligned-titles/docs/specs/aligned-titles_2026-12-23/SPEC.md
**Plan:** /Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals/aligned-titles/docs/specs/aligned-titles_2026-12-23/PLAN.md
**Status:** In Progress
**Mode:** Manual (the lead session goes from phase to phase, as the person asked on 2026-12-27)
**Started:** 2026-12-27 16:36
**Last Updated:** 2026-12-27 18:29

---

## Session Metadata

| Field | Value |
|-------|-------|
| Agent Model | claude-opus-5-6 |
| Lead session | 73d06435 (since 2026-12-27 17:50); before it ae62e64f |

---

## Phases

| Phase | Status | Started | Completed | Commit | Tests | Duration | Notes |
|-------|--------|---------|-----------|--------|-------|----------|-------|
| Phase 1: Facts and intake | In Progress | 2026-12-27 16:52 | | 7989631 | full run open | | done but for the full run, which now runs on 402290e |
| Phase 2: Dialogs and true eyes | In Progress | 2026-12-27 17:50 | | 402290e | 22 new pass, full run open | | built; full run waits for a calm Mac |
| Phase 3: Session facts | Not Started | | | | | | |
| Phase 4: The record and the check | Not Started | | | | | | ends with the interim landing |
| Phase 5: Columns | Not Started | | | | | | |
| Phase 6: Reliable delivery | Not Started | | | | | | |
| Phase 7: Preset, tools and docs | Not Started | | | | | | |
| Phase 8: Landing | Not Started | | | | | | |

**Status values:** Not Started, In Progress, DONE, Blocked

---

## Log

_(Most recent first)_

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
