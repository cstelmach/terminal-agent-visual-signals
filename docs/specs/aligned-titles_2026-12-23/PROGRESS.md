# Progress Log: Aligned titles

**Spec:** /Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals/aligned-titles/docs/specs/aligned-titles_2026-12-23/SPEC.md
**Plan:** /Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals/aligned-titles/docs/specs/aligned-titles_2026-12-23/PLAN.md
**Status:** Complete
**Mode:** Manual (the lead session goes from phase to phase, as the person asked on 2026-12-27)
**Started:** 2026-12-27 16:36
**Last Updated:** 2026-12-29 17:28

---

## Session Metadata

| Field | Value |
|-------|-------|
| Agent Model | claude-opus-5-6 |
| Lead session | f9c84885 (2026-12-29 16:55, completion); before it the one of 2026-12-28 21:24 (Phase 9); before it a7b63d7b (2026-12-28 15:58); before it 5953f26a, 6ddcca3b, f702f308, a427ae4b, 0d324610, 773962ee, 73d06435, ae62e64f |

---

## Phases

| Phase | Status | Started | Completed | Commit | Tests | Duration | Notes |
|-------|--------|---------|-----------|--------|-------|----------|-------|
| Phase 1: Facts and intake | DONE | 2026-12-27 16:52 | 2026-12-27 22:59 | 7989631 | full run good | | the full run of 644153e |
| Phase 2: Dialogs and true eyes | DONE | 2026-12-27 17:50 | 2026-12-27 22:59 | a8a87b4 | full run good | | 402290e, repaired in a8a87b4; the same full run |
| Phase 3: Session facts | DONE | 2026-12-27 18:45 | 2026-12-27 22:59 | 4aaa145 | full run good | | the same full run |
| Phase 4: The record and the check | DONE | 2026-12-27 19:02 | 2026-12-28 09:33 | 2de3422 | full run good | | G6 holds, hooks cost less than on `main`; landed as `28ff33e` and synced 2026-12-28 09:30 |
| Phase 5: Columns | DONE | 2026-12-27 22:21 | 2026-12-28 12:28 | f94efa3 | full run good | | G1, G3, G4 and G6 hold with the 721 real names; reviewed, findings repaired |
| Phase 6: Reliable delivery | DONE | 2026-12-28 12:51 | 2026-12-28 17:15 | 88d22d6 | full run good | | reviewed (go live), findings repaired; `295b4a0` is live, the rest goes live with Phase 8 |
| Phase 7: Preset, tools and docs | DONE | 2026-12-28 15:59 | 2026-12-28 17:15 | 073927e | full run good | | all four steps; the same full run of `88d22d6` |
| Phase 8: Landing | DONE | 2026-12-28 17:01 | 2026-12-28 19:36 | bd4cc1d | full run good | | live since 18:31, 13 of 13 sessions agree after an hour; the person's own layout since 19:28 |
| Phase 9: The overtaken prompt | DONE | 2026-12-28 21:26 | 2026-12-28 22:20 | 2aed330 | full run good | | reviewed twice (approved), live since 22:15 as `8c297de`; 13 of 13 sessions agree |

**Status values:** Not Started, In Progress, DONE, Blocked

---

## Log

_(Most recent first)_

### All phases complete: the final check of the whole spec, 2026-12-29 17:28

**The prompt again named the spec "Attention".** Its start condition does not hold (the installed app is still the build of 3 October, without a board). This file
and git named the completion as the next step, so the work went on here.

**Every goal, measured or tested again on `3bae8d6`** (its code equals `main` and all 12 plugin copies, 103 files each)

| Goal | Result today |
|---|---|
| G1, G3, G4 | 3,605 titles from the 721 real names: project 0.79 pt apart (limit 1), id 1.03 (5.5), usage 1.21 (5); in a tab the project ends at 218.6 pt (220), the mark at 233.0 (235); longest title 142 bytes (255). Live: 15 titles, project 0.47 pt apart |
| G2, G5, G8 | their tests pass (`true-eyes`, `open-dialogs`, `eye-modes-unchanged`, `title-order`); each criterion of Phases 1 to 9 has a test or a measurement by name |
| G6 | against the code from before the chain (`2dbb2c3`), 42 rounds in pairs, load 11 to 14: each hook 193 to 311 ms faster, 129 to 200 ms less processor time. 42 instead of 50 rounds: the bench ended at its time limit, and the middle half of the differences lies far from the limit |
| G7 | `tavs board check`, 19 hours after the sync: 15 of 16 sessions agree, the other one "perhaps a background command" |

**Full run of `3bae8d6`** (`verify/summary-3bae8d6.txt`, 6 minutes): 1770 good in the first pass, 6 more pass alone. One fails alone too:
`test_states_return_immediately[reset]` (limit 0.5 s). **No regression:** on the code from before the chain it takes 0.85 to 1.58 s, here 0.74 to 1.15 s, and there the other
states miss the limit too. The runner's "failed on main too" says nothing any more, because `main` has the same code: compare with the worktree `faster-hooks`.

**Task notes** (4 looked at): two done; "gate focus restriction hardening" open; "stop TAVSApp rewriting mute.state" **due**, it is Phase 2 of the board chain.

**What did not work**
- The first run stopped itself: 3.4 GB were free on the internal drive, with 15 swap files. The person allowed the deletion of the 2,485 old `tavs-isolated.*`
  folders (1.2 GB; first reported as 2.4 GB, because `du` counts in blocks of 512 bytes).
- Test folders on the external drive: 85 of 313 tests failed, because TAVS refuses its files below `/Volumes/external`, which a group may write. So the tests run on the
  internal drive, and `verify_lanes.py` moves each finished folder to `/Volumes/external/agent-data/scratch/tavs/t/`. It runs four parts at once below a load of 20.

**Open for the person:** the push of `main` and the title branch.

**Next:** the board chain. Merge `main` into `feat/session-board` (worktree `session-board`), then its SPEC.

**To clean up later** (nothing deleted): `/Volumes/external/agent-data/scratch/tavs/t/`, the scratch folder's `completion/`, and the lists below.

### Phase 9 COMPLETE: the overtaken prompt, 2026-12-28 22:20

**The prompt again named the spec "Attention".** Its start condition does not hold: the record folder is there, but the installed app is the build of 3 October, without
a board. The start card, this file and git all named Phase 9, so the work went on here.

**Done** (`16dea75`, `2aed330`; landed as `8c297de`, `tavs sync` 22:15:39 to 22:15:54, all 12 plugin copies equal the source)
- Each hook that paints leaves its state beside its time in `hooks.<tty>`. A prompt's hook that finds a newer one there takes its row back to what the **newest** hook shows,
  unless that is a prompt. Then the next hook shows and rings it.
- After a turn's end, an answer also paints when its prompt was not on the screen yet (`turn-state.sh`): before, that prompt turned the window red afterwards.
- `tavs_turn_end_state` says how an ended turn stands on the screen; the `complete` branch uses it too (80 cases compared by the reviewer, identical).

**Differs from the plan:** the plan's condition ("no newer hook shows a prompt") left two prompts hidden that one result overtook. Seen in a test and with real hooks.
The newest hook decides, because its paint stays.

**Tests**
- Four new tests in `open-dialogs.bats`, 21 of 21; each part of the repair taken out makes exactly one of them fail (reviewer).
- Full run of `2aed330` (22:05): 1772 good in the first pass, the other 8 pass alone. After it only tests and docs changed.
- Two older tests passed only on a slow Mac, because a hook within 0.4 s of a protected state is refused: `684f514`, and the commit "subagents that start after a prompt".
- Real hooks, no artificial delay (`/Volumes/external/agent-data/scratch/tavs/aligned-titles/phase9/`: `rounds.sh`, `sum.py`, `all.log`, `all-final.log`):

| Load | Rounds each (a result; two prompts and a result) | Old: still hidden after the next hook | New: hidden, rung again, red after the answer |
|---|---|---|---|
| 50 to 95 (`16dea75`) | 50 | 3 | 0, 0, 0 |
| 30 to 55 (`2aed330`) | 160 | 2 | 0, 0, 0 |

- Workers of the old version that still run after a sync paint nothing outdated (two sequences with both versions).
- Live, four minutes after the sync: `tavs board check` agrees about 13 of 13 sessions.

**Review** (`/Volumes/external/agent-data/reports/2026-12-28/tavs-aligned-titles_review-overtaken-*`): `16dea75` request changes (3 important: two older holes repaired, the third a
known limit), `2aed330` approve, 0 important.

**Decisions, open to a veto**
- A prompt whose hook is slower than the person's answer and the whole call now shows red and rings after its answer; before it stayed orange by luck. Accepted as rare, as the
  reviewer advised: nothing here answers prompts by itself. A repair of about ten lines was tried (`trial3` in the review's folder).
- The other rare cases stand under "Known limits, all rare" in `docs/BUG_REFERENCE.md`.

**Scope:** the 4 planned files, and 4 more: `turn-state.sh` (the answer, from the review), the two repaired tests, and one idea file (one bell per prompt).

**Way back:** `tavs sync` from a checkout of `bd4cc1d`.

**Next steps**
1. Completion mode: the final check of the whole spec. First `tavs board check` once more, an hour after the sync.
2. Then the board chain: merge `main` into `feat/session-board` (worktree `session-board`), then its SPEC. Attention comes after it.

**To clean up later** (nothing deleted): the scratch folders `phase9/` and `review-16dea75/`, more `/tmp/tavs-isolated.*` folders, and the lists below.

### The person's answers, 2026-12-28 19:27

Asked with AskUserQuestion after they had seen the layout live.

1. **The layout:** no usage (icon and tokens), no session id, no "project id" (taken as the country flag, which the new layout does not have anyway). "No need to remove the
   functionality, just toggle it off." Done at 19:28 in `~/.tavs/user.conf`: preset `none` with their own format, eyes `waits`; the name has 200 points instead of 84. Measured before on 600
   titles from the real names (project 0.79 pt apart, ends at 218.6 pt in a tab), after it live (0.46 pt). `tavs set title-preset board` brings usage and id back; the old titles
   with flags are in the backup `~/.tavs/backups/2026-12-28-title-preset/user.conf`, the file with the plain preset beside it (`user.conf.board`).
2. **Push** `main` and the title branch, with the handoff commits of today: yes.
3. **The overtaken prompt:** a small round of its own first, with review, full run and sync. That is Phase 9 now (SPEC D20). The board chain starts after it.

"Why do some sessions have flags?" Those still show the old layout: a session takes the new one with its next hook.
No tool reads the session id from the title (checked: the workspace snapshot joins windows and sessions by process and terminal; the board's jump uses the record).

### Phase 8: the landing is live, 2026-12-28 18:42

**The prompt again named the spec "Attention".** Its start condition does not hold (the installed app is the build of 3 October, without a board), so the work
went on here.

**Landed:** `bd4cc1d` on `main` (`--no-ff`, 18:30), `tavs sync` 18:30:56 to 18:31:06, all 12 plugin copies equal the source (87 files each). 18:31: preset `board` in
`~/.tavs/user.conf`, `no-title` in Ghostty's `bell-features`. Backups of both files: `~/.tavs/backups/2026-12-28-title-preset/`. Not pushed: that needs its own yes.

**Way back:** `tavs set title-preset none`, then `tavs sync` from a checkout of `fbede67`. Tried once before the landing in a throwaway home with a copy of the live
plugin folder and of the live settings: after each sync every code file equals its source, and `none` brings every setting back.

**Tests**
- Full run of `88d22d6` (17:15): 1742 good in the first pass, nothing fails only on the branch. That closed Phases 6 and 7.
- Full run of `4e8d6ad` (18:13): 1752 good in the first pass, nothing fails only on the branch.
- After that only `f2839aa` was taken out again; 182 of 183 tests in the ten files around it pass. The other one ("a warm cache keeps the worker on") gives the worker 3 s
  and fails 1 of 3 times on the old code too.

**Reviews** (`/Volumes/external/agent-data/reports/2026-12-28/tavs-aligned-titles_review-*`)

| Report | Verdict | What came of it |
|---|---|---|
| `final_claude_1703` | go live after one step; 0 critical, 3 important, 5 minor | 1 repaired (`3e1591b`), 3 repaired (`4e8d6ad`), 2 is a known limit |
| `final_codex_1703` | not yet; 0 critical, 1 important, 11 minor | B1 repaired (`e448789`), the rest older or needing exact timing |
| `repairs-4e8d6ad_claude_1758` | go live without `f2839aa` | taken out (`d9e3306`) |

**Found while preparing the landing**
- `tavs set` deleted the last setting of a file without a final newline, and the live `user.conf` was one. The switch would have lost `TAVS_PAUSE_FG_DARK`.
- Ghostty keeps an omitted `bell-features` entry at its default, and `title` is on by default. SPEC step 4 ("take `title` out") would have changed nothing.

**Live measurement** (`python3 /Volumes/external/agent-data/scratch/tavs/aligned-titles/phase8/live_columns.py`, read-only, 3 s)

| Time | Aligned titles | Project apart (limit 1 pt) | Usage (5) | Id (5.5) | `tavs board check` |
|---|---|---|---|---|---|
| 18:37 | 4 | 0.46 | 0.59 | 0.19 | 17 of 18 agree, the other one "perhaps a background command" |
| 19:33 | 2 | 0.20 | 0.35 | 0.08 | 13 of 13 agree |
| 19:35, the person's own layout (`live_own.py`) | 4 | 0.31 | - | - | |

A session takes the new layout with its next hook; a resting one keeps the old one until then. Ghostty's bell still stands in front of 8 titles until its config is reloaded.

**What did not work:** my own repair for the overtaken prompt (`f2839aa`). It took the state row back after a refusal, but the overtaking hook is often showing that
prompt itself, so it rang twice (10 of 25 rounds). The reviewer's trial (`/Volumes/external/agent-data/scratch/tavs/aligned-titles/review-repairs-4e8d6ad/fix2.patch`, with the
test in finding 4 of that report) removed both faults in the same rounds. It needs its own review and full run.

**Next steps**
1. Phase 9 (PLAN): the overtaken prompt, in a round of its own. Its landing and sync are approved.
2. The person reloads Ghostty's config (Cmd+Shift+,): at 19:35 its bell still stood in front of 7 titles, more than at 18:53. Sessions from before 09:30 need a restart or
   `/reload-plugins` for the new hook routes.
3. Then the board chain: its worktree `session-board` with the branch `feat/session-board` is there, at `bd4cc1d`. Merge `main` into it after Phase 9.
4. Later, not part of this spec: `fix2.patch` for the overtaken prompt; the other minor findings of the two final reviews; 41 idea files in `docs/ideas/`.

**To clean up later** (nothing deleted): the scratch folder's `phase8/` and `review-final-claude/`, `review-repairs-4e8d6ad/`; about 600 `tavs-isolated.*` folders in the
temporary folder; the lists below. The temporary worktree `aligned-titles-phase8` is removed, its commits are on the branch.

### Handoff, 2026-12-28 16:55: Phases 6 and 7 are built, one full run decides about both

**The prompt again named the spec "Attention".** Its start condition does not hold (the installed app is the build of 3 October, without a board), so the work
went on here.

**Read first:** this entry; `git log --oneline fbede67..HEAD`; the review of `483ad76`
(`/Volumes/external/agent-data/reports/2026-12-28/tavs-aligned-titles_review-fade-483ad76_claude_1600.md`: go live, 0 critical, 3 important and older); PLAN Phase 8.

**Built in this session**
- **Phase 7, step 4** (`cf3ba33`): parallel calls are told apart. The trial is the entry below. The intake gives each call a checksum (`TAVS_HOOK_CALL`), the
  dialog in `turn.<tty>` keeps it as a fifth part, and only the result with the same one closes it.
- **Step 3** (`9410f52`): the record follows the signal file while the terminal takes nothing (`tavs_record_follow`).
- **Step 1** (`bf732f9`, `2e215ec`): the preset `board` with `tavs set`, `tavs status` (three example rows from the real layout) and the wizard's title step.
- **Step 2** (`073927e`): the docs named in the plan; the TaskNote about the session's name is closed.
- **Beside the plan** (`b821399`): `tavs status` ended with an error in every terminal without `COLORTERM`, Apple's Terminal for example. Older, on `main` too.
- **The review's findings** (`63b61a9`, `88d22d6`): "working" over a finished turn when the last tool reported late (repaired for the eye mode `waits`, which the
  landing switches on; the other modes keep it as a known limit); the cache clock outlasts a standstill; hooks without a known agent process no longer repeat
  for four hours, which had made `counter-integrity.bats` and `identity-teardown.bats` run into their time limit. Finding 4 is a known limit in BUG_REFERENCE.

**Tests:** each new test was seen to fail without its code. Good on the branch: `open-dialogs` 16, `hook-observations` 26, `board-record` 16,
`render-delivery` 16, `true-eyes` 16, `counter-integrity` 3, `identity-teardown` 3, `title-order` 1, `test_config.py` 25, `test_configure.py` 17. Not run after the
last change to the cache clock: `cache-worker.bats`. In the stopped run of `073927e`, before that change, three of its tests failed at a load of 120; not looked into.

**Decisions, open to a veto**
- **No third interim landing.** `483ad76` needed no landing of its own any more: the full run covers it together with Phase 7, and everything goes live with the
  final landing, which has the person's yes. That saves one full run and one sync.
- **The runner starts parts at a higher load** (two below 140, one below 180). At its old limit of 90 it had stood still for half an hour because of other work on the Mac.
  Whatever fails still runs alone, here and on `main`, at the same load.

**What worked:** a worktree of its own for new code while a reviewer reads the branch; test files split into parts that run side by side
(`/Volumes/external/agent-data/scratch/tavs/aligned-titles/phase7/t.py <worktree> <file.bats:parts> <file.py::k>`); one tmux session per case of the trial.
**What did not:** counting `ok` lines in the runner's own output (it shows only the end; read `command.log`); a test that writes the state table right after a
`Stop` (the turn's timer writes it once more: wait for that); `timeout` (macOS has none).

**Next steps**
1. Read `/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify/summary-88d22d6.txt` (started 16:54, about half an hour). Good is a last line `done` and no `alone:` line with only
   `-` for the branch and a `+` for main. Look at `cache-worker.bats` first. Otherwise start it again:
   `python3 -c "import subprocess; subprocess.Popen(['python3','/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify/verify_lanes.py','88d22d6'],start_new_session=True,cwd='/tmp',stdin=subprocess.DEVNULL)"`
2. Set Phases 6 and 7 to DONE.
3. Phase 8, step 1: `claude-reviewer` and `codex-reviewer` in parallel on `git diff fbede67..HEAD`, reports to
   `/Volumes/external/agent-data/reports/<date>/`. Check each finding before a repair. A repair needs the full run again.
4. Phase 8, steps 2 to 5 (approved on 2026-12-28, no further question once tests and both reviews are good): merge `--no-ff`, `tavs sync` from the main checkout,
   back up `~/.tavs/user.conf`, `tavs set title-preset board`, Ghostty's bell line, the live check. The present sources to go back to: `fbede67`.
   Update `CLAUDE.md` of the main checkout then (not in git): the preset, the tokens, the eyes. A push needs its own yes.
5. Until the final landing, `docs/reference/testing.md` and the README already name the preset `board`; that is right only on this branch.

**To clean up later** (nothing deleted but the trial's plan file, which is in the Trash): `phase7/` and `review-483ad76/` (32 MB) in the scratch folder, `/tmp/tavs-wizard.*`,
`/tmp/tavs-lanes.err`, and the lists below. The temporary worktree `aligned-titles-phase7` is removed, its commits are on the branch.

### The trial for the parallel calls, 2026-12-28 16:07: the input is the same, with two exceptions

Phase 7, step 4, before any code. Claude Code 2.1.358, scratch sessions with a logging hook only
(`/Volumes/external/agent-data/scratch/tavs/aligned-titles/phase7/probe/`: `case.sh <name> <key> <prompts> <text>`, `events-<name>.jsonl`). While the
full run of `483ad76` and its review were still open.

| Tool | `PermissionRequest` against `PostToolUse` or `PostToolUseFailure` |
|---|---|
| `Read`, `Write`, `Edit`, `Bash` (also a failing one), `WebFetch` | the same input, also for a relative path (both carry the absolute one) |
| `Read` in a subagent, one of four at once | the same input, both with the subagent's `agent_id` |
| `AskUserQuestion` | differs: the result has `answers` as well |
| `ExitPlanMode` | differs: the result's input is empty |

- **The fault was seen again:** of four `Read` at once, the third asked at 5.17 s and the fourth's result came at 5.49 s. By tool name alone that closes the prompt.
- **`PostToolBatch` carries the input as the model wrote it** (a relative path, no filled-in defaults). Never compare its inputs; it closes the agent's dialogs
  whatever they are, 0.1 to 0.6 s after the last result.
- **So:** a short checksum of the input with sorted keys in the intake, empty for `AskUserQuestion` and `ExitPlanMode`; an empty one on either side
  compares the tool's name only, as today. `zlib.crc32` is enough: two equal ones only bring today's behaviour back.

### The person's answers, 2026-12-28 15:56

Asked with AskUserQuestion, the questions Q1 to Q3 of the handoff below. Nothing of them is open any more.

1. **Push, ideas included:** yes. Done: `main` at `fbede67`, the branch at `683223e`; no secret found, no project name in it. The yes was for these commits;
   a later push needs its own.
2. **Exempt Ghostty from App Nap:** no. Leave the setting alone and do not ask again. So the terminal app can stand still again on a busy Mac, and
   `5a62f23` and `483ad76` are what brings the right colours back afterwards. No bell follows for finished turns (`ENABLE_BELL_COMPLETE="false"`).
3. **Tell parallel calls of one tool apart:** yes, before the final landing (PLAN Phase 7, step 4; SPEC D18). From the official hook docs: `PermissionRequest`,
   `PostToolUse` and `PostToolUseFailure` carry `tool_input`; `PermissionRequest` has no `tool_use_id`; whether the input is the same in both is not
   promised, so the probe comes first. `PostToolBatch` lists every call with its input and comes when the whole batch is done.

### Handoff, 2026-12-28 15:48: the second interim landing is live, three repairs wait for their full run

**The prompt again named the spec "Attention".** Its start condition does not hold (the installed app is the build of 3 October, without a board), so
the work went on here.

**Read first, in this order:** this entry; the person's answers of 13:47 below; `git diff 295b4a0..483ad76 -- src`; the two reviews
(`/Volumes/external/agent-data/reports/2026-12-28/tavs-aligned-titles_review-grace-295b4a0_claude_1419.md` and `..._review-repair-9f72ec0_claude_1515.md`);
the top three entries of `docs/BUG_REFERENCE.md`.

**Landed:** `fbede67` on `main` (`--no-ff`), `tavs sync` from 15:01:04 to 15:01:34, all 12 plugin copies equal the source. It holds `295b4a0`: full run good
(1732 in the first pass, nothing fails only on the branch), review 0 critical, "go live". **Way back:** the sources of `50b6100` with the present sync script.
`CLAUDE.md` of the main checkout names the new hook limits (20 s, 5 s at the session's end). Terminals with 121 to 194 old records are painted again within 3 to 4 s.

**Live checks** (`tavs board check`)

| Time | Agree | Difference |
|---|---|---|
| 15:01 | 10 of 12 | `waiting` against `processing`: a prompt hidden for 20 minutes, see "Found live" 1 |
| 15:14 | 14 of 16 | none |
| 15:40 | 10 of 12 | none |
| 15:47 | 9 of 12 | `busy` against `permission` for 2 minutes: probably the known limit that no hook reports a granted permission. Not looked into |

**Repaired on the branch, not live**
- `9f72ec0`, from the first review: taking back a failed tool's colour could cover an open prompt; a subagent's end with its prompt open left the terminal
  red when the state table was busy; a compaction lost its colour; a refused subagent start was not counted; the bell test could not fail.
- `5a62f23`, found live: a lost render waits for the terminal (every 30 s after a minute and a half) instead of giving up. The spec asks for that.
- `483ad76`, from the second review: a finished turn's fade counts from the delivery; the check "the turn is over" holds for any number of subagents.

**Tests:** `render-delivery.bats` 16 (8 new), each seen to fail without its repair, except one half: undoing the timer restart of a closed dialog
(`trigger.sh`, `_tavs_cache_restart subagent`) goes unnoticed; the reviewer saw it work with real hooks. 72 of 74 in the files around `9f72ec0`; the two others
(`priority-pinning` "repeat hooks replace intent", `cache-worker` "every orphan") failed 3 of 3 on `295b4a0` as well at a load of 140, and passed there in the full run.
Not run after `483ad76`: anything but `render-delivery.bats`. The full run does it.

**Found live, not repaired**
1. **Parallel calls of one tool close each other's dialog.** A subagent started six `Read` at once, one needed a permission; the results of the others closed the
   dialog in TAVS. The prompt was hidden for 20 minutes. It is a known limit of the spec (section 7). A way: tell dialogs apart by their `tool_input`
   (a hash from the intake), with `PostToolBatch` for the rest. Needs a probe first: is the input the same in `PermissionRequest` and `PostToolUse`? The
   recorded payloads hold none. Asked as Q3.
2. **Ghostty stood still from about 15:05 to after 15:22,** not because of TAVS: App Nap (priority `4T`) at a load of 150. Every output queue was full (1024
   bytes). A question that opened at 15:15 on `ttys053` was never painted, because the live version gives up; that is what `5a62f23` repairs. Asked as Q2.
3. **The record stands still while the terminal does** (second review, finding B): the worker reads no signal file while it repeats, so a new checkpoint is not
   in the record. Before the board reads it: do the worker's reading and recording between two tries as well. Entered in PLAN Phase 7.

**Not adopted, named in BUG_REFERENCE:** the restoration after a failed tool ends after about ten seconds; the last subagent's end during a compaction takes its
colour; an end within 0.03 s of the turn's end.

**Decision, open to a veto:** a reviewer finds something in every repair here. From now on only a critical finding, or a new important one, holds the
landing; everything else goes to Phase 8, which has two reviews and a full run anyway.

**Next steps**
1. Read `/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify/summary-483ad76.txt` (started 15:47, waits for a load below 90, then about 15 to 30 minutes).
   Good is a last line `done` and no `alone:` line with only `-` for the branch and a `+` for main. Otherwise start it again:
   `python3 -c "import subprocess; subprocess.Popen(['python3','/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify/verify_lanes.py','483ad76'],start_new_session=True,cwd='/tmp',stdin=subprocess.DEVNULL)"`
2. One short review of `git show 483ad76` (12 lines below `src/`) by a fresh `claude-reviewer`. The fade's line is this session's own variant, the other one is the reviewer's.
3. Merge `--no-ff`, `tavs sync` from the main checkout, `tavs board check` after some minutes and after an hour (approved: "Phase 6 goes live once its full run
   and review are good"). Then Phase 6 is DONE.
4. Phase 7: preset, tools and docs, with the record's point above, and the dialogs if the person says yes to Q3.

**What worked:** a counted clock (`sleep` adds to `SECONDS`) tests an hour in two seconds; asking the live files instead of trusting "nothing differs";
`/tmp/tavs-writable.py` asks a terminal whether it takes anything, without writing. **What did not:** counting bells to prove a race (it passes by chance;
count the started processes); `osascript` to Ghostty while it stands still (hangs for two minutes); `cd` into `/tmp` in the shared shell.

**To clean up later** (nothing deleted): `/tmp/tavs-edit-*.py`, `/tmp/tavs-watch.py`, `/tmp/tavs-writable.py`, `/tmp/tavs-ghostty.sample`, `/tmp/tavs-*.now`, the scratch folder's
`phase6/undo/` and `review-295b4a0/` (831 MB; `mut/`, `r2/`, `r3/` can go), and the lists below.

### Handoff, 2026-12-28 14:16: the second review is repaired, one full run and one short review before the landing

**Read first, in this order:** this entry; the person's answers below it; the entry "Phase 6 is built and reviewed" below that (what lost the renders);
SPEC sections 4.5 and 6 (Phases 6 to 8); PLAN Phases 6 to 8; `git show 295b4a0`; the review it repairs
(`/Volumes/external/agent-data/reports/2026-12-28/tavs-aligned-titles_review-repairs-2fc6153_claude_1346.md`); the top three entries of
`docs/BUG_REFERENCE.md`.

**Done since the last handoff**
- Pushed with the person's yes: `main` (`50b6100`) and the branch (`f6fc9a7`). Everything after that is only here.
- **Full run of `2fc6153`: good.** 1735 passed at once, 14 looked at alone, nothing fails only on the branch (done at 14:09).
- **Review of `2fc6153`:** 0 critical, 2 important, 5 minor. The rule it found: **a hook that paints nothing must not count as the newest.**
  Repaired in `295b4a0`, with tests:
  - A hook refused by the grace period leaves before the observation (`trigger.sh`, before "Main Logic"). Before, it ended the repeat and the timer of
    the hook before it. The same fault kept a failed tool's colour on the screen without any load; that one is also live now.
  - A subagent's end while others run brings the working colour along, not only the title.
  - The restoration after an error's flash tries five times in seven seconds instead of twice in 0.05 s.
  - A worker that has a lost render to repeat stays when the state table is busy (it was ended while it painted, and the bell rang twice).
  - A hook without its observation asks the list of started hooks (`hooks.<tty>`) before it paints; a prompt begins that list anew.
- **Not adopted, named in BUG_REFERENCE:** two bells when a write arrives but its answer passes the limit; a state that is switched off counts.
- 32 idea files in `docs/ideas/` (30 of mine, 2 of the reviewer's), committed, not pushed.

**Tests of `295b4a0`:** `render-delivery` 8, `true-eyes` 15, `cache-worker`, `open-dialogs`, `board-record`, `priority-pinning`, `counter-integrity`,
`identity-teardown`, `eye-modes-unchanged` and the tool-error tests of `managed-background` pass. The Python files did not change.

**What worked:** a reviewer who gets the test's driver and is asked for the sequence that breaks it; a test on a real terminal that holds one lock; running
each test alone and side by side (`phase6/b.py`); measuring the work, not the time.
**What did not work**
- My first repair (the list of started hooks) opened a new hole, and my own reading of it found nothing. Do not trust the author's look here.
- A test scenario whose "answer" came from another tool than the prompt: the dialog stayed open, rightly.
- `eye-modes-unchanged.bats` with `TMPDIR=/tmp` always fails (the shorter path changes the title); leave `TMPDIR` alone for it.
- Two hooks started 0.15 s apart do not meet the grace period for certain: put the row's time ahead (`pinned()` in the driver).

**Next steps**
1. Read `/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify/summary-295b4a0.txt` (started 14:15; at a load of 20 to 50 it takes about half an
   hour). Good is a last line `done` and no `alone:` line with only `-` for the branch and a `+` for main. Otherwise start it again:
   `python3 -c "import subprocess; subprocess.Popen(['python3','/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify/verify_lanes.py','295b4a0'],start_new_session=True,cwd='/tmp',stdin=subprocess.DEVNULL)"`
2. One short independent review of `295b4a0` only (`claude-reviewer`). Give it the driver of the last review
   (`/Volumes/external/agent-data/scratch/terminal-agent-visual-signals/review-repairs-1346/`) and the question: which hook still counts and paints nothing, or paints
   and does not count? Ask it to save ideas too.
3. Set Phase 6 to DONE, then the **second interim landing** (approved, no question): merge `main` into the branch if it moved, `--no-ff` into `main`, `tavs sync` from
   the main checkout, `tavs board check` after some minutes and after an hour. Way back: the sources of `50b6100` with the present sync script.
   Correct the hook limits in `CLAUDE.md` of the main checkout (not in git; it says 5 s and 10 s, now 20 s and 5 s at the session's end).
   Tell the person: the longer limit needs a restart or `/reload-plugins` per session. After an hour, look at the terminals with many old records.
4. Phase 7: preset, tools and docs. Then Phase 8, approved as well.

**Noticed on this Mac, not touched:** Cold Turkey's Safari extension (`NMHSafari`) used almost a full core for 52 minutes, and so did macOS's file watcher.

### The person's answers, 2026-12-28 13:47

Asked with AskUserQuestion; each time the recommended answer was chosen.

1. **Push:** `main` and the branch, now. Done at 13:44: `50b6100` and `f6fc9a7`. The yes was for these two commits; a later push needs its own.
2. **Phase 6 goes live before the final landing,** together with Phase 5, once the full run is good and the last repair commit is reviewed. Merge and
   `tavs sync` need no further question; the layout stays off. Reason: 6 of 15 open terminals carry 37 or more old records in the live version.
3. **The final landing (Phase 8) needs no further question** once all tests and two reviews are good: merge, sync, the preset in `~/.tavs/user.conf` with a
   backup, and `title` out of Ghostty's `bell-features`. Try the way back first. The person then reloads Ghostty's config and looks.
4. **The board chain starts after the titles are done,** not in parallel.

**Standing request:** every agent saves stray ideas while working, one file each, in `docs/ideas/YYYYMMDD-HHMM_<title>.md`; another session judges them. Tell
subagents too. The repository is public: no private names in them, and pushing them needs a yes.

### Handoff, 2026-12-28 13:38: Phase 6 is built and reviewed, the full run decides

**The prompt again named the spec "Attention".** Its start condition does not hold: the record folder exists since the interim landing, but the
installed app has no board. So the work went on here.

**What lost the renders** (measured at a load of 80 to 200, `phase6/parts.py` in the scratch folder)
- **Dead owners, the main cause.** Each render read the records of every process that ever owned the terminal, several times. Four of 13 live
  terminals had 37 to 193 of them.

  | Old records | processor, before | elapsed, before | processor, now | elapsed, now |
  |---|---|---|---|---|
  | 0 | 30 ms | 531 ms | 24 to 44 ms | 1817 ms (at a load of 130) |
  | 37 | 113 | 701 | | |
  | 176 | 433 | 2862 | 37 ms | 132 ms |

- The limit of 100 ms counted the preparation, which mostly waits for the processor. In a short run of the counter 14 renders were lost
  before and 1 now.

**Built**
- `edc6026` a dead owner is known by its folder's name; a `bound-intent.json` without its `target.json` binds nothing and is written again.
- `e83cbb8`, `301b6be` a hook's transaction has 2 s, the write to the terminal keeps 100 ms; hooks count from the start of their process
  (macOS); the helper starts with `-S` (245 instead of 467 million instructions per call).
- `b4ebb0f`, `2fc6153` the one background process that goes on for a hook first repeats its lost render; hooks may take 20 s (`hooks.json`).
- `1f91de6` docs: `BUG_REFERENCE.md`, `API_REFERENCE.md`, `architecture.md`, `README.md`.

**G6** (counter, 2 rounds, `b4ebb0f`): 2853 to 3894 million instructions per hook, 3346 to 4373 on `main` before the interim landing. Against Phase 5
about the same: what the lighter start saves, the renders that now arrive cost. Not counted again after `2fc6153` (it adds builtins only).

**Review** (`/Volumes/external/agent-data/reports/2026-12-28/tavs-aligned-titles_review-delivery_claude_1312.md`): 0 critical, 3 important, 5 minor. Repaired in
`2fc6153`, with tests: a stale green about a second before a newer prompt's red; a repeat dropped when the state table was busy; no bell on
a repeated prompt; 20 useless tries under a lock or a pause; a hook without its observation called overtaken. **Not adopted:** the lost reset
at `/exit` (there before; the agent that would authorise the repaint is gone; known limit in BUG_REFERENCE), the 100 ms for reading a render's
input (the repeat covers it), the order of hooks on Linux (nobody can try it here; the comment is corrected). `2fc6153` itself has had no review yet.

**Tests:** `render-delivery.bats` 5 (new, on a real terminal; before the change every scenario lost its render), `true-eyes.bats` 3 new, four in the
Python files. At loads of 74 to 362 only tests of reconcile, register and the shell's start fail, with error 60: those keep their 100 ms.
**Scope:** DIVERGENCE: more Python files than planned (context, device_writer, helper, intent, observation, policy, render) and both `hooks.json`, by the numbers.

**Decisions, open to a veto**
- The repeat gives up after 20 tries in about a minute and a half; the spec says "until it is delivered". An ordinary turn's end goes on
  after that with its fade, every 15 s.
- A tool error's flash is not repeated.

**For the board chain:** the app's own writer has the same two faults (dead owners, the orphaned intent) and orders hooks by the intake. Its
`--managed-render` knows neither code 4 nor the word `repeat`; the shell sends `repeat` only to the portable helper.

**What did not work:** a measuring script named `profile.py` (it hides Python's module); counting before asking what was delivered (a lost render
looks cheap).

**Next steps**
1. Read `/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify/summary-2fc6153.txt`. Good is a last line `done` and nothing that fails only on
   the branch. No `done` and no such process: start it again:
   `python3 -c "import subprocess; subprocess.Popen(['python3','/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify/verify_lanes.py','2fc6153'],start_new_session=True,cwd='/tmp',stdin=subprocess.DEVNULL)"`
2. Look once with fresh eyes at `git show 2fc6153`, then set Phase 6 to DONE.
3. Phase 7: preset, tools and docs.
4. At the landing: `CLAUDE.md` in the main checkout (not in git) still names hook limits of 5 s and 10 s.

**Tools:** `phase6/b.py <lanes> <file>[:regex] ...` runs each test on its own, side by side; `phase6/run.sh phase6/parts.py <checkout> <old records> <runs>`.
**To clean up later** (nothing deleted): `/tmp/tavs-before.*`, `/tmp/tavs-p6*`, `/tmp/tavs-pr.*`, `/tmp/tavs-lookup.py`, `/tmp/tavs-pystart.sh`, the scratch folder's `phase6/copy` and
`count/before`, `count/now`, `/Volumes/external/agent-data/scratch/terminal-agent-visual-signals/review-delivery-1312/`, and the lists below.

### Phase 5 COMPLETE: Columns, 2026-12-28 12:28

**The prompt again named the spec "Attention".** Its start condition does not hold (the installed app is the build of 3 October, without a board), so
the work went on here.

**First check:** `tavs board check` at 10:35, an hour after the sync: 13 of 13 sessions agree, 5 had no hook since. The interim landing holds.

**Built** (`bbba07d`, `161017f`, `f94efa3`)
- `compose_title` places `{TOKEN:N}` at its column; only a format that has one reads `title-columns.sh`. The look-up of a state's format is a function
  of its own now (`_tavs_title_format`), because the idle worker asks it too.
- The tokens `{PROJECT}`, `{WORKTREE}`, `{NAME}` and `{USAGE}`, with and without a width.
- The idle worker's time-out leaves the resting title in the same columns; a format without columns keeps the bare path.

**Measured** through the real `compose_title`: 3605 titles from the 721 real names (`phase5/composed.py <checkout>` in the scratch folder, 4 minutes; the names
stay outside the repository).

| Column | Apart, menu font | Limit | Ends at most, tab font | Limit |
|---|---|---|---|---|
| project | 0.79 pt | 1 | 218.6 pt | 220 |
| worktree mark | 1.05 | | 233.0 | 235 |
| usage | 1.21 | 5 | | |
| id | 1.03 | 5.5 | | |

The longest title has 142 bytes (limit 255).

**G6 with the new layout,** million instructions per hook, 2 rounds of the counter (a copy whose name ends in `board` runs with the layout):

| Hook | `main` before the interim landing | branch, old format | branch, new layout |
|---|---|---|---|
| session start | 4377 | 4041 | 3889 |
| prompt | 4443 | 3756 | 3587 |
| tool result | 3728 | 3138 | 3211 |
| the same again | 3868 | 3100 | 3189 |
| turn's end | 3304 | 2857 | 3040 |

**Review** (`/Volumes/external/agent-data/reports/2026-12-28/tavs-aligned-titles_review-columns_claude_1056.md`): 0 critical, 1 important, 8 minor. It compared 3,360
titles per shell before and after: formats without columns are the same byte for byte. Repaired in `f94efa3`, each with a test that fails without it:
- **Important:** a session name with a joined emoji (🧑‍💻) made the time-out's reset fail as a whole, because the reset had a stricter rule for its
  title than a render. Now both have the same.
- `{NAME}` in a person's own title was replaced in formats without the new tokens; a number could have been cut without a test noticing; the formats of
  idle stages and of an API error had no test.

**Not adopted:** a name of 255 characters costs about 30 ms instead of 4 to 8 (bounded; hooks have more than that to spare); a folder that is itself called
`{NAME}`; a worker whose plugin folder was removed (its helper is gone too, so it paints nothing).

**Tests:** `aligned-titles.bats` 3 (new), `title-columns.bats` 4. Full run of `f94efa3`, 11:20 to 12:25 at a load of 50 to 115: 1654 good
in the first pass. Of the 33 failures on the branch, each repeated alone, none fails only here: they are time limits and fail on `main` as well. One of
`test_portable_renderer.py` passed on `main` in one of three tries and never here; in ten more rounds on each side it passes and fails on both, always with
the write's time limit (error 60).
**Scope:** 4/4 files, plus `portable_helper.py` and `portable_renderer.py` for the important finding.

**For the board chain:** the app's forced reset refuses U+200D in the same way (`managed-output-entry.swift:106`, `visual-recovery.swift:146`); its render does
not (`terminal-render.swift:68`).

**What did not work:** a run with `TMPDIR=/tmp` fails `eye-modes-unchanged.bats`, here and on `main`: the shorter path changes the title. `timeout` does not
exist on this Mac.

**To clean up later** (nothing deleted): `/tmp/tavs-mut.*`, `/tmp/tavs-*.sh`, `/tmp/tavs-renderer-*.py`, `/tmp/tavs-entry.md`, the scratch folder's `phase5/home.*` and
`phase5/c.*`, `count/board`, `/Volumes/external/agent-data/scratch/tavs/aligned-titles-review-claude-1056/`, and the lists below.

**Next:** Phase 6: Reliable delivery. The numbers for it stand in PLAN.md (Phase 6, step 1) and in the entry of 08:37 ("For Phase 6, measured").
- First checks for the next run: none.

### Phase 4 COMPLETE, the interim landing is live, 2026-12-28 09:33

**Landed:** `28ff33e` on `main` (`--no-ff`), `tavs sync` from the main checkout from 09:30:23 to 09:30:40, all 12 plugin copies equal the source.
**Way back:** the sources of `763ef92` with the present sync (never check out an older `cmd-sync.sh`), as in step 3 of the entry of 24 December in the
main `PROGRESS.md`.

**Full run of `2de3422`:** 1709 good in the first round, 10 minutes. Of the 17 others, each repeated alone, none fails only on the branch.
**Live, 3 minutes after the sync:** `tavs board check` agrees about 6 of 6 sessions that had a hook since; 11 had none yet.
**Scope:** DIVERGENCE: `visual-restrictions-state.sh`, `session-state.sh` and their tests, pulled forward from Phase 6 because G6 did not hold.

**Decision:** the spec names the person's yes for this landing. The lead session took it from their word of 27 December ("input only for sudo") and had
said so twice before. The push is asked for.

**Next:** Phase 5: Columns, steps 3 and 4 (the composer, the tokens, the worker's time-out; described in step 4 of the entry of 2026-12-27 22:45).
- First checks for the next run: `tavs board check` (the spec wants no difference an hour after the sync, so from 10:31 on). A difference that stays:
  compare the record in `~/.cache/tavs/board/` with the terminal's line in `/tmp/tavs/state` and its `/tmp/tavs/turn.*` before any change.
- Sessions that ran before the sync keep their old hook routes until a restart or `/reload-plugins`: there no dialog is tracked and an API error still
  shows as finished. That is expected.

### G6 holds: a hook costs less than on `main`, 2026-12-28 08:37

**The prompt again named the spec "Attention".** Its start condition does not hold (no `~/.cache/tavs/board/`), so the work went on here.

**Counted, not timed.** `/Volumes/external/agent-data/scratch/tavs/aligned-titles/count/` holds a counter: a re-signed copy of `/bin/bash` with a small
library that logs every fork, program and the instructions each process needed. The numbers hardly depend on the load. `prepare.sh <checkout> <name>`,
then `go.sh <rounds> <name> <name>` (a minute); `probe.py` and `steps.py` show the parts of the hook's own shell.

| Hook | programs, branch before / now / `main` | million instructions, before / now / `main` |
|---|---|---|
| session start | 98 / 54 / 88 | 4817 / 3751 / 4338 |
| prompt | 99 / 59 / 89 | 4566 / 3751 / 4203 |
| tool result | 82 / 42 / 74 | 3914 / 3161 / 3473 |
| turn's end | 55 / 28 / 48 | 3512 / 2877 / 3188 |

**What the branch itself adds** per hook: 90 to 110 million instructions in the shell (three more modules to read, the turn's check, the record), and at
a start or a prompt three programs (`git` only at a start, `lockf`, two `mv`). **What pays for it** (`9f117ac`, pulled forward from Phase 6, step 1): the
check that nobody else can write to the folders above a hook's files started one `stat` per folder, 40 to 60 per hook. Now one `stat` looks at all of them.

**G6, measured with `bench3.py <checkout> <main>`** (scratch folder; three benches side by side, pooled), median of the differences to `main`:

| Hook | processor, 30 rounds, deep folders | processor, 15 rounds, folders as deep as the live ones | elapsed, the same 15 |
|---|---|---|---|
| session start | -218 ms | -127 ms | -373 ms |
| prompt | -230 | -142 | -362 |
| tool result | -228 | -146 | -380 |
| the same again | -235 | -151 | -351 |
| turn's end | -136 | -92 | -281 |

The limit is +10 ms. The spec asks for 50 rounds; the middle half of the differences lies far on the good side in both runs, so fewer were enough.

**Two reviews of `9f117ac`** (`/Volumes/external/agent-data/reports/2026-12-28/tavs-aligned-titles_review-one-stat_claude_0836.md` and
`..._codex_0836.md`): 0 critical. Claude compared old and new in 5,784 made-up situations, bash 3.2 and zsh: no other decision. Repaired in `2de3422`: a
stand-in for `stat` that no longer proved the owner check of the shell integration (the one important finding), session ids with an "é" under bash 3.2,
surplus lines of `stat`, two refusals without a test. Four deliberate faults are now all caught. **Not adopted:** a file that appears between the look and
its use is not looked at again. Nobody else can create one in a folder that has just been checked.

**Found: why other tests fail at random with status 139.** Homebrew's bash 5.3, which runs `bats`, crashes in forked children when `LANG` is not set
(300 of 300 children in one run, none with `LANG`; `/bin/bash` never). Described in `docs/BUG_REFERENCE.md`. **For the board chain,** which owns
`tests/run-isolated.sh`: a `LANG` there ends it, but changes the locale all tests see, so it needs a full run of its own.

**For Phase 6, measured** (million instructions per hook of about 3200)
- Python starts four times at about 300 each. An empty `python3 -E` costs 178, `python3 -I -S` 60: `site` alone loads what is installed for the
  person's other projects. The first of the four starts only asks for a capability.
- Reading the settings costs 167 to 173 in every hook: `defaults.conf` 40, `_resolve_agent_variables` 61 (it runs `eval` for every variable).
- `get_time_ms` starts `perl` for 52. The state table is written twice per hook.

**What did not work:** reading the record in one piece instead of line by line (no gain in a real hook, taken back); counting while five test files run
beside it (it ran into its limit).

**To clean up later** (nothing deleted): `/tmp/tavs-oldcheck`, `/tmp/tavs-m`, `/tmp/tavs-micro*`, `/tmp/tavs-crash.bash`, `/tmp/tavs-isolated.*`, the scratch folder's
`count/`, and the lists below.

### The full run is good, the cost of a hook is not, 2026-12-27 22:59

**Full run of `644153e`:** `done` at 22:56, 18 minutes. 1704 good in the first pass, nothing fails only on the branch. Repeated alone, up to three
tries: five of `test_trigger.py` (a time limit of 0.5 s for a hook) fail three times here and on `main`, the others pass on both. Phases 1 to 3
are DONE with it.

**G6 (at most 10 ms more per hook) does not hold as far as one can see.** Three benches side by side, against `main`, 9 rounds together
instead of 50, because a hook took 3 to 8 s; the load rose from 27 to 68 meanwhile. Median of the differences, in brackets the middle half:

| Hook | more processor time, ms | more elapsed, ms |
|---|---|---|
| session start | +56 (25 to 69) | +86 (-21 to 171) |
| prompt | +46 (30 to 51) | +170 (64 to 488) |
| tool result | +12 (-3 to 23) | -61 (-196 to 81) |
| the same again | +24 (17 to 72) | +175 (-81 to 304) |
| turn's end | +11 (-3 to 22) | +69 (-18 to 193) |

Processor time grows with the load too, so on a calm Mac the numbers are smaller; for start and prompt the sign is certain, the size is not.

**Next steps** (they replace steps 1 to 3 of the entry below)
1. Find where start and prompt spend the time before anything lands: count the processes each hook starts here and on `main` (that does not
   depend on the load). Suspects: `git rev-parse` at a start, `lockf` and `mv` of the turn file, `mv` of the record, the second walk through the
   parent processes in `nested()`, reading new modules. For "the same again": the record is put together only to find that it is the same.
2. Measure again with 50 rounds at a load below 30, one bench at a time: three at once load the Mac themselves.
3. When G6 holds, or the person accepts the cost: Phase 4 DONE, then the interim landing as described below.

### Handoff, 2026-12-27 22:45: the repairs are reviewed, the full run is on, the columns are half built

**The prompt again named the spec "Attention".** Its start condition does not hold (no `~/.cache/tavs/board/`, the app is the build
of 3 October), so the work went on here.

**Done**
- Two reviews of `173bdb9..4f82d1f` (`/Volumes/external/agent-data/reports/2026-12-27/tavs-aligned-titles_review-repairs_claude_2213.md` and
  `..._codex_2213.md`): 0 critical. What had to be repaired before the landing is in `a8a87b4`.
- `644153e`: the cost bench ends after a time budget (third argument, seconds) and says how many rounds it measured. The old one ran
  into its limit of 20 minutes and printed nothing.
- `bbba07d`: `src/core/title-columns.sh`, `scripts/measure-title-widths.swift`, `tests/unit/title-columns.bats` (Phase 5, steps 1 and 2). No
  other file uses the module yet, so the landing can take it along.

**Measured with Claude Code 2.1.358** (scratch sessions, `phase2/probe/start3.sh`, events 83 to 122 of `events.jsonl`)

| Situation | What fires |
|---|---|
| A person types a prompt while a subagent's permission prompt is on the screen | `UserPromptSubmit` at once, also in the middle of a turn; the permission prompt stays |
| A subagent that waits for permission is stopped, by `TaskStop` or with Ctrl+X Ctrl+K twice | nothing with its `agent_id`: only the prompt `<task-notification>` whose `<task-id>` is that id, then a `Stop` that no longer lists it |

**Deviation from 4.5 of the spec** ("New prompt: removes all"): a prompt closes the main agent's dialogs and those of the agent it reports as
ended. A `Stop` whose list holds no subagent and no workflow closes all. Otherwise a waiting prompt would lose its red (first row), or a
stopped subagent's would keep it (second row).

**Review findings, repaired** (each with a test): the two rows above; a payload over 1 MB closes nothing while a subagent runs; a subagent's
start or stop during a dialog changes only the record's count, not its time; a prompt older than its session's start counts as a prompt.
**Not adopted:** the gate is not told when the lock finds the hook overtaken (a window of a few milliseconds, at worst the icon after `/clear`);
two hooks that remove one dead record lock at once; a late `permission_prompt` notification (known limit in BUG_REFERENCE); nested sessions on Linux
or below another agent (the same). **For Phase 6:** the repeat of a lost render and the cache worker paint side by side, so a late repeat can
cover a tint; one process should own both.

**Phase 5, measured** over 3605 titles from the 721 real names (`phase5/big.py <checkout>`, 45 s; the names stay outside the repository):

| Column | Apart, menu font | Limit | Ends at most, tab font | Limit |
|---|---|---|---|---|
| project | 0.81 pt | 1 | 218.6 pt | 220 |
| worktree mark | 1.03 | | 233.6 | 235 |
| usage | 1.26 | 5 | | |
| id | 1.17 | 5.5 | | |

Single character widths were not enough (id 9.7 pt apart): the font moves pairs such as `_1` by up to 2 points. The table now holds the kerning
of small letters, digits and `-_./…` in classes. Ten and more subagents (`+10`) push the id by 5 pt, as the spec allows. A title costs about 4 ms
of processor time at a load of 50.

**Tests:** `open-dialogs` 14, `board-record` 15, `true-eyes` 11, `eye-modes-unchanged` 2, `title-order` 1, `title-columns` 3, `test_portable_context.py`: all pass.
**Scope:** Phase 4's repairs touch the planned files, plus `portable_metadata.py` and `turn-state.sh`.

**The full run is faster now.** `verify/verify_lanes.py <commit> [--cost]` splits every file into parts with a root folder each, runs up to three at
once as the load allows, and then repeats each failure up to three times alone, here and on `main` side by side (`+` passed, `-` failed). The
first pass took 20 minutes instead of hours; on `4f82d1f` it had 1685 good and 31 to repeat, many of them on `main` as well (stopped there, because
the commit had changed). `verify/parts.py <checkout> <lanes> <file> ...` does the same for some files. A test sees the same as before: only the
order and the neighbours differ.

**Next steps**
1. Read `/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify/summary-644153e.txt`. Good is a last line `done` and no line `alone:` with
   only `-` for the branch and a `+` for main. Nothing in `verify/pid` and no `done`: start it again:
   `python3 -c "import subprocess; subprocess.Popen(['python3','/Volumes/external/agent-data/scratch/tavs/aligned-titles/verify/verify_lanes.py','644153e'],start_new_session=True,cwd='/tmp',stdin=subprocess.DEVNULL)"`
   Look at the "suspension" tests of `cmd-lock.bats`: they fail under load, once with status 139 (a crash).
2. The cost of a hook (G6), after that run and at a load below 40. Three benches side by side, 17 rounds each, take a minute or two:
   `tests/run-isolated.sh tests/bench/hook-cost.sh /Users/cs/local/code/apps/terminal-agent-visual-signals 17 120`. Each leaves its raw numbers in
   `hook-cost.json` in its root folder: pool them and take the median of the differences. At a load of 60 four rounds gave -3 to +16 ms of
   processor time, too few to judge. If it fails: `tavs_record_write` puts the whole record together only to find that it is the same.
3. Set Phases 1 to 4 to DONE. Interim landing (approved: review, merge, sync without asking; ask before every push): merge `main` into the branch,
   `--no-ff` into `main`, `tavs sync` from the main checkout, `tavs board check` after some minutes and after an hour. Way back: `c344e53`.
4. Phase 5, steps 3 and 4. In `compose_title`: when the format holds a `{TOKEN:N}`, source `title-columns.sh` (only then, other formats pay nothing),
   `tavs_columns_mark` before the tokens are filled in, `tavs_columns_place` after the clean-up with `sed`. New tokens `{PROJECT}`, `{WORKTREE}` (⎇), `{NAME}`
   (`tavs_facts_load`) and `{USAGE}` (`tavs_usage_load`). The worker's time-out (`_tavs_managed_forced_reset "$SHORT_CWD"`) gets the composed resting title
   when the format has columns. Test: `tests/integration/aligned-titles.bats` through the real adapter.
5. Tell the person after the landing that the board chain can start. Its intake has to print `TAVS_HOOK_SOURCE=task:<id>` (no longer `wakeup`).

**What did not work:** waiting for a load below 40 before every part (hours); `read` from a pipe in a measuring loop (one byte per call, 145 s
instead of 45).

**To clean up later** (nothing deleted): `/tmp/tavs-p5-*`, `/tmp/tavs-tc.txt`, `/tmp/tavs-r-*.txt`, the scratch folder's `phase5/`,
`/Volumes/external/agent-data/retained/terminal-agent-visual-signals/codex-review-repairs_2213/`, and the lists below.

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
