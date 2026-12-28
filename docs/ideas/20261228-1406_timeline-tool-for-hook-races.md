# A tool that prints what happened, when, for two hooks that race

**Size:** small. **Kind:** developer tool.

**What I saw.** Three reviews in a row wrote nearly the same driver: a terminal of its own, real hooks with chosen gaps, one lock held for a while,
and a list of what was painted. `tests/integration/render-delivery.bats` has a fourth copy inside a heredoc.

**Idea.** One script, `tests/tools/hook-timeline.py`, that takes a small plan such as
`permission; hold terminal; tool; +0.7 subagent-start; release; watch 12` and prints one line per event with its time: hook started, hook ended,
painted colour, title and bell, state row. The Bats file calls it with four plans, a reviewer with twenty, and `--repeat 10 --gap 0.2..1.0`
searches for a race.

**Extra.** The same plan run on two commits, printed side by side, answers "was that so before?" in one call.
