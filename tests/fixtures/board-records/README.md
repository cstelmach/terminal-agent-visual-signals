# Board records: shared samples

Made-up records after section 4.3 of the
[aligned-titles spec](../../../docs/specs/aligned-titles_2026-12-23/SPEC.md). The shell writes this form, the
menu bar app reads it. Both sides test against these files; change them only together.

"Now" is the unix time 1800000000. The process of `ttysNNN` has the id 10000 + NNN and started at 1799992800.

## valid

| File | Situation | Group on the board |
|---|---|---|
| `ttys101.env` | Question dialog open | Needs you |
| `ttys102.env` | Permission prompt open | Needs you |
| `ttys103.env` | Turn ended by an API error | Needs you |
| `ttys104.env` | Checkpoint waits | Needs you |
| `ttys105.env` | Checkpoint with open questions | Needs you |
| `ttys106.env` | Checkpoint carried on by automation | Working |
| `ttys107.env` | Working | Working |
| `ttys108.env` | Compacting | Working |
| `ttys109.env` | Tool error: the eyes stay as they were | Working |
| `ttys110.env` | Two subagents running | Working |
| `ttys111.env` | Work complete (final checkpoint) | Resting |
| `ttys112.env` | Turn finished | Resting |
| `ttys113.env` | Resting, a name with an equals sign and an umlaut | Resting |
| `ttys114.env` | New: no prompt yet, no cache and no usage | Resting |
| `ttys115.env` | Another agent without a session id | Resting |
| `ttys116.env` | Turn over, background work still runs | Working |
| `ttys117.env` | Working on a spec in a worktree: the spec's name, and its progress | Working |

Only `ttys117.env` has the key `progress`. The others stand for records written before 2026-12-30 too: a reader takes both.

## refused

A reader drops each of these files and keeps the others.

| File | Reason |
|---|---|
| `ttys201.env` | unknown version (`v=2`) |
| `ttys202.env` | file name and `tty` differ |
| `ttys203.env` | a TTY text that is no `/dev/ttys<digits>` |
| `ttys204.env` | the key `state` is missing |
| `ttys205.env` | an unknown `state` |
| `ttys206.env` | `pid` is no number |
| `ttys207.env` | a control character in a value |

Tests build the remaining cases themselves: a link in place of a file, a file others may write, a process
that is gone, and a process id in use again with another start time.
