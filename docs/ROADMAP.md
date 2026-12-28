# Organizer and reversible focus roadmap

Last Updated: 2026-12-28 (Europe/Vienna)
Version: 1.58

## Now: a board you can trust (2026-12-23)

Goal: the colour is true, the titles line up, and one place shows who needs you. Findings and
measurements: `/Volumes/external/agent-data/reports/2026-12-23/tavs-board-discovery_*_1600.md`.

| Order | Piece | Where | State |
|---|---|---|---|
| 1 | True states: resting sessions no longer show as working | merged | live since 2026-12-24, proven after an hour |
| 2 | Repairs: tests that leak processes, hooks that no longer ask the old app | merged | live since 2026-12-24; a hook chooses its helper in 41 instead of 63 ms |
| 3 | [Aligned titles](specs/aligned-titles_2026-12-23/SPEC.md) | own specex chain, worktree `aligned-titles` | built, two interim landings live; the layout is switched on at the final landing |
| 4 | [Session board in the menu bar](specs/session-board_2026-12-23/SPEC.md) | own specex chain | spec reviewed; starts after phase 4 of the titles |
| 5 | [Attention](specs/attention_2026-12-24/SPEC.md) (decisions below) | own specex chain | spec reviewed; starts after 4 |
| 6 | Breaks and study: a break after X hours of work, pomodoro, a study set or a small task while agents work | spec to be written | after 5 |
| 7 | Other agents: Codex CLI with real hooks, the Codex app, Gemini, on the same board and titles; OpenCode's bridge names itself (it counts as Claude today) | spec to be written | after 6 |
| 8 | Public release: changelog, themes and sharing, README, the repository name `tavs`, a new version, clean upgrades of manual installs, a wizard that can finish on macOS (it stops at step 5, and its face list is empty) | spec to be written | after 7 |

**Decided for "Attention"** (the person, 2026-12-23):

- **Seen:** a finished session counts as seen when its window was in front for 3 seconds. Green stays until then and
  turns purple afterwards. Only the menu bar app can watch the focus, so it must run.
- **Notifications:** one Mac notification when a question, a permission prompt or an API error has waited 5 minutes
  and its window was not looked at. A click opens the window. Nothing for finished turns or checkpoints: those
  already have the person's own channel.
- **Jump:** a TAVS command goes to the session that has waited longest. A Hyper key in BetterTouchTool calls it, and
  agents and scripts can use the same command.
- **Waiting time** shows only on the board, never in a title.

The person chose this order on 2026-12-23. Waiting without a place yet: analytics over sessions, an open
status standard with add-ons, faces per tool, the crab face, menu bar shapes per agent, a prerequisite
task before coding, a hard lock that is harder to undo (parked until every restriction is proven
reversible), and the paused [organizer](specs/tavs-priority-discovery_2026-10-04/SPEC.md).

## Earlier work

The prompt cache signal is merged and synced: the `{CACHE}` title token and a three-stage tint for
large Claude Code sessions, read from claude-statusband's signal file per session, with the idle
worker as the clock between hooks. Workflow checkpoints are merged and synced too: the signal's
`checkpoint` field tints and titles a checkpoint that waits for the person (`🔖`), one with open
questions (`❔`) and an automatic carry (`⏩`) until the person acts, the final one by its icon alone,
and a question dialog is permission's question variant with its own colour and icon.

Linux ordinary signaling now carries scoped schema-2 identity through the existing helper path.
Native schema-1 records and keys keep their semantics. Focused format/dispatch checks pass;
real Linux startup/PTY/kernel acceptance awaits operator-started Docker after current jobs finish.
The organizer and selective focus remain macOS/Ghostty features.

Successful legacy resets now retire their exact global effect records under the output lock.
Fresh hooks clear owed palette/foreground restrictions before applying current style; automatic
background retries then preserve the completed palette. Failed output/completion stays retryable.
Nine focused Swift cases and the release build pass; targeted Python cases pass. Broader suites
still fail; native acceptance remains open. Native/portable paths reuse the existing record format.

Native record reads now use a size-informed buffer with unchanged total-size, EOF and trust
checks. Six reader tests pass; the 141-test run retains four deadline failures. Earlier debug/release
full suites also fail. Measured host load was about 80 on 12 logical CPUs; attribution and
controlled native acceptance remain open. No writer budget was widened.

Current tool-error restoration retries one helper error, with fresh context checks and no retry
for stale delivery. Synthetic triggers report rendering failures; ordinary hooks retain success.
Managed29 and intent19 pass. Full Swift664 retains one stale/unavailable mismatch; source and
required native acceptance remain incomplete. The earlier missing restore is not attributed.

Managed helpers now expose private fixed failure-stage/category diagnostics. Worker acceptance
requires returned rendering and actual PTY color, with Bats records retained for failures.
660 Swift/177 portable tests and release pass. Historical delivery failures remain unassigned;
Caller bounds are checked; native preparation and historical missing restoration need follow-up.
Native writer timeouts now carry nonblocking synchronized boundary labels. Connected59 tests
and release pass; full661 retains four old preview-cleanup assertions. Preparation is located
in one earlier masked-focus failure; its nested cost/cause remains open.
Ready native results now recheck the original caller deadline. Three deterministic controls,
664 Swift tests, connected62, release and four helper checks pass; old cleanup cause remains open.
Portable parents now check ready/read/decoded packets within the original deadline, including
parse errors. Portable182 pass; fresh Swift664 has two preparation/read assertions and Bats2/4.
Passing controls do not explain those retained failures. Child cleanup and byte-count rules remain.
Native/Linux/headless/palette acceptance and final reviews remain open.

Native scheduling and Darwin CLI lock mutations now share a fresh read/merge/replace mutex.
The watcher retains the accepted projection snapshot, so subsequent grants trigger evaluation.
The CLI requires the matching headless helper and acquires after a challenge. Verification:
658 Swift and 29 CLI checks pass; final release passes. Four failures in broader background
checks remain unattributed despite passing focused controls. Non-Darwin serialization, storage
trust, native/Linux/headless/palette acceptance and final provider reviews remain open.

Native mute projection now uses trusted bounded I/O and private atomic replacement. Startup
repair preserves pending cleanup through failures and reconciles safely repaired unknown state
once. Eight new cases and 651 Swift tests pass; release/helper checks pass. GUI/CLI merge races,
portable/shell trust, Linux/headless/palette work and physical Ghostty acceptance remain open.

Scheduler lock-state reads now distinguish trusted absence from unavailable storage and preserve
pending work through failure/repair. Checked atomic writes commit private bytes; watch/heartbeat
repair stays within existing scheduling. Nine new cases, 643 Swift tests, final external release
and 25 helper checks pass. GUI/CLI merge serialization and live acceptance remain.

Native recovery-marker trust now covers reads, revision capture/matching and atomic writes.
Three regressions plus all 634 Swift tests, release and 25 isolated marker/background checks pass.
Unsafe paths are preserved; trusted malformed content remains repairable. GUI/CLI lock merge races,
portable/shell trust and required native/Linux acceptance remain open.

Native managed storage/policy/output now reject unsafe directory ownership, writable permissions
and user-linked ancestry. Existing safe roots and macOS system temp aliases remain supported.
Twelve regressions, 631 Swift tests, release and 19 helper checks pass. Remaining trust work covers
Scheduler, portable and shell consumers; native/Linux acceptance stays open.

Organizer record reads now stop before retrying an interrupted or partial syscall after the
original deadline. Three regressions, 619 Swift tests and the release build pass. Earlier suite
timing failures remain unattributed; Linux, storage trust and physical Ghostty acceptance stay open.

Existing Gemini/OpenCode/unknown ordinary contexts can now publish the observations needed for
synthetic idle/error updates in native and portable readers. Exact stale-context checks remain.
Automatic focus still recognizes only the agreed Claude/Codex events; other-provider coverage is
explicitly unavailable for automatic attention. No richer hooks or provider integration was added.
Native deployment, Linux ordinary support and physical Ghostty acceptance remain separate work.

Enabled quiet rules now require both selected-kind bounds in Swift and the CLI. Preferences
explains missing values; disabled drafts and existing range semantics are preserved. Scheduler
rejection is visible and does not rewrite configuration. Resume retains empty-window bootstrapping
but rejects other invalid rows without saving. Isolated native/shell parity verifies these paths.

Scheduler projection failures now retain transition/paint retry state and expose storage failure.
Successful required writes gate broadcasts and heartbeat retries; existing timers continue.
Direct grants report durable acceptance independently of later mute failures. Thirteen regressions
include an owned-PTY paint after storage repair. Broader reader trust and native acceptance remain
open; no new transaction framework or retry timer was added.

GUI recovery now settles canceled focus leases from actual per-target outcomes before showing
the report. Failed or unconfirmed targets remain retryable; late reports preserve replacement
leases and fresh ordinary output. Owned-PTY regressions verify the change without altering output
deadlines or renderer semantics. Independent headless bookkeeping and physical acceptance remain
open.

The current work follows the [agreed SPEC](specs/tavs-priority-discovery_2026-10-04/SPEC.md)
and [implementation progress](specs/tavs-priority-discovery_2026-10-04/PROGRESS.md).

Preview/Manual/Automatic effects now validate a fresh native ID/TTY mapping after colors and
before binding capture. Snapshot queue/subprocess work is bounded separately from device output.
Moved panes remain eligible; missing/ambiguous mappings and query failure cannot authorize new
effects. Recoverable leases and logical cues survive query failure. Owned-PTY regressions cover
these paths and producer exit ordering. Physical Ghostty acceptance remains pending.

Schedule startup/reload now validates decoded rules before evaluation, preventing an observed
malformed-time trap. Rejection is visible, files stay intact and a valid replacement is accepted.
Three regressions and all 573 isolated Swift tests pass. Other current review findings, Linux
ordinary compatibility and native Ghostty acceptance remain open.

Core hooks now share a Bash/zsh helper selector and use the portable ordinary backend when the
native capability pair is unavailable. Adapter intake retains that choice across exec without
leaking the private cache into later children. Copied plugin roots work independently; sync reports
portable ordinary support separately from native controls. An owned macOS PTY verifies routed
intake, observation and current render. Recovery remains native-only. Standalone shell resource
delivery is now connected through the same selector. Install/sync ship adjacent dependencies
independently of the checkout. Owned Bash/zsh PTYs verify registration without paint and retain
suspension; loader-function cache and bare-path regressions pass. Linux runtime checks and physical
Ghostty acceptance remain open.

Continuing Manual/Automatic updates now resolve configured colors afresh once per update.
Changed recipes use existing exact lease retirement; unchanged recipes keep healthy IDs.
Unavailable lookup clears old focus while preserving captured sets and cues. Owned-PTY tests
cover dark/light changes, global masking, failure recovery and blocked renewal cancellation.
Identical in-flight catalogue polls now preserve preparation while refreshing coverage; actual
bindings, emphasized sets and cues still invalidate it. Heartbeats start after preparation and
stale catalogue coverage refuses paint. Five regressions and all 570 isolated Swift tests pass.
Visible native readability and the separate intermittent initial-paint diagnosis remain pending.
The initial-paint fixtures now preserve original writer outcomes and monotonic stage timing;
successful paths await cleanup completion. Two recovery revision fixtures use a publication
barrier outside the device budget while retaining full recovery and obsolete-output rejection.
All 570 Swift tests pass. Historical first-paint/EPERM and a captured fresh-render timeout remain
unattributed; these fixture changes do not establish their production causes.

## Verified source

- Native surface catalogue and exact navigation, Sessions rows and retained priorities.
- Typed observations, ordinary background intent and persistent visual suspension.
- Independent bounded recovery, current-policy output and complete hook render transactions.

Source and owned-terminal checks pass. Required physical Ghostty/UI acceptance remains open;
the current source has not been deployed to the installed application.

Portable compatibility has tested process/device, policy/record and bounded ordinary output
primitives. Owned macOS PTYs verify rendering, bound forced reset, one-time suspended reconcile,
current-preview refusal, pending-alert invalidation and failed-write retry. Linux parser proofs
avoid mutable wall-clock birth estimates; actual Linux runtime and namespace/device checks remain
pending. Finite context capture and observation publication now have native interoperability,
identity/privacy, ordering and storage checks. These modules remain unwired and expose no
capability. Caller ancestry and register/current/check-context now have bounded no-output and
alias checks. The finite Mac helper dispatcher and stale/unavailable error categories now have
owned-PTY, private-root and bounded-input checks. Data-only unbound intent now shares freshness/
repair rules without painting or target caching. The distinct Mac ordinary capability and all
13-module copied-plugin delivery are tested. Shared selection, installed-shell resources and
Linux versioning/runtime still need work before H1 is complete.

## Phase 7 source verified; native acceptance pending

Preview color composition reuses the existing hex/luminance/contrast math. It chooses a bounded
tint from current ordinary intent or configured defaults, preserving configured normal-text
contrast of 4.5:1 or the existing lower baseline. Unsafe or negligible results are unavailable.
Configured colors guide styling; they do not describe arbitrary running-program colors.

Preview ownership uses a separate two-second record so clearing it preserves an underlying
selective lease. Recovery cancels both. The controller now has one selection expiry timer and
independent cleanup, with stale callback rejection and retained failures. Color resolution is
bounded and validates configuration before parsing canonical output. Unsupported dual-theme
appearance is explicit. Sessions selection, Clear Preview, Escape and window close are connected.
Menu and Sessions recovery share the current-bundle headless client and display partial failures.
The signed fixture app verified priority/suspension retention through relaunch, recovery controls
and explicit unavailable preview status. Fake installations now verify copied recovery, adapters,
hook definitions, shell source and the Codex installer. The unused legacy reset method and its
four dedicated tests are retired; scheduler suspension tests and independent recovery remain.
Physical Ghostty acceptance is still blocked. Fixture checks do not establish real terminal
highlighting or navigation, and no production deployment has occurred.

## Phase 8 source verified; native acceptance pending

Phase 8 now has a tested transform and dynamic writer for current/reset intent, visible neutral
changes and configured-text contrast bounds. Separate focus records survive pause/preview;
ordinary writes do not renew ownership, and old recovery revisions cannot rearm a lease.
Captured native IDs now stay independent of browsing and priority edits. New surfaces remain
outside the set; confirmed last-member closure ends Manual. One Sessions refresh timer remains
active while the window is open or Manual is active. Missing coverage invalidates queued updates
without dropping logical membership; no verified working binding means no outside paint.
Per-target focus leases retain revision pins through cleanup and replace expired IDs only after
ownership resolution. Healthy targets renew independently; unmapped targets retain cleanup work.
Focus Off clears only manual styling; recovery and restart leave Off.
Sessions/menu controls and working-set labels are connected. The private fixture verified
captured membership while browsing, but current Computer Use attachment attempts time out.
Physical dimming/readability, recovery controls in Manual and window close/reopen acceptance
remain unverified. The installed app has not been changed.

## Later phases

Phase 9 has a tested pure occurrence reducer: activation baselines, independent High cues,
permission episodes, supported completion deduplication and exact acknowledgement snapshots.
Consumed IDs prevent replay after acknowledgement, downgrade or temporary missing coverage.
Unknown/unverified signals and ambiguous late permission companions cannot create cues.
The permission classifier now requires a recognized event rather than generic Notification.
Only the latest hook observation is stored, so overwritten episode boundaries remain unknown.
Automatic now stays armed at zero cues, reuses the existing render run and emphasizes all High
rows while any cue remains. Membership changes clear old dimming; current cue-source metadata
is rechecked before writes within the original deadline. Failed navigation acknowledges nothing,
and successful Go To removes only its captured cue identities. Priority saves reconcile immediately.
Sessions/menu controls expose mode and cue counts. The signed private fixture verified arming,
explicit mode switching, accessible retained working labels, recovery from Manual/Automatic and
Off after explicit resumption. It reported all three simulated bindings unavailable accurately.
After owned quit/relaunch, the process remains alive and suspension is saved, but CUA attachment
timed out. Active-cue UI, relaunch UI and physical salience/navigation cases remain unverified.
Independent final source reviews completed and their material corrections remain in progress.
Unavailable cue coverage now preserves occurrences and permission history. Exact source checks
separate unknown data from proven exit/reuse, including all-High catalogues and mixed sources.
Only actual metadata renewal advances the focus heartbeat; global masks still renew, while
rejected paints expose unavailable state and recover with a fresh effect ID after expiry.
Source completion does not complete native acceptance.
Disabled scheduler/startup reconciliation now preserves emergency defaults until a permitted hook
or preview action. Canceled records do not repaint themes or reset fresh colors. Remaining active
restrictions clear to defaults; valid suspended previews still restore latest intent on clear.
Scheduler delivery warnings and count-only logs now expose failed targets and missing catalogue
coverage. Existing heartbeats now retry failed bound targets after release while the suspension
marker remains active. Reconciliation handles canceled global records and current background;
suspended/unbound failures retain explicit Restore Visibility. No-output registration cannot erase
a paint failure. Unresolved legacy cleanup can reset a fresh active palette; suspended fresh renders
are preserved. Projection persistence now retries; cross-process recovery feedback remains open.
Focus clear exposes locked exact-ownership cancellation separately from physical output. The
controller now retains one lease per physical target and coalesces its cleanup. Failed peers do
not rotate healthy IDs; unresolved ownership prevents replacement, and outstanding repaint work
survives cancellation, masking and revision changes. Focus restoration changes only background.
Native acceptance remains required across all product phases; the installed app is unchanged.
Other terminal adapters, notifications, analytics and stronger locks remain deferred by the SPEC.
Sync now warns when managed render or metadata capabilities are unavailable after source copying.
Standalone ordinary rendering remains a confirmed open regression. With approval to complete the
remaining goal work, the chosen repair uses a plugin-relative Python 3 standard-library helper.
The metadata slice now preserves legacy hook fields on absent/older-companion installations,
with explicit unavailable organizer coverage. Sync delivers that reader. Terminal output and
platform acceptance remain pending; no raw bypass or change to D01-D18 has been made.
Normal Claude/Codex hooks now reuse validated organizer support across the original script exec,
reducing helper launches from six to five while preserving argv disposal and independent rendering.
Shell startup still uses three helpers; its cost descriptions no longer promise submillisecond work.
Ordinary target lookup now scans only the requested TTY bucket, retaining every owner lifetime and
effect-only binding. Full recovery still sees all records, including corruption. A symlink scan
correction preserves healthy neighboring records. Retained history within one TTY and preview
configuration cost remain separate M5 concerns; no general latency improvement is claimed.
Preview preparation no longer consumes the two-second display lease. One accepted timestamp feeds
the effect and remaining-delay expiry; cancellation/replacement stay effective while preparing.
Expired accepted starts still receive cleanup. Configuration failures retain explicit unavailable
status. Each multiselection keeps one fresh validated query; no cross-preview cache is introduced.
Physical duration and aggregate fanout tolerance still require native acceptance.
Replacement previews now follow only their own physical target's cleanup before admission, inside
the unchanged writer budget. Cross-target batches progress independently. Timeout failures retain
older unfinished dependencies; cancellation cannot paint after waiting, and recovery stays separate.
Owned-PTY regressions verify these paths. Historical intermittent failure attribution remains open.
