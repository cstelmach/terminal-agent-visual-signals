# Always know how many signals really arrive

**Size:** small. **Kind:** quality, observability.

**What I saw.** For days the live version lost about 30 % of the end-of-turn renders (3,759 time-outs in 24 hours) and nobody could see it: the
only trace was a line on a hook's stderr. Six of 15 open terminals could hardly be painted at all, because of old records. The tests were green.

**Idea.** Every render appends one short line to a ring file: time, terminal, state, milliseconds from the hook's start to the write, result
(rendered, repeated n times, lost, overtaken, refused). Written with a shell builtin, cut at 1 MB.

- `tavs stats`: "today 4,812 signals, 99.6 % arrived, median 0.4 s, slowest terminal ttys046".
- `tavs doctor` warns when a terminal loses more than 2 %.
- The board shows a small dot when its own data may be late.

**Why it pays.** It turns "the tab was orange although it was done" from a feeling into a number per version. A release that makes it worse
would be noticed within an hour.

**First step.** The line in `_tavs_render_flush` (`src/core/organizer-state.sh`), and a five-line awk for the summary.
