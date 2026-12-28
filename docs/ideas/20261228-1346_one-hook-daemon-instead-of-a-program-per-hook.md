# One small daemon instead of 30 to 60 programs per hook

**Size:** large. **Kind:** speed, cost, reliability.

**What I saw.** One hook costs about 2,900 to 3,900 million instructions and starts 34 to 62 programs (counted on 2026-12-28 with a counting
bash). Four of them are Python starts at about 245 million each, and the work that matters, one render, needs about 25 ms of processor
time. Under load the rest is what makes a hook take seconds. On top, every idle session keeps a bash and a `sleep` alive: 134 bash and
122 sleep processes were running when I looked.

**Idea.** A single process per user that knows all terminals. A hook only sends its JSON to it and ends. The daemon keeps the config, the
state table, the open dialogs, the records and the timers in memory, orders hooks by their process start, and paints.

- Ordering becomes trivial: one queue per terminal instead of locks, stale checks, repeats and grace periods.
- The idle fade, the cache minutes and the repeats become timers in one process instead of one bash per session.
- The menu bar board can subscribe to it instead of watching files.

**What must stay.** Without the daemon, everything works as today (the shell path is the fallback the project already has). The board spec
says that only the shell writes records: that contract would move to the daemon.

**How the hook could reach it cheaply.** bash 3.2 cannot open a Unix socket by itself, but `/dev/tcp/127.0.0.1/<port>` works without a
program (needs a secret token in a 0600 file, because every local user can connect). Or a FIFO that only the user can write. Or a tiny
compiled client. Claude Code may also offer hooks without a shell command: look that up first.

**First step.** A throwaway daemon in Python that takes the hook's JSON through a FIFO and only paints processing, permission and complete.
Count it with the counter in the scratch folder of the aligned titles (`count/go.sh`). Expectation: 50 to 100 times less work per hook.

**Sources.** `docs/specs/aligned-titles_2026-12-23/PROGRESS.md` (entries of 2026-12-28), `src/core/organizer-state.sh`,
`src/core/idle-worker-background.sh`.
