# Progress Log — TAVS Hard Lock

> **Newest entry, start here:** [Checkpoint Summary 2026-12-23: a board you can trust](#checkpoint-summary-2026-12-23-a-board-you-can-trust)
> at the end of this file. The plan for that work is the table "Now" in [docs/ROADMAP.md](docs/ROADMAP.md);
> PLAN.md and the header below belong to the finished hard lock of July 2026.

**Spec:** /Users/cs/.claude/plans/i-had-following-thoughts-reflective-naur.md
**Plan:** /Users/cs/local/code/apps/terminal-agent-visual-signals/PLAN.md
**Status:** Phase 0 in progress
**Mode:** Manual (interactive)
**Started:** 2026-07-13

> Prior PLAN.md/PROGRESS.md (fizzy-pebble closeout) archived to
> `docs/_archive/2026-07-13_hard-lock/`.

---

## Phases

### Phase 0 — Baseline
- [x] T0.1 Archived prior PLAN.md/PROGRESS.md; re-baselined both files.
- [x] T0.2 Baseline suite run: Swift 148 tests / 0 failures; bats 68 tests / 0 failures (exit 0). 2026-07-13.

### Phase 1 — Autolaunch cleanup
- [x] T1.1 Uninstall no longer early-returns when the bundle is missing; leftover login
      items, running debug processes, and orphaned mute.state are still cleaned.
- [x] T1.2 Install: removed the dead `security create-keychain /tmp/tavs-build.keychain-db`
      (cert always went to login.keychain-db); now deletes any stale leftover keychain.
      Header comment fixed (app self-registers; script only launches + verifies).
- [x] T1.3 Login-item doctor implemented as shared shell helper
      `src/cli/login-item-doctor.sh`, called from install (post-launch) and uninstall
      (both bundle-present and bundle-missing paths).
      DEVIATION from spec T1.3: no new `--login-item-doctor` Swift flag. SMAppService
      cannot enumerate other binaries' registrations, so an in-app flag adds no capability
      beyond the existing `--reported-status` / `--unregister-login-item` primitives the
      doctor already reuses per binary. Enumeration uses System Events (the documented
      troubleshooting path). Auto-removal restricted to paths containing `.build/`;
      unrecognized entries are surfaced, never deleted.
- [x] T1.4 `tests/unit/uninstall-macos-app.bats` (8 tests: early-return regression,
      orphan mute.state, doctor classification matrix, scan-failure fallback, full flow).
      Suite totals after Phase 1: Swift 148/0 (untouched), bats 76/0.
- [ ] Live verify (move app aside, uninstall, reinstall): deferred to Phase 5 deploy
      (T5.4 reinstalls the app; V10 checks login items) to avoid disturbing the running
      TAVSApp mid-implementation.

### Phase 2 — Shell integration + all-terminal coverage
- [x] T2.1 `src/shell/tavs-shellrc.sh`: interactive+TAVS_STATUS guards (builtins-only,
      case-pattern lowercase match), TTY resolve (zsh $TTY / bash one tty fork),
      registration via `: >|` into active-ttys/, builtins-only lock.state + mute.state
      reads, effective-lock predicate (spec 2.2), lock paint (OSC 104/10/11/1337 + 🔒
      OSC 0 title), soft-mute paint mirroring _tavs_check_mute_state validity rules.
      Paint goes to stdout (rc-sourcing context; hooks-style TTY redirect not needed).
- [x] T2.2 `src/cli/cmd-install-shell-integration.sh` (idempotent fenced block for
      ~/.zshrc + existing ~/.bashrc, --remove strips exactly the fence), dispatcher
      cases in `tavs`, `tavs sync` now refreshes an installed ~/.tavs/shellrc.
- [x] T2.3 mute.state additive PAUSE_BG/PAUSE_FG (resolved visual at write time);
      SCHEMA_VERSION stays 1; writeMuteState resolves the provider internally
      (no call-site churn). Updated 6-line asserts to 8 lines in MuteStateTests.
- [x] T2.4 `tests/unit/shellrc.bats` (14 tests: fence idempotency, zsh+bash paint
      matrix, expiry/grant/non-numeric, soft-mute fail-open, lock-over-mute priority,
      kill switch). Swift MuteStateTests +2 (visual fields, schema pinned).
      Note: zsh resets inherited $TTY when stdin is no terminal; zsh tests assign
      TTY inside the shell, bash tests pass it via env.
- [x] Live: `./tavs install shell-integration` run on this machine (zshrc backup
      created); fence verified in ~/.zshrc and ~/.bashrc. Marginal startup cost of
      the shellrc fast path measured at ~0-10ms (measurement noise floor; user zshrc
      baseline itself is 4.3s). Menu-bar pause paint check deferred to Phase 5 V1-V2.
      Suite totals after Phase 2: Swift 150/0, bats 90/0 expected (76 + 14).
- [x] Fixed pre-existing golden flakiness found en route: baseline-capture.sh now
      isolates TAVS_RUNTIME_DIR (reset golden embeds the dir-icon flag; live registry
      churn drifted it). Separate commit.

### Phase 3 — Lock model, projection, fail-closed shell gate
- [x] T3.1 `LockState.swift`: serialize/read/parse (nil on malformed, D3), effective-lock
      predicate, `LockStateMerge.merged` pure function (manual-max, grant preservation,
      24h cap for unknown transitions).
- [x] T3.2 `hard: Bool?` on TimeWindow + QuietPeriod (nil = absent key, old files parse
      unchanged); parity fixture `valid-hard-flags.json` + test (CLI validator accepts).
      NOTE: `Fixtures/schedule-canonical.json` intentionally NOT changed (round-trip
      tests keep covering the pre-hard shape; hard coverage lives in dedicated tests).
- [x] T3.3 `ScheduleEvaluator.Result.hard`; hardness rules (any enabled hard window
      hardens outside-window mute; matching hard quiet hardens quiet mute; masterPaused
      never hard); `nextTransition` now fires on hard-flips too (lock release while
      still muted would otherwise wait for the 60s heartbeat).
- [x] T3.4 Scheduler: `finishEvaluation` shared tail (config + no-config paths), lock
      merge + grant-aware projection (grant unmutes hard-caused mute only; manual lock
      implies mute via new MuteReason `hard_lock`), `isHardLocked` published, lock/grant
      one-shot timers, runtime-dir FileWatcher with content-change dedupe, write-on-
      change only (no lock.state file on machines that never lock), `togglePause`
      refuses resume while hard-locked. New init params default-derived so existing
      tests stay hermetic; createDefault passes real runtime-dir URLs.
- [x] T3.5 `Broadcaster.broadcastLocked` (paused bytes + OSC 0 🔒 title, documented
      exception), MockBroadcaster extended.
- [x] T3.6 `src/core/lock-state-lib.sh` (read/predicate/atomic-write) +
      `src/cli/cmd-lock.sh` (`lock now [--for]`, `lock status`, duration parser d/h/m,
      merge-max, grant cancel on engage, colors from TAVS_PAUSE_*_DARK) + dispatcher.
- [x] T3.7 Shell gate: trigger.sh stage-0 reads lock.state builtins-only WITHOUT the
      PID gate; mute-gate stage-1 evaluates the predicate first and keeps suppression
      fail-closed; on lock-not-effective the mute verdict is recomputed from scratch
      (incl. PID/version, since stage-0 sets suppression for either cause);
      `_tavs_check_mute_state` (idle worker) checks the lock first.
- [x] T3.8 Tests: LockStateTests (19), SchedulerLockTests (10), ScheduleStore hard (2),
      cmd-lock.bats (15), lock-gate.bats (11, incl. the fail-closed core: dead APP_PID +
      stale heartbeat still suppressed; expiry/grant/malformed release; fail-open
      regression guard). Totals: Swift 181/0, bats 117/0.
- [x] Live verify: `./tavs lock now --for 2m` on this machine → status LOCKED,
      repo trigger.sh suppressed (0 TTY bytes, pending buffered), installed shellrc
      painted `🔒 locked until 21:51` with user's #4A4A4A pause bg. Lock left to
      self-expire. Bug found live and fixed: `[[ ]] &&` as last command of
      `_lock_resolve_colors` returned 1 under the dispatcher's `set -e` (bats sourced
      without set -e, hiding it).
- [ ] App-integrated broadcast paint (all-terminal): Phase 5 after app reinstall.

### Phase 4 — Challenge + gated unlock
- [x] T4.1 `src/core/challenge.sh` (config load with puzzle degradation, spec-2.4 hash,
      first-letter-to-end transform, 3 attempts per kind, stdin prompts so tests can
      pipe answers) + `src/core/challenge-sentences.txt` (40 sentences, lowercase
      words + spaces only).
- [x] T4.2 `tavs unlock [--for 15m|2h30m|rest-of-day]` (interactive preset menu
      otherwise; preserves lock fields, writes grant; clean no-op without a lock),
      `tavs lock set-password [--type both]` (double prompt, 16-byte urandom salt,
      600-mode challenge.conf), top-level `tavs unlock` dispatcher alias.
- [x] T4.3 `_schedule_challenge_gate` in cmd-schedule.sh: resume/add-window/add-quiet/
      remove gated while a hard lock is effective (edit permission only, no grant);
      pause never gated.
- [x] T4.4 `ChallengeVerifier.swift` (hash spec twin, transform, config degradation,
      sentence pools: app has its own embedded pool since puzzles are per-side
      ephemeral) + `TAVSApp --verify-password-hash <salt> <pw>` parity hook.
- [x] T4.5 `ChallengeGate.swift`: NSAlert password (NSSecureTextField) / puzzle /
      both flows with 3 attempts, NSPopUpButton grant-duration picker
      (15m/1h/4h/rest-of-day), NSApp.activate + main-async deferral.
- [x] T4.6 MenuContent: "Lock Now (1h)", "Unlock…" (visible while hard-locked),
      Resume routed through ChallengeGate (passing resumes, no grant);
      Scheduler.lockNow/grantUnlock/togglePause(force:); PreferencesView: per-row
      "🔒 Hard" toggles (false maps to nil so untouched files stay byte-stable),
      saveDraft challenge-gated while hard-locked.
- [x] T4.7 Tests: challenge.bats (19: hash/transform vectors, attempt limits,
      degradation, unlock grant + re-engage, failed challenge leaves lock, schedule
      gating matrix), challenge-parity.bats (6: ascii/empty/unicode/special/long +
      the salt-is-literal-string spec guard), ChallengeVerifierTests (12; hardcoded
      hash vector verified against shasum after an initial WRONG guess, the verify
      rule earning its keep). Totals: Swift 193/0, bats 142/0.
- [x] CLI flows exercised end-to-end through ./tavs by the bats tests (real binary,
      temp runtime). App dialogs (menu unlock, gated preferences save) are user-gated
      visual checks in Phase 5 (V3/V4/V8).

### Phase 5 — Acceptance, docs, deploy
- [x] T5.1 `tests/e2e/hard-lock.sh`: fully isolated 12-step lifecycle, 12/12.
- [x] T5.3 Docs: new `docs/reference/hard-lock.md` (incl. honest-limits section),
      scheduling.md hard flag, macos-menubar-app.md menu tour (Lock Now / Unlock… /
      gated Resume / quit-keeps-lock), cmd-help.sh, CLAUDE.md (key files, docs table,
      quick start, test counts; CLAUDE.md is gitignored by design, updated locally).
- [x] T5.4 Deploy: `./tavs sync` (cache + marketplace + installed shellrc; sync now
      also copies src/core data files so challenge-sentences.txt travels), TAVS.app
      rebuilt from source and reinstalled; login item enabled; doctor clean
      ("Login item OK: /Applications/TAVS.app", "No stale TAVS login items found").
- [x] Live app-integration verified with the NEW app: `tavs lock now --for 2m` →
      runtime FileWatcher picked up the CLI lock within ~1s, projected
      MUTED=true/REASON=hard_lock with UNTIL_EPOCH = lock end, broadcastLocked fired;
      at the expiry epoch the one-shot timer released everything on the second
      (lock.state LOCKED=false WRITTEN at exactly the expiry epoch, MUTED=false).
- [x] Test-infra hardening found by running suites DURING a live lock: liveness.bats,
      emit-osc.bats, schedule-evaluator-parity.bats (atomic add-window would hit the
      challenge gate!), and baseline-capture's _diff_all leaked the LIVE runtime dir.
      All now isolate TAVS_RUNTIME_DIR. Proof: full bats suite 142/0 and golden diff
      6/6 WHILE a live 4-minute hard lock was active.
- [x] T5.2 Final suite totals: Swift 193/0, bats 142/0, e2e hard-lock 12/12,
      e2e scheduling unchanged.
- [ ] T5.5 V1-V10 user-gated visual checklist: awaiting user (see below).

## Checkpoint Summary — 2026-07-13/14 session (discovery → deploy)

**State at checkpoint:** All phases 0-5 complete and committed (11 commits,
`b399843..7855569` + capture commit). Suites green: Swift 193/0, bats 142/0, e2e
hard-lock 12/12, golden diff 6/6. Deployed: TAVS.app rebuilt from source and
reinstalled (login item verified clean), plugin cache + marketplace + ~/.tavs/shellrc
synced, shell integration installed on this machine (~/.zshrc + ~/.bashrc fenced
blocks; zshrc backup at ~/.zshrc.tavs-backup-*). Branch is ~75 commits ahead of
origin/main, NOT pushed. Only V1-V10 (interactive checks, table below) remain.

### What was built (one paragraph)
A hard-lock system layered on the existing mute: `/tmp/tavs-$UID/lock.state`
(fail-closed: no APP_PID/heartbeat, finite expiry always wins, absent/malformed =
unlocked), engaged via `tavs lock now`, menu "Lock Now", or `hard: true` on schedule
rules; challenge-gated unlock (`tavs unlock`, menu "Unlock…") with time-boxed grants
that suspend hard-caused mute only; schedule edits gated while locked; all-terminal
coverage via opt-in shellrc (registers TTY + self-paints at shell open); plus
autolaunch cleanup (login-item doctor, uninstall fix, keychain leak).

### What worked (repeat these)
- **Adversarial plan review before code.** The codex-reviewer pass deleted planned
  machinery (HMAC signing, watchdog, chflags, PATH shims) with the argument "zero
  value against the machine owner". Nothing removed was ever missed.
- **Explicit contradiction check with the user.** Original ask said "new sessions
  cannot be started"; round-1 answer said visual-only. One targeted question settled
  scope permanently (D1) instead of building blocking machinery on a guess.
- **Verify subagent claims by direct reads.** All Explore/Plan file:line anchors were
  spot-checked before design; the parity-test precedent claim was load-bearing and
  real (tests/integration/schedule-evaluator-parity.bats).
- **Empirical shell probes before writing tests.** One-liners revealed: zsh RESETS an
  inherited $TTY when stdin is not a terminal (tests must assign TTY inside the zsh
  invocation); bash passes it through; both set `i` in `$-` with `-i -c`.
- **Live verification on the real machine per phase.** Two bugs that no test caught
  were found this way (see below). Cost: a few brief gray-screen minutes.
- **Running the full suite WHILE the feature's live state is active** (a real hard
  lock engaged). This surfaced 4 latent test-infra leaks in one shot and is now the
  de-facto hermeticity acceptance check for this repo.
- **Contract tests for dual implementations.** challenge-parity.bats pins the shell
  and Swift hash to one spec (incl. unicode + "salt is a literal hex string" guard).

### What did NOT work / failed approaches (do not repeat)
- **HMAC-signed state, watchdog relaunch, chflags, uninstall-blocking:** rejected by
  design (D3). Any key/signature on an owner-controlled machine is forgeable by the
  owner; it adds code, failure modes, and dishonest security claims. If someone
  proposes "tamper-proofing" lock.state again: the answer is in
  docs/reference/hard-lock.md "Honest limits".
- **PATH shims for blocking agent launches:** out of scope (D1) AND structurally weak
  even if scope changes: the repo's own palette-theming `alias claude=...` shadows
  any shim (aliases beat PATH); absolute paths, `command`, `env`, non-interactive
  shells all bypass. If blocking is ever wanted, use agent-side hooks
  (SessionStart/UserPromptSubmit), not shims.
- **A new Swift `--login-item-doctor` flag:** abandoned; SMAppService can only see
  the CURRENT bundle's registration. Foreign/debug registrations are only reachable
  via System Events enumeration (shell) + running the surviving binary with the
  EXISTING `--unregister-login-item` flag.
- **`[[ cond ]] && action` as the LAST command of a sourced CLI function:** silently
  kills the whole `tavs` dispatcher (set -euo pipefail) when the guard is false,
  while bats (sourcing without set -e) passes everything. Symptom was "command
  prints nothing, exit 1". Use if-blocks and explicit `return 0`. (Bug shipped to
  the working tree, caught only by live run; fixed in cmd-lock.sh.)
- **Hardcoding a hash constant from memory in a test:** the SHA-256 vector written
  into ChallengeVerifierTests was wrong. Compute constants (`printf ... | shasum`)
  before committing them. This near-miss was caught pre-run.
- **Tests that isolate HOME but not TAVS_RUNTIME_DIR:** liveness.bats, emit-osc.bats,
  the parity atomicity test, and baseline-capture's `_diff_all` all read the LIVE
  /tmp/tavs-$UID. Consequences observed: fail-open assertions fail while a real lock
  is active; the parity add-window test hits the challenge gate; golden reset bytes
  drift when the live identity registry churns (dir flag 🇧🇬→🇧🇪, same-size diff).
  Rule: ANY test that runs trigger.sh or ./tavs must export an isolated
  TAVS_RUNTIME_DIR. Note baseline-capture has TWO capture paths (_capture_one AND
  _diff_all); fixing one is not fixing both.
- **Plan-mode subagents writing /tmp reports:** blocked by plan-mode write
  restrictions; the global "save report to /tmp" template fails there. Ask plan-mode
  subagents for inline output with a word budget instead.

### Key design decisions (beyond D1-D7 above, all in the spec file)
- lock.state carries NO APP_PID and NO heartbeat: that IS the fail-closed mechanism.
  Every writer sets a finite LOCK_UNTIL (schedule-driven writes cap at now+24h when
  no transition is known; heartbeat refreshes). No indefinite locks exist.
- Writer merge rules prevent the app's rewrite from clobbering CLI state: unexpired
  manual lock keeps the LATER end; unexpired grants always survive; engaging a lock
  cancels grants. Pure function `LockStateMerge.merged` + bash twin in cmd-lock.sh.
- Grants suspend HARD-caused mute only; soft rules unaffected (pinned by
  SchedulerLockTests.testGrantDoesNotAffectSoftMute).
- Manual lock outside schedule mute projects `REASON="hard_lock"` into mute.state
  (new MuteReason case); mute.state also gained additive PAUSE_BG/PAUSE_FG
  (SCHEMA_VERSION stays 1) so shellrc paints without theme resolution.
- masterPaused is NEVER hard; `tavs schedule pause` / menu Pause are never gated.
- Puzzle pools are per-side (shell txt file, Swift embedded array) because puzzles
  are generated+verified ephemerally per side; only the password HASH needs parity.
- Challenge degradation: missing/inconsistent challenge.conf → puzzle. There is no
  configuration state that locks the user out permanently.
- shellrc paints to stdout (rc-sourcing context = terminal), needs no /dev write;
  registration uses `: >|` (builtin); worst case 2 forks (bash), 0 forks (zsh via
  zsh/datetime).
- Scheduler init derives lockStateURL/runtimeWatcher defaults from muteStateURL so
  the 3 pre-existing test constructions stay hermetic and unchanged; production
  passes real runtime-dir URLs in createDefault.
- App writes lock.state only on semantic change (writtenEpoch excluded) so its own
  runtime-dir FileWatcher does not feed back; watcher events dedupe against the last
  read state (active-ttys/pending churn is ignored).

### Open items / next steps (in order)
1. **V1-V10 user-gated checklist** (table below): menu dialogs, multi-terminal
   paint, reboot semantics. Suggested smoke test: two plain terminals,
   `./tavs lock now --for 5m`, watch paint, menu "Unlock…", puzzle, 15m grant.
2. **Push decision:** ~75 commits ahead of origin/main; nothing pushed this session.
3. **Observation, needs user decision:** user.conf sets pause FG == BG (#4A4A4A on
   dark, #837677 on light) → text invisible during pauses/locks. Pre-existing user
   config, deliberately untouched.
4. Possible follow-ups (NOT commitments): wizard step for lock/challenge setup;
   `hard` flag support in `tavs schedule add-window --hard`; Gemini/OpenCode hook
   parity for lock suppression (they already funnel through trigger.sh, so they
   inherit it — untested); light/dark lock colors in lock.state (currently dark
   pause colors only from CLI, appearance-resolved from app).
5. CLAUDE.md is gitignored in this repo by design; its updates live only locally.
   The capture file META-THINKING-CAPTURE.md IS tracked and committed.

### Where to look first (next developer orientation)
- Spec + decisions: /Users/cs/.claude/plans/i-had-following-thoughts-reflective-naur.md
- Product docs: docs/reference/hard-lock.md (start with "Honest limits")
- State machine: src/macos/TAVSApp/Sources/TAVSApp/LockState.swift (merge rules) and
  src/core/lock-state-lib.sh (the same predicate in bash)
- Gate order: src/core/trigger.sh stage-0 → src/core/mute-gate.sh stage-1
  (_tavs_validate_mute_liveness: lock first, then recomputed mute verdict)
- Session methodology record: META-THINKING-CAPTURE.md (failure arcs F1-F4)

## User-gated acceptance checklist (V1-V10)

| # | Scenario | Expected |
|---|---|---|
| V1 | Scheduled hard window begins (app running, 3 terminals open: 1 agent, 2 plain) | All 3 turn gray with 🔒 title within 1s |
| V2 | Open a 4th terminal during the lock | Painted gray + 🔒 at open, instantly |
| V3 | Menu "Resume TAVS" during hard window | Challenge dialog; wrong answer keeps lock; Esc keeps lock |
| V4 | `tavs unlock`, correct answer, pick 15m | All terminals clear; agent signals work; menu shows "Unlocked until …" |
| V5 | Grant expires | Lock re-engages, terminals repaint without user action |
| V6 | `pkill -x TAVSApp` during lock, then open new terminal | New terminal still paints locked; `tavs lock status` says locked |
| V7 | Reboot during a manual `tavs lock now --for 4h` | After login: manual lock gone (D6); scheduled hard window re-engages once the login item starts |
| V8 | `tavs schedule add-window` during lock | Challenge required |
| V9 | `tavs lock now` / menu "Lock Now" | Engages with zero prompts |
| V10 | Uninstall + reinstall app | Exactly one login item, no debug items, doctor clean (programmatic half already verified in T5.4) |

## 2026-10-03: Terminal restoration repair and manual color reset

- Diagnosed the October 2 23:59 pause: the installed app blocked in terminal device opens,
  preventing the midnight unmute. Pause foreground/background pairs intentionally match.
- Added nonblocking terminal I/O, partial-write handling, and a 100 ms caller completion
  deadline. Live testing disproved the initial assumption that O_NONBLOCK alone bounded
  macOS open calls; the outer deadline isolates those kernel stalls. Late opens do not paint.
- Added active-only **Restore Terminal Colors** using OSC 104/110/111. It does not replay
  pending signals, change titles/preferences, or release pauses and hard locks.
- Final Swift suite: **203 tests, 0 failures**. Coverage includes real PTYs, disconnection,
  backpressure, successful partial writes, mixed fanout, wedged-operation deadlines, and
  reset state preservation. Release build and packaged signature verification succeeded.
- Installed the repaired ad-hoc-signed bundle. Original app/settings backup:
  `/Users/cs/.tavs/backups/2026-10-03-restoration/`; source backup is in /tmp.
- Live app PID 16452 wrote MUTED=false, completed a brief CLI pause/resume cycle, and
  continued producing fresh state updates. Schedule and user.conf match their backups
  byte-for-byte. Ghostty PID 961 and Claude sessions were not stopped.
- Four kernel-stalled devices were timeout-pruned: ttys008, ttys021, ttys024, ttys032.
  Kernel-stalled workers can remain until macOS releases those devices. Earlier TAVS
  processes 17081 and 14110 received SIGKILL but remained in macOS exiting state.
- Direct independent source review approved with no actionable findings:
  `/tmp/native-review-tavs-repair-2026-10-03.md`. The external Claude review timed out;
  `/tmp/claude-review-tavs-repair-2026-10-03.md` records that failure, not approval.
- Visual acceptance/menu-click testing remains unverified: Computer Use blocks Ghostty
  and cannot attach to TAVS through the stale LaunchServices registration. User observation
  was requested. No broad settings reset or kernel-device repair was performed.
- Separate existing observation: the schedule directory watcher also sees mute.state
  writes and re-evaluates. Live CPU was 4%; this pre-existing watcher behavior was not changed.
- Code commits: `f965575` (bounded terminal I/O) and `a7d070a` (manual color restore).

### Fresh rebuild and replacement, 14:21 CEST

- Rebuilt release and tests in a new scratch directory:
  `/tmp/tavs-fresh-build-2026-10-03-141647/`. All 203 tests passed again.
- Assembled a fresh app from the new executable and source Info.plist, retaining the icon.
  Ad-hoc signing and strict installed-bundle verification passed.
- Moved the previous installed app intact to
  `/Users/cs/.tavs/backups/rebuild-2026-10-03-141647/TAVS.app` and installed the new bundle.
- Relaunched with the macOS app launcher as a new instance, PID 23998, parent launchd.
  The app is active and login-item registration is enabled. Installed executable and plist
  match the staged bundle; user.conf and schedule.json match the new backups byte-for-byte.
- Ghostty and Claude sessions were kept open. The three older TAVS processes remain exiting
  in macOS; automatic menu inspection still returned procNotFound. No source code changed.

### Controlled stop-all and restart, 16:50 CEST

- Sent SIGTERM to responsive TAVS PID 23998 and retried SIGKILL once for the three
  previously exiting processes. PID 23998 exited; 14110, 16452, and 17081 remained exiting.
- Preserved runtime registry/pending state and settings under
  `/Users/cs/.tavs/backups/restart-2026-10-03-165004/`; no runtime files were deleted.
- Inventoried GUI-backed TTYs by process ancestry: Ghostty PID 961 and Terminal PID 978,
  totaling 24 tabs/panes. Four ordinary shell TTYs lacked registration: 000, 001, 002, 017.
- Refreshed registrations for all 24 before launching one replacement TAVS, PID 89556.
  Confirmed 24/24 registered, no pending OSC files, active state, and enabled login item.
  Configuration and schedule remain byte-identical; terminal applications stayed open.
- Permanent startup discovery still targets agent sessions. An optional preference question
  asks whether to include ordinary shells automatically; no source changes made this turn.
- SIGKILL returning successfully did not remove the old kernel-held exiting records.
  The controlled restart is complete for responsive app instances; full kernel cleanup is not.


## Focus restriction testing decision (2026-10-03)

The operator requires all focus restrictions to stay immediately reversible while testing.
Harder reversal is deferred until every supported restriction and recovery path is validated
and no known unresolved focus-restriction bugs remain. A finite test suite cannot establish
absolute bug-freeness; record actual coverage and remaining limits. Finish the existing live
acceptance checks before considering stronger behavior. This direction does not enable a lock
or change running sessions.
^focus-restriction-testing-decision

Deferred todo:
`/Users/cs/local/code/apps/terminal-agent-visual-signals/docs/todo/tPC17_20261003_gate-focus-restriction-hardening-after-reversible-testing.md`.


## Checkpoint Summary 2026-12-23: a board you can trust

One lead session: discovery, questions to the person, a state fix, two specs. The person's goal is a list of
about 30 session titles that is true, uniform and aligned, then one place that shows who needs them.

### Where things stand

| Piece | Branch | State |
|---|---|---|
| State fix (7 commits) | `fix/true-states`, worktree `/Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals/true-states` | built, two reviews passed, **not merged, not synced** |
| Specs for aligned titles and the menu bar board, roadmap, sample records | `docs/board-specs` (checked out in the main folder) | reviewed, **not merged** |
| The two specex chains | worktrees `aligned-titles` and `session-board` | not created; they need both merges first |

`main` equals `origin/main` (`662125c`). Nothing was pushed, and no live file was changed: plugin copies,
`~/.tavs`, the Ghostty config and `/Applications/TAVS.app` are as before. The two branches merge without a
conflict (`git merge-tree`).

### What was done

1. **Discovery** with eight readers and one checker who tried to refute them. The reports are listed below.
2. **Root cause of the wrong colours.** 25 of 30 live sessions said `processing`, 5 were busy. Claude Code
   fires `SubagentStop` for its own internal agents (the session recap 180 s after a turn, a mod's fork) with
   no start before it, and TAVS read that as "back to work". Details: `docs/BUG_REFERENCE.md` on the branch.
3. **The state fix**, test first, one commit per defect: the guard for a stop while no turn runs; routes for
   `Interrupt` and `StopFailure`; the backslash before the tilde; Python helpers that ignore `PYTHONPATH`;
   `tavs sync` by rename instead of overwriting scripts that hooks are reading.
4. **Two rounds of questions and one single one**; every answer is a decision row in the specs.
5. **Two specs** plus 22 made-up record files as the shared contract, reviewed (4 critical findings, all
   accepted) and rewritten.

### Test status

| Part | Result on the branch | When |
|---|---|---|
| The five new tests | pass; each fails without its fix | per commit |
| `cache-worker` (42 tests) | 40 pass; 2 fail, and fail alone on the old code in the same way | 19:59, load 72 |
| `hook-observations`, `counter-integrity`, `idle-worker-mute`, `managed-background`, `background-intent`, `helper-selection`, `cmd-sync` | all 116 pass | 20:00 to 20:24 |
| `tests/unit/test_portable_helper.py` | 8 of 33 fail, 7 of them on the old code too, by the 100 ms write limit; the eighth passes when repeated and never runs the changed line | 20:32, load 240 |
| `tests/test_title.py` | no result: every test ran into the harness's 5 s limit | 20:30, load 240 |
| The other 21 Bats files, the other Python tests, the Swift suite | **not run** on the final code | |

The Swift sources are unchanged on the branch. What no reviewer has seen: commit `a9b711b` (`tavs sync` by rename),
which came after both reviews, and versions 1.1 and 1.2 of the two specs, which answer the spec review.

### Next steps, in this order

1. **Finish the check of the fix.** Look at `uptime` first. With a load below about 45, run in the background
   `/bin/bash /Volumes/external/agent-data/scratch/tavs/true-states/verify.sh`. It runs only the parts that are
   still open (21 Bats files and all Python tests), one after another, repeats failures alone, compares with the
   old code in the main folder (so run it **before** the merge), waits for a calm Mac for up to 4 hours in all,
   and cleans up after itself. Results: `verify/summary.txt` beside it. Go on when no test fails on the branch
   that passes on the old code, and no part was cut off (`TIME LIMIT`, or fewer results than "of N"). The local
   `.pool.yaml` keeps these tests on this Mac.
2. **Merge both branches** (the person approved "fix, review, roll out" on 2026-12-23):
   ```bash
   cd /Users/cs/local/code/apps/terminal-agent-visual-signals
   git switch main
   git merge --no-ff docs/board-specs -m "Merge branch 'docs/board-specs': specs for aligned titles and the session board"
   git merge --no-ff fix/true-states -m "Merge branch 'fix/true-states': resting sessions no longer show as working"
   ```
   Keep the branches. Pushing publishes: the repository is public. Look at the diff for real names first.
3. **Roll out:** let a reviewer read `a9b711b` first, since it is the tool of the rollout. Then `./tavs sync`
   from `main`. The plugin copies of all five accounts hold `662125c` now (compared file by file). Way back, with
   the old sources but the new, safe sync (never sync from a checkout of `662125c`: its sync overwrites scripts
   that hooks are reading):
   ```bash
   git switch -c way-back main && git checkout 662125c -- src/core src/agents hooks
   git commit -m "Way back: sources before the state fix" && ./tavs sync && git switch main
   ```
4. **Prove it live.** Before the rollout 12 of 35 sessions were wrong (20:20). Rows that are wrong stay wrong
   until their session's next hook, so compare again after some of them had a turn and 4 minutes of rest:
   `python3 -I /Volumes/external/agent-data/scratch/tavs/true-states/compare-states.py` (read-only, 20 s).
5. **Tell the person:** Esc and API errors work in a running session only after `/reload-plugins` or a restart;
   and if they switched the session recap off in `/config` meanwhile, it can go on again.
6. **Push `main`** once the comparison of step 4 is clean (the person's answer). A push to `main` is a release: the
   plugin installs from there. Look at the diff for real names first.
7. **Do the repairs**, each on its own branch with tests and a review, before a chain starts:
   - tests that leak processes: `docs/todo/tPC17_20261214_stop-the-configure-test-from-leaking-spinning-wizard-loops.md`;
   - faster hooks: `helper-selection.sh` asks the app only when the switch file of the board spec (4.4) exists, and
     `tests/run-isolated.sh` sets `TAVS_ORGANIZER_SWITCH` to an existing file. Then `./tavs sync`.
8. **Start the titles chain.** Create its worktree and give the person the start lines (starting a loop is theirs):
   ```bash
   W=/Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals
   git worktree add -b feat/aligned-titles "$W/aligned-titles" main
   git worktree lock --reason "specex chain" "$W/aligned-titles"
   ```
   In a new terminal: `cd` into that folder, `clc` (or `clcd`), then `/specex start` with the full path of
   `docs/specs/aligned-titles_2026-12-23/SPEC.md` in that worktree. The board chain gets its worktree
   (`session-board`, branch `feat/session-board`) after the interim landing at the end of the titles' Phase 4.
9. **While the chains run**, the lead session writes the "Attention" spec from the decisions in the roadmap, and
   reviews and merges. Then breaks and study, other agents, public release.

### Evening Q&A, 21:58 to 22:36

Three more rounds; the person took the recommended answer each time. All answers stand in the specs and the
roadmap. What they changed:

- **Rollout:** `verify.sh` waits through the night (started 22:01, up to 10 hours). When the tests pass: merge, sync,
  prove it live, without asking again. If the Mac is still busy in the morning, `verify.sh touching` runs only
  the parts that use the changed code, without waiting, and the decision rests on those.
- **Tool errors** no longer show in the title, **background work after a turn** is yellow with ⏳, and an automatic
  carry stays orange.
- **The chains run one after the other**, not side by side: the Mac had a load of 200 to 300 all evening.
- **The TAVS app is quit** since 22:13, on purpose: it used 11 % of a core and did nothing. Titles and colours do
  not need it. It comes back at the next login; quit it again until the board is installed.
- **Correction to the notes above:** the 227 `ssh-agent` processes are harmless (16 MB together). Memory goes to 44
  Claude processes (6.2 GB).
- **Measured:** each hook starts the old app twice for a question whose answer is always no. That costs almost no
  CPU, but 0.7 s of waiting each time while the Mac is congested. This is why step 7 comes early.

### What worked (repeat these)
- **Adversarial plan review before code.** The codex-reviewer pass deleted planned
  machinery (HMAC signing, watchdog, chflags, PATH shims) with the argument "zero
  value against the machine owner". Nothing removed was ever missed.
- **Explicit contradiction check with the user.** Original ask said "new sessions
  cannot be started"; round-1 answer said visual-only. One targeted question settled
  scope permanently (D1) instead of building blocking machinery on a guess.
- **Verify subagent claims by direct reads.** All Explore/Plan file:line anchors were
  spot-checked before design; the parity-test precedent claim was load-bearing and
  real (tests/integration/schedule-evaluator-parity.bats).
- **Empirical shell probes before writing tests.** One-liners revealed: zsh RESETS an
  inherited $TTY when stdin is not a terminal (tests must assign TTY inside the zsh
  invocation); bash passes it through; both set `i` in `$-` with `-i -c`.
- **Live verification on the real machine per phase.** Two bugs that no test caught
  were found this way (see below). Cost: a few brief gray-screen minutes.
- **Running the full suite WHILE the feature's live state is active** (a real hard
  lock engaged). This surfaced 4 latent test-infra leaks in one shot and is now the
  de-facto hermeticity acceptance check for this repo.
- **Contract tests for dual implementations.** challenge-parity.bats pins the shell
  and Swift hash to one spec (incl. unicode + "salt is a literal hex string" guard).

### What did NOT work / failed approaches (do not repeat)
- **HMAC-signed state, watchdog relaunch, chflags, uninstall-blocking:** rejected by
  design (D3). Any key/signature on an owner-controlled machine is forgeable by the
  owner; it adds code, failure modes, and dishonest security claims. If someone
  proposes "tamper-proofing" lock.state again: the answer is in
  docs/reference/hard-lock.md "Honest limits".
- **PATH shims for blocking agent launches:** out of scope (D1) AND structurally weak
  even if scope changes: the repo's own palette-theming `alias claude=...` shadows
  any shim (aliases beat PATH); absolute paths, `command`, `env`, non-interactive
  shells all bypass. If blocking is ever wanted, use agent-side hooks
  (SessionStart/UserPromptSubmit), not shims.
- **A new Swift `--login-item-doctor` flag:** abandoned; SMAppService can only see
  the CURRENT bundle's registration. Foreign/debug registrations are only reachable
  via System Events enumeration (shell) + running the surviving binary with the
  EXISTING `--unregister-login-item` flag.
- **`[[ cond ]] && action` as the LAST command of a sourced CLI function:** silently
  kills the whole `tavs` dispatcher (set -euo pipefail) when the guard is false,
  while bats (sourcing without set -e) passes everything. Symptom was "command
  prints nothing, exit 1". Use if-blocks and explicit `return 0`. (Bug shipped to
  the working tree, caught only by live run; fixed in cmd-lock.sh.)
- **Hardcoding a hash constant from memory in a test:** the SHA-256 vector written
  into ChallengeVerifierTests was wrong. Compute constants (`printf ... | shasum`)
  before committing them. This near-miss was caught pre-run.
- **Tests that isolate HOME but not TAVS_RUNTIME_DIR:** liveness.bats, emit-osc.bats,
  the parity atomicity test, and baseline-capture's `_diff_all` all read the LIVE
  /tmp/tavs-$UID. Consequences observed: fail-open assertions fail while a real lock
  is active; the parity add-window test hits the challenge gate; golden reset bytes
  drift when the live identity registry churns (dir flag 🇧🇬→🇧🇪, same-size diff).
  Rule: ANY test that runs trigger.sh or ./tavs must export an isolated
  TAVS_RUNTIME_DIR. Note baseline-capture has TWO capture paths (_capture_one AND
  _diff_all); fixing one is not fixing both.
- **Plan-mode subagents writing /tmp reports:** blocked by plan-mode write
  restrictions; the global "save report to /tmp" template fails there. Ask plan-mode
  subagents for inline output with a word budget instead.

### Key design decisions (beyond D1-D7 above, all in the spec file)
- lock.state carries NO APP_PID and NO heartbeat: that IS the fail-closed mechanism.
  Every writer sets a finite LOCK_UNTIL (schedule-driven writes cap at now+24h when
  no transition is known; heartbeat refreshes). No indefinite locks exist.
- Writer merge rules prevent the app's rewrite from clobbering CLI state: unexpired
  manual lock keeps the LATER end; unexpired grants always survive; engaging a lock
  cancels grants. Pure function `LockStateMerge.merged` + bash twin in cmd-lock.sh.
- Grants suspend HARD-caused mute only; soft rules unaffected (pinned by
  SchedulerLockTests.testGrantDoesNotAffectSoftMute).
- Manual lock outside schedule mute projects `REASON="hard_lock"` into mute.state
  (new MuteReason case); mute.state also gained additive PAUSE_BG/PAUSE_FG
  (SCHEMA_VERSION stays 1) so shellrc paints without theme resolution.
- masterPaused is NEVER hard; `tavs schedule pause` / menu Pause are never gated.
- Puzzle pools are per-side (shell txt file, Swift embedded array) because puzzles
  are generated+verified ephemerally per side; only the password HASH needs parity.
- Challenge degradation: missing/inconsistent challenge.conf → puzzle. There is no
  configuration state that locks the user out permanently.
- shellrc paints to stdout (rc-sourcing context = terminal), needs no /dev write;
  registration uses `: >|` (builtin); worst case 2 forks (bash), 0 forks (zsh via
  zsh/datetime).
- Scheduler init derives lockStateURL/runtimeWatcher defaults from muteStateURL so
  the 3 pre-existing test constructions stay hermetic and unchanged; production
  passes real runtime-dir URLs in createDefault.
- App writes lock.state only on semantic change (writtenEpoch excluded) so its own
  runtime-dir FileWatcher does not feed back; watcher events dedupe against the last
  read state (active-ttys/pending churn is ignored).

### Open items / next steps (in order)
1. **V1-V10 user-gated checklist** (table below): menu dialogs, multi-terminal
   paint, reboot semantics. Suggested smoke test: two plain terminals,
   `./tavs lock now --for 5m`, watch paint, menu "Unlock…", puzzle, 15m grant.
2. **Push decision:** ~75 commits ahead of origin/main; nothing pushed this session.
3. **Observation, needs user decision:** user.conf sets pause FG == BG (#4A4A4A on
   dark, #837677 on light) → text invisible during pauses/locks. Pre-existing user
   config, deliberately untouched.
4. Possible follow-ups (NOT commitments): wizard step for lock/challenge setup;
   `hard` flag support in `tavs schedule add-window --hard`; Gemini/OpenCode hook
   parity for lock suppression (they already funnel through trigger.sh, so they
   inherit it — untested); light/dark lock colors in lock.state (currently dark
   pause colors only from CLI, appearance-resolved from app).
5. CLAUDE.md is gitignored in this repo by design; its updates live only locally.
   The capture file META-THINKING-CAPTURE.md IS tracked and committed.

### Where to look first (next developer orientation)
- Spec + decisions: /Users/cs/.claude/plans/i-had-following-thoughts-reflective-naur.md
- Product docs: docs/reference/hard-lock.md (start with "Honest limits")
- State machine: src/macos/TAVSApp/Sources/TAVSApp/LockState.swift (merge rules) and
  src/core/lock-state-lib.sh (the same predicate in bash)
- Gate order: src/core/trigger.sh stage-0 → src/core/mute-gate.sh stage-1
  (_tavs_validate_mute_liveness: lock first, then recomputed mute verdict)
- Session methodology record: META-THINKING-CAPTURE.md (failure arcs F1-F4)

## User-gated acceptance checklist (V1-V10)

| # | Scenario | Expected |
|---|---|---|
| V1 | Scheduled hard window begins (app running, 3 terminals open: 1 agent, 2 plain) | All 3 turn gray with 🔒 title within 1s |
| V2 | Open a 4th terminal during the lock | Painted gray + 🔒 at open, instantly |
| V3 | Menu "Resume TAVS" during hard window | Challenge dialog; wrong answer keeps lock; Esc keeps lock |
| V4 | `tavs unlock`, correct answer, pick 15m | All terminals clear; agent signals work; menu shows "Unlocked until …" |
| V5 | Grant expires | Lock re-engages, terminals repaint without user action |
| V6 | `pkill -x TAVSApp` during lock, then open new terminal | New terminal still paints locked; `tavs lock status` says locked |
| V7 | Reboot during a manual `tavs lock now --for 4h` | After login: manual lock gone (D6); scheduled hard window re-engages once the login item starts |
| V8 | `tavs schedule add-window` during lock | Challenge required |
| V9 | `tavs lock now` / menu "Lock Now" | Engages with zero prompts |
| V10 | Uninstall + reinstall app | Exactly one login item, no debug items, doctor clean (programmatic half already verified in T5.4) |

## 2026-10-03: Terminal restoration repair and manual color reset

- Diagnosed the October 2 23:59 pause: the installed app blocked in terminal device opens,
  preventing the midnight unmute. Pause foreground/background pairs intentionally match.
- Added nonblocking terminal I/O, partial-write handling, and a 100 ms caller completion
  deadline. Live testing disproved the initial assumption that O_NONBLOCK alone bounded
  macOS open calls; the outer deadline isolates those kernel stalls. Late opens do not paint.
- Added active-only **Restore Terminal Colors** using OSC 104/110/111. It does not replay
  pending signals, change titles/preferences, or release pauses and hard locks.
- Final Swift suite: **203 tests, 0 failures**. Coverage includes real PTYs, disconnection,
  backpressure, successful partial writes, mixed fanout, wedged-operation deadlines, and
  reset state preservation. Release build and packaged signature verification succeeded.
- Installed the repaired ad-hoc-signed bundle. Original app/settings backup:
  `/Users/cs/.tavs/backups/2026-10-03-restoration/`; source backup is in /tmp.
- Live app PID 16452 wrote MUTED=false, completed a brief CLI pause/resume cycle, and
  continued producing fresh state updates. Schedule and user.conf match their backups
  byte-for-byte. Ghostty PID 961 and Claude sessions were not stopped.
- Four kernel-stalled devices were timeout-pruned: ttys008, ttys021, ttys024, ttys032.
  Kernel-stalled workers can remain until macOS releases those devices. Earlier TAVS
  processes 17081 and 14110 received SIGKILL but remained in macOS exiting state.
- Direct independent source review approved with no actionable findings:
  `/tmp/native-review-tavs-repair-2026-10-03.md`. The external Claude review timed out;
  `/tmp/claude-review-tavs-repair-2026-10-03.md` records that failure, not approval.
- Visual acceptance/menu-click testing remains unverified: Computer Use blocks Ghostty
  and cannot attach to TAVS through the stale LaunchServices registration. User observation
  was requested. No broad settings reset or kernel-device repair was performed.
- Separate existing observation: the schedule directory watcher also sees mute.state
  writes and re-evaluates. Live CPU was 4%; this pre-existing watcher behavior was not changed.
- Code commits: `f965575` (bounded terminal I/O) and `a7d070a` (manual color restore).

### Fresh rebuild and replacement, 14:21 CEST

- Rebuilt release and tests in a new scratch directory:
  `/tmp/tavs-fresh-build-2026-10-03-141647/`. All 203 tests passed again.
- Assembled a fresh app from the new executable and source Info.plist, retaining the icon.
  Ad-hoc signing and strict installed-bundle verification passed.
- Moved the previous installed app intact to
  `/Users/cs/.tavs/backups/rebuild-2026-10-03-141647/TAVS.app` and installed the new bundle.
- Relaunched with the macOS app launcher as a new instance, PID 23998, parent launchd.
  The app is active and login-item registration is enabled. Installed executable and plist
  match the staged bundle; user.conf and schedule.json match the new backups byte-for-byte.
- Ghostty and Claude sessions were kept open. The three older TAVS processes remain exiting
  in macOS; automatic menu inspection still returned procNotFound. No source code changed.

### Controlled stop-all and restart, 16:50 CEST

- Sent SIGTERM to responsive TAVS PID 23998 and retried SIGKILL once for the three
  previously exiting processes. PID 23998 exited; 14110, 16452, and 17081 remained exiting.
- Preserved runtime registry/pending state and settings under
  `/Users/cs/.tavs/backups/restart-2026-10-03-165004/`; no runtime files were deleted.
- Inventoried GUI-backed TTYs by process ancestry: Ghostty PID 961 and Terminal PID 978,
  totaling 24 tabs/panes. Four ordinary shell TTYs lacked registration: 000, 001, 002, 017.
- Refreshed registrations for all 24 before launching one replacement TAVS, PID 89556.
  Confirmed 24/24 registered, no pending OSC files, active state, and enabled login item.
  Configuration and schedule remain byte-identical; terminal applications stayed open.
- Permanent startup discovery still targets agent sessions. An optional preference question
  asks whether to include ordinary shells automatically; no source changes made this turn.
- SIGKILL returning successfully did not remove the old kernel-held exiting records.
  The controlled restart is complete for responsive app instances; full kernel cleanup is not.


## Focus restriction testing decision (2026-10-03)

The operator requires all focus restrictions to stay immediately reversible while testing.
Harder reversal is deferred until every supported restriction and recovery path is validated
and no known unresolved focus-restriction bugs remain. A finite test suite cannot establish
absolute bug-freeness; record actual coverage and remaining limits. Finish the existing live
acceptance checks before considering stronger behavior. This direction does not enable a lock
or change running sessions.
^focus-restriction-testing-decision

Deferred todo:
`/Users/cs/local/code/apps/terminal-agent-visual-signals/docs/todo/tPC17_20261003_gate-focus-restriction-hardening-after-reversible-testing.md`.


## Checkpoint Summary 2026-12-23: a board you can trust

One lead session: discovery, questions to the person, a state fix, two specs. The person's goal is a list of
about 30 session titles that is true, uniform and aligned, then one place that shows who needs them.

### Where things stand

| Piece | Branch | State |
|---|---|---|
| State fix (7 commits) | `fix/true-states`, worktree `/Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals/true-states` | built, two reviews passed, **not merged, not synced** |
| Specs for aligned titles and the menu bar board, roadmap, sample records | `docs/board-specs` (checked out in the main folder) | reviewed, **not merged** |
| The two specex chains | worktrees `aligned-titles` and `session-board` | not created; they need both merges first |

`main` equals `origin/main` (`662125c`). Nothing was pushed, and no live file was changed: plugin copies,
`~/.tavs`, the Ghostty config and `/Applications/TAVS.app` are as before. The two branches merge without a
conflict (`git merge-tree`).

### What was done

1. **Discovery** with eight readers and one checker who tried to refute them. The reports are listed below.
2. **Root cause of the wrong colours.** 25 of 30 live sessions said `processing`, 5 were busy. Claude Code
   fires `SubagentStop` for its own internal agents (the session recap 180 s after a turn, a mod's fork) with
   no start before it, and TAVS read that as "back to work". Details: `docs/BUG_REFERENCE.md` on the branch.
3. **The state fix**, test first, one commit per defect: the guard for a stop while no turn runs; routes for
   `Interrupt` and `StopFailure`; the backslash before the tilde; Python helpers that ignore `PYTHONPATH`;
   `tavs sync` by rename instead of overwriting scripts that hooks are reading.
4. **Two rounds of questions and one single one**; every answer is a decision row in the specs.
5. **Two specs** plus 22 made-up record files as the shared contract, reviewed (4 critical findings, all
   accepted) and rewritten.

### Test status

| Part | Result on the branch | When |
|---|---|---|
| The five new tests | pass; each fails without its fix | per commit |
| `cache-worker` (42 tests) | 40 pass; 2 fail, and fail alone on the old code in the same way | 19:59, load 72 |
| `hook-observations`, `counter-integrity`, `idle-worker-mute`, `managed-background`, `background-intent`, `helper-selection`, `cmd-sync` | all 116 pass | 20:00 to 20:24 |
| `tests/unit/test_portable_helper.py` | 8 of 33 fail, 7 of them on the old code too, by the 100 ms write limit; the eighth passes when repeated and never runs the changed line | 20:32, load 240 |
| `tests/test_title.py` | no result: every test ran into the harness's 5 s limit | 20:30, load 240 |
| The other 21 Bats files, the other Python tests, the Swift suite | **not run** on the final code | |

The Swift sources are unchanged on the branch. What no reviewer has seen: commit `a9b711b` (`tavs sync` by rename),
which came after both reviews, and versions 1.1 and 1.2 of the two specs, which answer the spec review.

### Next steps, in this order

1. **Finish the check of the fix.** Look at `uptime` first. With a load below about 45, run in the background
   `/bin/bash /Volumes/external/agent-data/scratch/tavs/true-states/verify.sh`. It runs only the parts that are
   still open (21 Bats files and all Python tests), one after another, repeats failures alone, compares with the
   old code in the main folder (so run it **before** the merge), waits for a calm Mac for up to 4 hours in all,
   and cleans up after itself. Results: `verify/summary.txt` beside it. Go on when no test fails on the branch
   that passes on the old code, and no part was cut off (`TIME LIMIT`, or fewer results than "of N"). The local
   `.pool.yaml` keeps these tests on this Mac.
2. **Merge both branches** (the person approved "fix, review, roll out" on 2026-12-23):
   ```bash
   cd /Users/cs/local/code/apps/terminal-agent-visual-signals
   git switch main
   git merge --no-ff docs/board-specs -m "Merge branch 'docs/board-specs': specs for aligned titles and the session board"
   git merge --no-ff fix/true-states -m "Merge branch 'fix/true-states': resting sessions no longer show as working"
   ```
   Keep the branches. Pushing publishes: the repository is public. Look at the diff for real names first.
3. **Roll out:** let a reviewer read `a9b711b` first, since it is the tool of the rollout. Then `./tavs sync`
   from `main`. The plugin copies of all five accounts hold `662125c` now (compared file by file). Way back, with
   the old sources but the new, safe sync (never sync from a checkout of `662125c`: its sync overwrites scripts
   that hooks are reading):
   ```bash
   git switch -c way-back main && git checkout 662125c -- src/core src/agents hooks
   git commit -m "Way back: sources before the state fix" && ./tavs sync && git switch main
   ```
4. **Prove it live.** Before the rollout 12 of 35 sessions were wrong (20:20). Rows that are wrong stay wrong
   until their session's next hook, so compare again after some of them had a turn and 4 minutes of rest:
   `python3 -I /Volumes/external/agent-data/scratch/tavs/true-states/compare-states.py` (read-only, 20 s).
5. **Tell the person:** Esc and API errors work in a running session only after `/reload-plugins` or a restart;
   and if they switched the session recap off in `/config` meanwhile, it can go on again.
6. **Create the two worktrees** and give the person the start lines (starting a loop is theirs):
   ```bash
   W=/Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals
   for n in aligned-titles session-board; do
     git worktree add -b "feat/$n" "$W/$n" main && git worktree lock --reason "specex chain" "$W/$n"; done
   ```
   In a new terminal per chain: `cd "$W/aligned-titles"`, `clc` (or `clcd`), then
   `/specex start $W/aligned-titles/docs/specs/aligned-titles_2026-12-23/SPEC.md` with the path written out; the same
   for `session-board` with `session-board_2026-12-23`.
7. **While the chains run**, the lead session writes the next spec, "Attention", with its own questions, and
   reviews and merges the chains: titles first. Then breaks and study, other agents, public release.

### What worked (repeat these)

- **Look at the live data first.** Window titles by AppleScript, the state table and the signal files showed
  within minutes that the board was wrong, not only misaligned. No reordering would have helped.
- **A checker who assumes the reports are wrong.** It corrected about 20 claims, among them a layout that would
  have cut off the most important icon in 4 of 10 real tabs.
- **Measuring and drawing in the real font.** A Swift script with CoreText gave widths in points and one picture
  of the options from real sessions. The person decided in one round.
- **Reproducing in an own pseudo-terminal** with a temporary home, never against live sessions.
- **Counter-checks:** each new test was run against the code without its fix.
- **Reviewers of two vendors.** One found the 400 ms refusal, the other the unsafe sync and real numbers on how
  fast API errors come. The spec review found four mistakes that a faithful build would have shipped.
- **Splitting the chains by language** (shell and Python, Swift) with one contract and shared sample files.

### What did not work (do not repeat)

- **Test suites in parallel on a loaded Mac.** Three parts at once plus two reviewers, at a load of 80 to 260,
  gave failures that meant nothing. At 250 even one part alone got through 2 tests in 25 minutes. Run parts one
  after another and wait for a load below about 45 (`verify.sh` in the scratch folder does both).
- **Stopping a script around `run-isolated.sh`.** The runner ends its detached tests when it gets the signal itself,
  but a script around it that is stopped does not pass the signal on, and the tests keep running. Then kill the group
  in `<test root>/pgid`. `verify.sh` does this itself.
- **Earlier forms of the guard:** inside the `subagent-stop` branch the row stays right, but the resting timer
  dies, because the observation is already published. Without the condition "count at most 1" a test with two
  subagents behind a dialog breaks. Deleting the count instead of lowering it can drop a newer one.
- **The matcher `.+` alone** is not enough: a session started with `--agent` passes its name on to internal agents.
- **Routing `Interrupt` to a plain `complete`:** the 400 ms grace period refuses it, and no later hook repeats it.
- **Layout ideas that failed the measurement:** figure spaces (digits are proportional in the menu font), a
  monospace title font (does not reach the menus), an own column for the checkpoint icon (cut off in tabs).
- **First form of the board's record:** one file per session id, written while composing. Stale hooks would
  have written old states, and a branch or `/clear` would have left dead sessions on the board.
- **Trusting a single report.** Wrong at first: `claude agents --json` lists background sessions only (it lists
  interactive ones too), the bell in the title is Ghostty's default (it is set in the person's config).
- **Small traps:** macOS has no `timeout`; zsh-only syntax in a command can trip the delete guard; test folders
  contain a double slash that `$PWD` does not; `git add` refuses `docs/specs/` without `-f`.

### What we learned

- Hooks run the **plugin copies**. Scripts take effect at once after `tavs sync`; new hook routes only when a
  session loads its plugins again (from the docs, not tried).
- A turn ends with `Stop`, `Interrupt` (Claude Code 2.1.335 and later) or `StopFailure`, never with two of them.
- After 60 s green and 180 s purple a resting session gets the state `reset` and white eyes, the look of a new one.
- macOS sorts the Window menu and the Dock menu by title, again at every change: white before 🟥 🟦 🟧 🟨 🟩 🟪 🟫.
- `/Applications/TAVS.app` is the build of 3 October. It lacks the abilities the current scripts ask for, so every
  hook uses the Python helper, and by the source `tavs lock` and `tavs unlock` cannot work (read, not run).
  Installing a new build would therefore move all live hooks to its native writer at once. First the switch from the
  board spec (4.4) must exist and be synced to every plugin copy.
- About 30 % of the end-of-turn renders time out under load (100 ms limit). Cause open: titles spec, Phase 1.
- `python3 -E` also ignores `PYTHONDONTWRITEBYTECODE`. The helper has no `-B` on purpose: without a bytecode
  cache every hook would compile its modules again.

### Decisions

By the person: layout A with two speaking eyes; blue eyes for waiting checkpoints, brown for new and ended
sessions; name column with worktree, else phase or name; the 🔔 goes when the new titles land; the board lives in
the menu bar app, with the unfinished focus features and the native writer switched off; the lead session
writes specs and merges, the person starts the specex terminals; next specs in the order attention, breaks and
study, other agents, public release. All of them were the recommended options.

By the lead, open to a veto: a tool error and an automatic carry get an orange left eye; TAVS writes its own
record per terminal as the board's only source; the general `{TOKEN:N}` syntax; an API error stays red until the
next prompt; other users keep the present default title.

### Open points without an owner

- **In no spec yet:** `src/install/install.sh` merges whole hook entries, so a manual installation from before the
  fix ends up with two `SubagentStop` entries and counts twice (belongs to the release spec). The helper needs an
  `env` that knows `-S` on Linux.
- **Two tests fail at a high load, on `main` too:** "during the idle fade {CACHE} follows the minutes" wants a paint
  within 6 s, and "the session's end ends its timer and every orphan" loses a race with a timer tick.
- **Documents that are wrong:** the local CLAUDE.md names an Obsidian path that does not exist (the project folder is
  `IPC17_terminal-agent-visual-signals`), says "14 hooks" (now 14 events, 17 routes) and describes `active-ttys` and
  `pending/*.osc` as they were before October. The full list is in the report `specs`, section 3.
- **Older TaskNotes** in `docs/todo/`: the leaking configure test has no owner; the `mute.state` loop and the
  session name are in the two new specs.
- **On the person's Mac:** some shells start with an empty entry in `PYTHONPATH`; 227 orphaned `ssh-agent` processes and
  a swap that is nearly full were seen. Nothing of that was touched.

### Evidence

- Reports, `/Volumes/external/agent-data/reports/2026-12-23/`: `tavs-board-discovery_<part>_1600.md` with the parts
  ideas, specs, stuck-state, layout, organizer, prior-art, platform, orchestration and check (**check wins** where they
  differ); `tavs-true-states_review-claude_1710.md`, `tavs-true-states_review-codex_1710.md`;
  `tavs-board-specs_review-claude_1725.md`.
- Pictures: `/Volumes/external/agent-data/scratch/tavs/board-discovery/1600/parent/title-options.png` (they show real
  project names, so they stay out of this public repository).
- Scripts: `verify.sh` and `compare-states.py` in `/Volumes/external/agent-data/scratch/tavs/true-states/`; the
  reproduction and the padding prototype under `/Volumes/external/agent-data/scratch/tavs/board-discovery/1600/`.
