# Progress Log — TAVS Hard Lock

> **Newest entry, start here:** "Handoff 2026-12-24: tests done, the rollout is next", the last section of this file.
> Its background is the section before it, "Checkpoint Summary 2026-12-23: a board you can trust". The plan for that work is the table "Now" in [docs/ROADMAP.md](docs/ROADMAP.md);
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

One lead session, 15:54 to 23:35: discovery, questions to the person, a state fix, two specs. Brought up to date at
the handoff, 23:35. What to read first and the start prompt for the next session: `continue.md` in this folder (not
in git). The person's goal is a list of
about 30 session titles that is true, uniform and aligned, then one place that shows who needs them.

### Where things stand

| Piece | Branch | State |
|---|---|---|
| State fix (7 commits) | `fix/true-states`, worktree `/Volumes/external/agent-data/worktrees/git/terminal-agent-visual-signals/true-states` | built, two reviews passed, **not merged, not synced** |
| Specs for aligned titles and the menu bar board, roadmap, sample records | `docs/board-specs` (checked out in the main folder) | reviewed, **not merged** |
| Repairs: leaking tests, faster hooks | one branch each | not started; after the rollout |
| Titles chain, then board chain | worktrees `aligned-titles`, later `session-board` | not created; after the repairs, one after the other |
| The open tests | `verify.sh`, a process of its own since 23:32 | waiting for a calm Mac, at most 10 hours |

`main` equals `origin/main` (`662125c`), nothing was pushed, and the two branches merge without a conflict
(`git merge-tree`). Unchanged so far: the plugin copies, `~/.tavs`, the Ghostty config, `/Applications/TAVS.app`.
Changed on the Mac: the TAVS app is quit, and the local CLAUDE.md is corrected (the old one:
`/Volumes/external/agent-data/retained/tavs/CLAUDE.md.before-2026-12-23`).

### What was done

1. **Discovery** with eight readers and one checker who tried to refute them. The reports are listed below.
2. **Root cause of the wrong colours.** 25 of 30 live sessions said `processing`, 5 were busy. Claude Code
   fires `SubagentStop` for its own internal agents (the session recap 180 s after a turn, a mod's fork) with
   no start before it, and TAVS read that as "back to work". Details: `docs/BUG_REFERENCE.md` on the branch.
3. **The state fix**, test first, one commit per defect: the guard for a stop while no turn runs; routes for
   `Interrupt` and `StopFailure`; the backslash before the tilde; Python helpers that ignore `PYTHONPATH`;
   `tavs sync` by rename instead of overwriting scripts that hooks are reading.
4. **Six rounds of questions with 21 answers.** They stand in the specs, and those for later in the roadmap.
5. **Two specs** plus 23 made-up record files as the shared contract, reviewed (4 critical findings, all
   accepted), rewritten, and brought up to the evening's answers (version 1.3).
6. **Tools for the rollout:** `verify.sh` with `start-verify.sh` (the open tests) and `compare-states.py` (TAVS's states
   against Claude Code's own list), both tried out.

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
which came after both reviews, and versions 1.1 to 1.3 of the two specs, which answer the spec review and the evening's questions.

### Next steps, in this order

> Step 1 is done and step 4 has a sharper measure since 24 December: the last section of this file has the present list.
> The commands below stay valid.

1. **Finish the check of the fix.** The run is already waiting. Read
   `/Volumes/external/agent-data/scratch/tavs/true-states/verify/summary.txt`:
   - a `done` line at the end of the last run: judge it. **Good** means: no test fails only on the branch, no part was
     cut off (`TIME LIMIT`, or fewer results than "of N"), and only a few tests fail on both codes (about one in
     twenty of a part at most). Many failures on both codes mean **no result**, not a pass: the Mac was too busy.
     Repeat that part at a lower load.
   - no `done` line, and `verify/pid` names a living process: it still waits or runs. Do not merge meanwhile: it
     compares with the old code in the main folder.
   - neither: start it again with `start-verify.sh` beside it. It refuses a second copy. If the Mac is still busy in
     the morning: `start-verify.sh touching` takes the place of the waiting run and tests only the parts that use the
     changed code, without waiting. If that gives no result either, ask the person: roll out on today's evidence, or
     wait. To wait without polling, run this in the background, it ends when the tests do:
     `while kill -0 "$(cat /Volumes/external/agent-data/scratch/tavs/true-states/verify/pid)" 2>/dev/null; do sleep 60; done`
   The local `.pool.yaml` keeps these tests on this Mac.
2. **Merge both branches** (approved: "test tonight, then go live", without asking again):
   ```bash
   cd /Users/cs/local/code/apps/terminal-agent-visual-signals
   git switch main
   git merge --no-ff docs/board-specs -m "Merge branch 'docs/board-specs': specs for aligned titles and the session board"
   git merge --no-ff fix/true-states -m "Merge branch 'fix/true-states': resting sessions no longer show as working"
   ```
   Keep the branches. Pushing publishes: the repository is public. Look at the diff for real names first.
3. **Roll out:** let `claude-reviewer` read `a9b711b` first, since it is the tool of the rollout (possible while the
   tests wait). If it needs a repair, only `tests/unit/cmd-sync.bats` has to run again. Note the time. Then `./tavs sync`
   from `main`. The plugin copies of all five accounts hold `662125c` now (compared file by file). Way back, with
   the old sources but the new, safe sync (never sync from a checkout of `662125c`: its sync overwrites scripts
   that hooks are reading):
   ```bash
   git switch -c way-back main && git checkout 662125c -- src/core src/agents hooks
   git commit -m "Way back: sources before the state fix" && ./tavs sync && git switch main
   ```
4. **Prove it live.** Before the rollout 12 of 35 sessions were wrong at 20:20 and 7 of 35 at 22:57. Rows that are wrong stay wrong
   until their session's next hook, so only rows written **after** the sync count. With the time of the sync, at least
   one hour after it: `python3 -I /Volumes/external/agent-data/scratch/tavs/true-states/compare-states.py 23:40`
   (or `'2026-12-24 08:15'`; read-only, 20 s). **Proven** means: at least 10 right rows written since then, and no
   wrong one in two looks 5 minutes apart. Look closer at a wrong one before you go back: Esc and API errors stay
   wrong in sessions that have not loaded the new routes yet.
5. **Tell the person:** Esc and API errors work in a running session only after `/reload-plugins` or a restart;
   and if they switched the session recap off in `/config` meanwhile, it can go on again.
6. **Push `main`** once step 4 is proven (the person's answer). A push to `main` is a release: the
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

- **Rollout:** `verify.sh` waits through the night. When the tests pass: merge, sync,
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
- **A long test run tied to the agent's session.** Closing the session could end it, and leaving it open would let two
  sessions start the same rollout. `start-verify.sh` gives it a process of its own with a lock.
- **Replacing text between two headings.** "What worked" exists twice in this file, and one commit doubled 280 lines
  (repaired in the next one). Replace exact text that occurs once, and check that taking the change out again gives
  the old file.
- **A way back through the old `tavs sync`.** It is the unsafe one that `a9b711b` replaces. A cold read by a fresh agent
  found this, and nine more gaps in the first handoff.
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

- A push to `main` is a release: the plugin's marketplace entry installs from there.
- The person's `ntfy` messages are set up for turn ends, plugins and specex checkpoints, not for a question or a
  permission prompt that waits in an ordinary session.

### Decisions

By the person, in the afternoon: layout A with two speaking eyes; blue eyes for waiting checkpoints, brown for new and ended
sessions; name column with worktree, else phase or name; the 🔔 goes when the new titles land; the board lives in
the menu bar app, with the unfinished focus features and the native writer switched off; the lead session
writes specs and merges, the person starts the specex terminals; next specs in the order attention, breaks and
study, other agents, public release. In the evening: see "Evening Q&A" above. All 21 answers were the recommended
options.

By the lead, open to a veto: background shells keep a session yellow for at most 30 minutes; TAVS writes its own
record per terminal as the board's only source; the general `{TOKEN:N}` syntax; an API error stays red until the
next prompt; other users keep the present default title.

### Open points without an owner

- **In no spec yet:** `src/install/install.sh` merges whole hook entries, so a manual installation from before the
  fix ends up with two `SubagentStop` entries and counts twice (belongs to the release spec). The helper needs an
  `env` that knows `-S` on Linux.
- **Two tests fail at a high load, on `main` too:** "during the idle fade {CACHE} follows the minutes" wants a paint
  within 6 s, and "the session's end ends its timer and every orphan" loses a race with a timer tick.
- **Documents that are wrong:** the local CLAUDE.md was corrected on the evening of 2026-12-23, among other things its
  order to reinstall the app after every feature, which would now be dangerous. The local AGENTS.md (read by Codex)
  still has the old statements. The full list for the other documents is in the report `specs`, section 3.
- **Older TaskNotes** in `docs/todo/`: the leaking configure test has no owner; the `mute.state` loop and the
  session name are in the two new specs.
- **On the person's Mac:** some shells start with an empty entry in `PYTHONPATH` (harmless for TAVS after the fix), and
  the memory is nearly full. Nothing of that was touched.

### Evidence

- Reports, `/Volumes/external/agent-data/reports/2026-12-23/`: `tavs-board-discovery_<part>_1600.md` with the parts
  ideas, specs, stuck-state, layout, organizer, prior-art, platform, orchestration and check (**check wins** where they
  differ); `tavs-true-states_review-claude_1710.md`, `tavs-true-states_review-codex_1710.md`;
  `tavs-board-specs_review-claude_1725.md`.
- Pictures: `/Volumes/external/agent-data/scratch/tavs/board-discovery/1600/parent/title-options.png` (they show real
  project names, so they stay out of this public repository).
- Scripts: `start-verify.sh`, `verify.sh` and `compare-states.py` in `/Volumes/external/agent-data/scratch/tavs/true-states/`; the
  reproduction and the padding prototype under `/Volumes/external/agent-data/scratch/tavs/board-discovery/1600/`.


## Handoff 2026-12-24: tests done, the rollout is next

Written at 06:36. All Ghostty windows were closed by accident on 23 December at 23:49; the lead session was reopened at
05:36 and worked until this entry. Nobody else had taken over the work.

### Where things stand

| Piece | State |
|---|---|
| State fix, `fix/true-states`, 8 commits, last one `904dd67` | tests good, every commit up to `a9b711b` reviewed, **not merged, not synced** |
| Specs, roadmap, samples, `docs/board-specs` | **not merged** |
| `tests/unit/cmd-sync.bats` on `904dd67` | waits for a calm Mac since 06:34 as a process of its own, at most 3 hours; result in `verify/sync-tests.txt` |
| `main`, GitHub, plugin copies, `~/.tavs`, Ghostty config | unchanged (`662125c`) |
| TAVS app | off, on purpose |

### What was done

1. **The night's test run is good.** It started at 23:53, four minutes after the windows were closed, and ended at 23:58
   at a load of 18 falling to 4: all 21 open Bats files pass; two tests failed once and passed alone. Python: 598 pass,
   2 fail; one fails on the old code too, the other (`test_states_return_immediately[reset]`, a time limit) passed twice
   alone.
2. **`cache-worker` again, at a load of 34:** 42 of 42. Yesterday's two failures were the load.
3. **Review of `a9b711b`** (`/Volumes/external/agent-data/reports/2026-12-24/tavs-sync-by-rename_review-claude_0610.md`): approved, "can be run
   now". One finding was a mistake of that commit: a sync started from a plugin copy used to fail and would now have
   spread that copy's files to all accounts.
4. **Repaired, test first, `904dd67`:** `tavs sync` refuses to start from a plugin copy. Its test fails without the guard
   and passes with it; the run of the whole file was cut off after 8 of 22 (all 8 pass), hence the waiting run.
5. **CLAUDE.md** no longer recommends copying files into a plugin folder by hand.

### Next steps

1. Read `/Volumes/external/agent-data/scratch/tavs/true-states/verify/sync-tests.txt`. Good is `ok=22 not_ok=0 of 22`. No `done` line and
   no process in `sync-tests.pid`: start `start-sync-tests.sh` beside it again.
2. Merge both branches, commands in step 2 of the entry before. Then, in the main folder on `main`, `./tavs sync`;
   **read its exit code** (the guard for linked files ends without a message) and note the time. Compare a few files of
   each account with `cmp`.
3. **Prove it live**, at least one hour later: `python3 -I
   /Volumes/external/agent-data/scratch/tavs/true-states/compare-states.py '2026-12-24 HH:MM'` with the time of the sync. **Proven** means: "shown as
   working, but rests" is 0 in two looks 5 minutes apart, with at least 10 right rows written since the sync. The other
   direction, "busy, but shown otherwise", is not what this fix repairs: 4 of 40 before the rollout. If it is clearly
   higher afterwards, look at the new guard in `trigger.sh` first.
4. **Ask the person before the push.** On 24 December they said again that pushing needs their yes.
5. The two repairs of step 7 above (leaking tests, faster hooks), and with the second one what is left of the review:
   copy modules before entry points and `hooks.json` last (F2), a message when the guard for linked files stops a run
   (F3), refuse a folder as a destination (F5), test `portable_helper.py` too (F6), and take the manual copies out of
   `docs/reference/development-testing.md` and `docs/troubleshooting/overview.md` (F7).
6. Steps 8 and 9 above: the titles chain, meanwhile the spec "Attention".

### What worked

- **Detaching long runs from the session.** It survived the closed windows and used the calm that followed.
- **Waiting for calm.** The same tests that failed all evening passed within five minutes at a low load.
- **A review of the tool before using it.** It found the one way in which the safer sync was worse than the old one.
- **Measuring in both directions.** Mixed together, the live check would have called a good rollout a failure.

### What did not work

- **A time limit of 110 s for a whole test file:** the load rose from 35 to 180 within minutes and cut the run off.
  `when-calm.sh <command>` waits first (load below 40, 30 % of memory free, twice in a row).
- **Tying a waiting run to the session again**, on the morning after that lesson. Use the `start-….sh` scripts.

### Rules from the person since 24 December

Before heavy work look at `uptime` and `memory_pressure -Q`; wait while the load is above 40 or less than 30 % of memory
is free; one heavy job at a time; at most two subagents at once. Pushing, sending, deleting, restarting and
spending need a new yes. Merge and sync were approved on 23 December ("test tonight, then go live").


## Lead session of 2026-12-24, from 06:44: waiting for calm, repairs and the Attention draft

Written at 07:10, while the rollout waits. The load has been between 155 and 450 since 06:44, all of it from other
sessions; no process of ours is left over from tests.

### Where things stand

| Piece | State |
|---|---|
| Rollout (steps 1 to 4 of the entry before) | waits for `cmd-sync.bats`; nothing merged, synced or pushed |
| Repair "leaking tests", branch `fix/leaking-tests`, 2 commits | built test first, its own tests pass; review running; full suites open |
| Repair "faster hooks" and the rest of the sync review, branch `fix/faster-hooks` (on top of the state fix and the first repair) | the switch is committed (13 of 13 in `helper-selection.bats`); the new sync order, messages, tests and docs are written but **not committed, because their tests have not run yet** |
| Spec "Attention", `docs/specs/attention_2026-12-24/SPEC.md` | draft, review running |

### What was found

- **The commit `904dd67` had no review**, although the handoff said the last unreviewed one was approved: it came after
  that review. Read by this session, which did not write it: no fault found.
- **The configuration wizard cannot finish on macOS**, on `main` too: step 5 dies on bash 4 syntax, and the faces step
  offers an empty list. Not repaired; it belongs to the public release. `docs/BUG_REFERENCE.md` has the details.
- **`configure.sh --reset` without input deleted the configuration.** Repaired with the leaking tests.
- **`tavs sync` never copied the wizard and the StatusLine bridge.** In 5 of 10 plugin copies they are older than `main`.
  Repaired with the second repair.
- **Before the push:** the branches name one more private project of the person (the loop board) and a path in it. The
  other private tool is named publicly already. Session ids in the samples are made up.

### What worked

- **Repair the harness before the test that hangs.** The failing run of the wizard test left nothing behind.
- **Asking what happens at every prompt, not only the first.** That is how the wizard's two old faults came up.

### What did not work

- **Running single tests at a load above 300.** One was cut off by its time limit, and even a process list took two
  minutes. Below about 200 single tests still gave clear answers.
- **A heredoc inside a heredoc with the same end marker,** and wrapping old paragraphs by script. Both were undone at once;
  write edit scripts with their own marker and touch only your own text.

### Rollout, 24 December 08:18 to 08:21

1. **The open test passed.** The load never fell below 150, so the person allowed the 22 tests of `cmd-sync.bats` one at a
   time: `ok=22 not_ok=0 of 22`, each on its first try, at a load of 400. Script: `sync-tests-one-by-one.sh` beside
   `verify.sh`.
2. **Merged** `docs/board-specs` (`042c851`) and `fix/true-states` (`479cd21`) into `main`. Code and tests on `main` equal the
   tested branch.
3. **Synced** from `main`, 08:19:31 to 08:20:33, exit code 0, ten copies. `compare-copies.sh main` (new, beside `verify.sh`)
   finds every copy equal to `main`, apart from three files that `tavs sync` does not copy yet: the wizard's helpers, the
   StatusLine bridge and `user.conf.template`. The second repair adds them. No leftovers.
4. **Before the rollout, 08:19:** 1 session at rest shown as working, 4 busy ones shown otherwise, 23 right, 7 just changed.
5. **Live hooks work with the new files:** 14 observations in the first half minute.
6. The live check runs at 09:22 and 09:27, result in `verify/after-sync.txt`. **Not pushed.**

### Both repairs, 24 December until 08:25

- **`fix/leaking-tests`** (4 commits): reviewed, 2 important findings, both reproduced and repaired. The important one: a helper
  command in a session of its own survived an interrupted run, which the old code did not allow.
- **`fix/faster-hooks`** (contains the first): approved by its review, its 5 findings repaired. `tavs sync` now copies each
  Python module after those it imports. Every new test failed on the code without its fix.
- **Full suites:** `start-verify-repairs.sh` in `/Volumes/external/agent-data/scratch/tavs/repairs-verify/` waits for a calm Mac, at
  most 20 hours, and compares with `fix/true-states`. Result in `summary.txt` there. **Not merged before it is good.**
- **Spec "Attention":** reviewed (21 findings, all adopted), merged into `main` with the other specs.
- **For the public release:** other users keep their old plugin copy while the version stays 3.0.0, so a push alone reaches
  nobody who has TAVS installed. `interactive_pick` in `cli-utils.sh` asks forever at the end of its input, like the wizard did.

### The rollout is proven, 24 December 09:27

| Look | At rest, but shown as working | Busy, but shown as resting | Right rows written since the sync |
|---|---|---|---|
| 08:19, before the sync | 1 | 4 | |
| 09:22 | **0** | 5 | 26 |
| 09:27 | **0** | 3 | 30 |

The goal was 0 in two looks with at least 10 right rows. **The second column is not a fault:** each of the sessions looked at
had ended its turn and still ran a background command, two of them for more than an hour, and one was the lead session itself.
Claude Code calls that `busy`. TAVS has no picture for it yet; the titles bring 🟨 ⏳. The spec's live check would have
reported these sessions as errors; corrected (version 1.5).

Next: ask the person about the push of `main`.

### Push and both repairs live, 24 December until 10:15

1. **Pushed** `main` (`4405bed`) at 10:06 after the person's yes. The name of one private tool in the specs is known and accepted.
2. **Full tests of both repairs, 09:14 to 09:33, load 16 to 68:** nothing fails only on the branch. All Bats files pass; three had one
   failure each that passed alone, and the three whole files passed on a second run. Python: 601 pass, 2 fail (time limits
   that fail on the old code too, where 7 fail). No process was left behind.
3. **Merged** `fix/leaking-tests` (`d0e34c4`) and `fix/faster-hooks` (`f3d5f3e`), **synced** 10:07:15 to 10:07:22, exit code 0. All ten
   copies equal `main` without an exception, for the first time.
4. **Live, 10:07:** 34 of 34 sessions right, none wrong in either direction.
5. **Measured:** choosing the helper takes a hook 41 ms instead of 63 ms (median of 15 runs in turn, load 41).
6. **The titles chain is ready:** worktree `aligned-titles`, branch `feat/aligned-titles`. The person starts it.

**What did not work:** a measuring script whose shell variable Perl replaced by nothing. It printed two equal, plausible times (7 ms)
for a command that had failed. Print what was measured beside the time; here the missing helper name gave it away.

**Cleanup list** (nothing deleted, needs the person's yes): the worktrees `true-states`, `leaking-tests` and `faster-hooks` once
both repairs have run for a few days; the review copies in
`/Volumes/external/agent-data/retained/terminal-agent-visual-signals/review-leaking-tests_claude_0655/` (17 MB).

### Next steps

1. The person starts the titles chain; at the end of its Phase 4 the lead session reviews, merges and syncs (needs a yes).
2. Then the worktree `session-board` and the board chain, after it "Attention".
3. The lead session writes the specs "Breaks and study", "Other agents" and "Public release" in that order.


## Lead session of 2026-12-27, 16:28 to 16:59: the titles chain has started

The person asked for automated work, with their input only for sudo commands. So the lead session builds the titles chain itself.
Pushes are still asked for. The chain's own log has the details:
`docs/specs/aligned-titles_2026-12-23/PROGRESS.md` on `feat/aligned-titles`, in the worktree `aligned-titles`.

- **State found:** `main` = GitHub, all plugin copies equal `main` (12 now, the account `.claude-oc` is new), 10 of 11 sessions shown right, one
  busy but shown as resting. The Mac had restarted on 25 December, which started the TAVS app again; it is quit again.
- **Done:** plan with 8 phases; Phase 1's facts and code (`7989631`); the design of Phase 2.
- **Found:** a subagent's API error turns the whole session green today and resets its subagent count (repaired by Phase 2). Claude Code
  covers TAVS's title only in the window in front. Renders time out while they prepare, not while they write.
- **Open:** the full test run of Phase 1. It was stopped at a memory alert.

**Next:** the "Next steps" of the newest entry in the chain's log. Nothing was merged, synced or pushed.


## Lead session of 2026-12-28, 08:14 to 09:33: the titles' interim landing is live

Phases 1 to 4 of the aligned titles are merged (`28ff33e`) and synced to all accounts (09:30). Titles look as before.

- **New:** an open question or permission prompt keeps its colour, a subagent's API error no longer ends the turn, a short turn's end is no longer
  refused under load, and every terminal has a record in `~/.cache/tavs/board/`. `tavs board check` compares the records with Claude Code.
- **Hooks are faster:** 0.3 to 0.4 s less waiting and about 0.1 s less processor time each, at a load of 40. One `stat` replaces 40.
- **The board chain can start** (worktree `session-board`, branch `feat/session-board`, from this `main`). For it: the app's intake has to print
  `TAVS_HOOK_NESTED` and `TAVS_HOOK_SOURCE=task:<id>`, know the events `Interrupt`, `StopFailure` and `PostToolBatch`, and the runner needs a `LANG`
  (`docs/BUG_REFERENCE.md`, status 139).
- **"Attention" cannot start yet:** its spec wants the finished titles and the installed board app.

**Next:** Phase 5 of the titles. Nothing was pushed.


## Lead session of 2026-12-29, 16:55 to 18:03: the titles are complete, the board chain has begun

- **Aligned titles:** the final check of the whole spec is good, every goal measured again; its status is `complete`. Log:
  `docs/specs/aligned-titles_2026-12-23/PROGRESS.md`.
- **Session board:** planned (6 phases, order 2, 3, 1, 4, 5, 6), Phase 2 built and measured. Its review asks for five repairs, which are the next step. Nothing of it is
  merged or installed. Its log is on `feat/session-board`, in the worktree `session-board`: `docs/specs/session-board_2026-12-23/PROGRESS.md`.
- **"Attention" still cannot start:** it needs the installed board app (the board chain's Phase 6).
- **Disk:** the internal drive had 3.4 GB left at 16:57. 2,485 old test folders were deleted with the person's yes (1.2 GB); new ones move to the external drive.
- **Not pushed:** `main` and the title branch, the question is open.

**Next:** the "Next steps" of the newest entry in the board chain's log.
