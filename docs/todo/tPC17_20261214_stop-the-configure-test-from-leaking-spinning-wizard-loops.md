---
title: "Stop the configure test from leaking spinning wizard loops"
description: "test_decline_enable_exits_cleanly times out, orphans configure.sh, and the wizard spins forever at end of input."
created: 2026-12-14T20:25:56
modified: 2026-12-24T10:08:01
tags:
  - t/todo/task
  - c/todo/task/done
cssclasses:
  - custom_todo-note
  - custom_todo-task
status: done
priority: normal
projects: "[[[[IPC17_terminal-agent-visual-signals]]]]"
source: /Users/cs/local/code/apps/terminal-agent-visual-signals/tests/test_configure.py#test_decline_enable_exits_cleanly
---

# Stop the configure test from leaking spinning wizard loops

> [!warning] Parked for a dedicated TAVS fix session (operator decision, 2026-12-14).
> Found during the battery-baseline analysis in keep-running-during-commute. The four leaked loops were killed on 2026-12-14 around 20:30; all three code defects below remain.

## Description

On 2026-12-14 four orphaned `/bin/bash ./configure.sh` processes (PIDs 2555, 69482, 9495, 1053), each paired with an orphaned `tail -3` (2556, 69483, 9496, 1057), had been running for 1.4 to 3.3 days with PPID 1. Each used about 36% of a core over its lifetime (95 CPU-hours together), and together they created 366 to 2,170 new processes per second, because every loop iteration forks a `$(read_choice ...)` subshell. Their stdin was a pipe whose writer was gone (end of input), and their stdout went to the orphaned `tail -3`. Each loop's process group matches exactly one `tests/run-isolated.sh` run whose `command.log` shows `TestConfigureInteraction.test_decline_enable_exits_cleanly` failing with `subprocess.TimeoutExpired: Command ['bash', '-c', 'echo "n" | ./configure.sh 2>&1 | tail -3'] timed out after 5.0 seconds`: pgid 98352 (2026-12-11 12:19, tavs-isolated.dg7Klo), 61013 (2026-12-11 13:28, tavs-isolated.u6Rppd), 94252 (2026-12-11 15:21, /private/tmp/tavs-isolated.LXjiVo) and 80289 (2026-12-13 10:47, tavs-isolated.MaoVq3). Exactly these four runs out of the 67 retained isolated runs hit that timeout: one leaked loop per failing run.

Three independent defects combine, and fixing any one stops the leak, but all three should be fixed. (1) Wizard: `read_choice` and `confirm` in `src/wizard/configure-utilities.sh` ignore the exit status of `read -r`, so at end of input they return the default, and a `while [[ "$valid" == "false" ]]` loop whose default never validates spins forever. Which step spins was not identified: do not reproduce it outside isolation (see traps). (2) Test: the test assumes `~/.tavs/user.conf` exists, so that "n" answers `Reconfigure?` (`src/wizard/configure.sh` main) and the wizard exits 0. Since commit e485618 (2026-10-12, "Isolate shell and Python test roots"), HOME is a fresh temporary directory with no user.conf, so `Reconfigure?` is never asked and the "n" lands in a later step. The `| tail -3` never sees end of input. The sibling test using `| head -30` does not leak, because head exits and the wizard dies on SIGPIPE. (3) Harness: `run_bash` in `tests/conftest.py` calls `subprocess.run(['bash', '-c', command], timeout=5.0)`. On timeout Python kills only the `bash -c`; the pipeline children survive and are adopted by launchd. `tests/run-isolated.sh` kills the detached process group only on INT/TERM/HUP/ALRM while it waits, never after a normal finish, so a finished run's leftovers are never reaped. The global rule for child processes (start_new_session=True plus os.killpg on timeout) exists for exactly this.

Energy context: killing the loops removed the fork storm (2,170 down to about 100 new processes per second) but did not measurably lower the Mac's total draw (two 120 s windows with the loops: 35.8 and 38.7 W; two without: 39.4 and 38.1 W; window-to-window noise about 3 W), because memory compression churn dominates the baseline. The loops were still pure waste of about 1.3 cores.

## Entry Point

Read these in order. Every path is absolute so this note stays valid if it is moved into the Obsidian vault.

1. `/Volumes/external/agent-data/reports/2026-12-14/tavs-orphan-wizard-loops-evidence_keep-running-during-commute_claude_200634.txt` whole file (122 lines). Raw ps, lsof, pipe-peer and pgid-to-run evidence captured before the kill; the processes no longer exist.
2. `/Users/cs/local/code/apps/terminal-agent-visual-signals/tests/conftest.py` run_bash, lines 88-113. Timeout kills only bash -c; needs start_new_session=True and os.killpg.
3. `/Users/cs/local/code/apps/terminal-agent-visual-signals/tests/run-isolated.sh` lines 16-45, detached group and trap. Reaps the group only on signals, not after a normal finish.
4. `/Users/cs/local/code/apps/terminal-agent-visual-signals/tests/test_configure.py` class TestConfigureInteraction, lines 69-92. The leaking test and its user.conf assumption.
5. `/Users/cs/local/code/apps/terminal-agent-visual-signals/src/wizard/configure-utilities.sh` read_choice and confirm, lines 67-100. read -r end-of-input status is ignored.
6. `/Users/cs/local/code/apps/terminal-agent-visual-signals/src/wizard/configure.sh` main(), lines 242-275. The Reconfigure? prompt only appears when user.conf exists.
7. `/Users/cs/local/code/scripts/keep-running-during-commute/docs/energy-baseline/findings.md` Orphaned TAVS wizard loops. Measurement context and the before/after watts.

**Next action:**

```
Write a failing test that runs the wizard with one line of input under the isolated HOME, in its own session, and asserts it exits within 2 s; then make read_choice and confirm abort the wizard when read hits end of input or stdin is not a terminal.
```

## Dependencies & Prerequisites

Every box must be true before work restarts.

- [ ] Run tests only through tests/run-isolated.sh with TAVS_TEST_HELPER_BIN set, as conftest.py requires.

## Acceptance Criteria

- [x] configure.sh exits with a non-zero status and a clear message when stdin reaches end of input at any prompt, or when stdin is not a terminal and no input is piped.
- [x] run_bash starts each command in its own session and kills the whole process group on timeout; a test proves no child of a timed-out command survives.
- [x] tests/run-isolated.sh reaps the detached process group after a normal finish too, not only on signals.
- [x] test_decline_enable_exits_cleanly creates a user.conf in the isolated HOME first, or asserts the new end-of-input behaviour instead.
- [x] After a full isolated run, `ps -Ao ppid=,command= | rg '^\s*1\s+(/bin/bash \./configure\.sh|tail -3)$'` prints nothing.

**Done 2026-12-24** (branch `fix/leaking-tests`). A helper command also ends with an interrupted run and leaves nothing in the
background. The wizard cannot finish on macOS for two other reasons: see `docs/BUG_REFERENCE.md`.

## Implementation Plan

### Approach

Fix the harness first (process-group kill in run_bash, reaping in run-isolated.sh), because it protects every future hanging test. Then make the wizard abort at end of input, and finally repair the test's user.conf assumption. Verify with the ps check above after a full isolated run.

## Implementation Notes

### State at pause

| Field | Value |
|---|---|
| Repo | /Users/cs/local/code/apps/terminal-agent-visual-signals |
| Branch | feat/checkpoint-recolour |
| Last Commit | 56675bf docs: Note that Esc on a question dialog fires no hook |
| Session | claude f54c8d8c-907a-463e-ae3e-47e74805ec7e (confidence: exact; analysis session in keep-running-during-commute, not a TAVS session) |
| Working Tree | 3 modified files predating this note (src/config/defaults.conf, src/config/user.conf.template, src/core/theme-config-loader.sh); this note itself is uncommitted |

## Edge Cases (Pre-Mortem)

- Do not run ./configure.sh in the real HOME to find the spinning step: if it ever reaches the end it calls save_configuration and overwrites ~/.tavs/user.conf. Reproduce only under run-isolated.sh and with a process-group kill.
- A subprocess timeout alone does not stop a pipeline; kill the process group.
- Do not use the Mac's watts as the acceptance signal: memory churn dominates and the loops' removal was inside the noise. Use the ps check and the process-creation rate.
- The `| head -30` sibling test does not leak (SIGPIPE ends the wizard); only pipelines that wait for end of input do.

## Resources

- `/Volumes/external/agent-data/reports/2026-12-14/tavs-orphan-wizard-loops-evidence_keep-running-during-commute_claude_200634.txt`
- Commit `e485618` - test: Isolate shell and Python test roots
- `/Users/cs/local/code/scripts/keep-running-during-commute/docs/energy-baseline/findings.md`
- [[IPC17_terminal-agent-visual-signals]]

---

## Brain Dump

Retained isolated runs live under /private/tmp/tavs-isolated.* and /var/folders/sc/3sxw5lhd5hs05l8sr8tc1lqc0000gn/T/tavs-isolated.*; macOS cleans the latter after a few days. Why the test first failed on 2026-12-11, two months after e485618, was not determined (older runs may have been cleaned, or the Python suite was not run through run-isolated.sh before).
