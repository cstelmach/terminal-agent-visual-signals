---
title: "Stop TAVSApp rewriting mute.state in a self-triggered loop"
description: "TAVSApp watches ~/.tavs and rewrites ~/.tavs/mute.state there about 6 times a second with unchanged content."
created: 2026-12-14T20:25:56
modified: 2026-12-14T20:25:56
tags:
  - t/todo/task
  - c/todo/task/planned
cssclasses:
  - custom_todo-note
  - custom_todo-task
status: open
priority: normal
projects: "[[[[IPC17_terminal-agent-visual-signals]]]]"
source: /Users/cs/local/code/apps/terminal-agent-visual-signals/src/macos/TAVSApp/Sources/TAVSApp/Scheduler.swift#startFileWatch
---

# Stop TAVSApp rewriting mute.state in a self-triggered loop

> [!warning] Parked for a dedicated TAVS fix session (operator decision, 2026-12-14).
> Observed live on 2026-12-14 in the installed /Applications/TAVS.app (PID 55468, running 5 days 22 hours). Not yet reproduced by a test.

## Description

Observed on 2026-12-14: `fswatch -r -x ~/.tavs` recorded 57 events on `~/.tavs/mute.state` in 10 s (and 141 in a 20 s capture of the whole disk), about 6 writes per second, continuously, while nothing else changed in `~/.tavs`. Three reads of the file 2 to 3 s apart were identical except `WRITTEN_EPOCH`, and all named `APP_PID="55468"`, which is `/Applications/TAVS.app/Contents/MacOS/TAVSApp`. TAVSApp averaged 9.2% of a core over its 5.9-day lifetime (784 CPU-minutes), and a 5 s `sample` spent its time in `CA::Render::Fence::Transaction::Observer`, `NSDisplayCycle` and `ViewRendererHost`, so the UI also re-renders, which likely adds WindowServer load (not measured).

Likely mechanism, read from the code but not yet proven by a test: `startFileWatch()` (Scheduler.swift around line 547) watches `scheduleURL.deletingLastPathComponent()`, which is `~/.tavs`, where `schedule.json` lives. `FileWatcher` (FileWatcher.swift) is a DispatchSource vnode watch on that directory (mask write, rename, delete, extend) with a 0.1 s debounce, and calls `loadAndEvaluate()`. `loadAndEvaluate()` calls `writeMuteState(...)` (Scheduler.swift:448), and `MuteStateWriter.write` (MuteState.swift:44-66) creates `.mute-state-<UUID>.tmp` in the same `~/.tavs` directory and replaces `mute.state`. That directory change fires the watcher again after 0.1 s, closing the loop. The observed period (about 0.17 s) fits the 0.1 s debounce plus evaluation time. Two stale temp-like files also sit in `~/.tavs`: `mute.state.sb-58d11c84-7zsyf3` (0 bytes, 2026-06-04) and `mute.state.sb-75d0aa6b-7AEozM` (2026-07-22); their writer was not identified.

Constraint for any fix: the shell gate (`src/core/mute-gate.sh` line 124) treats `WRITTEN_EPOCH` older than 120 s as a dead app, and the 60 s heartbeat (`scheduleHeartbeat`, Scheduler.swift:515) calls `loadAndEvaluate()`. So periodic writes must stay; only the self-triggered ones should go.

## Entry Point

Read these in order. Every path is absolute so this note stays valid if it is moved into the Obsidian vault.

1. `/Users/cs/local/code/apps/terminal-agent-visual-signals/src/macos/TAVSApp/Sources/TAVSApp/Scheduler.swift` startFileWatch and startRuntimeWatch (around lines 545-575), loadAndEvaluate's writeMuteState call (line 448), scheduleHeartbeat (line 515). The watched directory and the written directory are the same.
2. `/Users/cs/local/code/apps/terminal-agent-visual-signals/src/macos/TAVSApp/Sources/TAVSApp/FileWatcher.swift` whole file. Directory vnode watch with 0.1 s debounce, no filtering of own writes.
3. `/Users/cs/local/code/apps/terminal-agent-visual-signals/src/macos/TAVSApp/Sources/TAVSApp/MuteState.swift` MuteStateWriter.write, lines 44-66. Temp file and replace inside ~/.tavs.
4. `/Users/cs/local/code/apps/terminal-agent-visual-signals/src/core/mute-gate.sh` WRITTEN_EPOCH staleness, lines 90-125. The 120 s freshness contract any fix must keep.
5. `/Users/cs/local/code/scripts/keep-running-during-commute/docs/energy-baseline/findings.md` TAVSApp mute.state loop. Measurement context.

**Next action:**

```
Write a Scheduler test with a fake FileWatcher that fires on every write and assert that one external schedule change leads to one write, not a cycle; then fix.
```

## Dependencies & Prerequisites

Every box must be true before work restarts.

- [ ] Build and run TAVSApp from source only through the repo's normal test path; the installed /Applications/TAVS.app is the live one.

## Acceptance Criteria

- [ ] With TAVSApp idle, `fswatch -r -x ~/.tavs` over 60 s shows at most the heartbeat writes (about 1 per minute), down from about 350.
- [ ] The shell gate still sees a WRITTEN_EPOCH younger than 120 s at all times.
- [ ] A unit test proves that the app's own mute.state write does not trigger another evaluation-and-write cycle.
- [ ] TAVSApp idle CPU in `top -l 7 -s 10 -stats pid,command,power` falls clearly below its 2026-12-14 level (about 5.6 energy impact, 9.2% lifetime average).

## Implementation Plan

### Approach

Pick the smallest fix that keeps the heartbeat contract: skip the write when the projected content (ignoring WRITTEN_EPOCH) equals the last written content and the last write is younger than the heartbeat, or watch schedule.json itself rather than the directory, or move mute.state out of the watched directory. Prove it with the fake-watcher test first.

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

- Do not stop writing mute.state altogether: the shell treats the app as dead after 120 s without a fresh WRITTEN_EPOCH.
- The runtime-directory watcher already compares lock.state content before re-evaluating; the schedule-directory watcher does not. Do not assume both behave alike.
- The mechanism above is inferred from code plus live observation; confirm it with the failing test before changing anything.

## Resources

- `/Users/cs/local/code/scripts/keep-running-during-commute/docs/energy-baseline/findings.md`
- [[IPC17_terminal-agent-visual-signals]]

---

## Brain Dump
