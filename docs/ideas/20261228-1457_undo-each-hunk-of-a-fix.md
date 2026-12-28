# Undo each hunk of a fix and see whether a test notices

**Size:** small. **Kind:** quality, developer and agent experience.

**What I saw.** A fix came with a stronger test ("by one process only: a second one would ring again"). With the fix undone the test still passed, three
times out of three, because its own set-up kept the second process from painting. Two other hunks of the same commit had no test at all. Nobody sees that
from a green run.

**Idea.** A script `tests/tools/undo-hunks.py <commit>`: for each hunk below `src/` it makes a copy of the tree without that hunk, runs only the tests
the commit touched, and prints one line: hunk, "noticed by <test>" or "nobody noticed". One copy at a time, each run with a time limit.

**Limits.** Some hunks do not stand alone; they show up as "does not start" and are taken together with the next one. A hunk that nobody notices is not
always a gap (a comment, a cheaper way to the same result), so the list is for reading, not a gate.

**First step.** A dictionary of eight replacements and a loop did it by hand for one commit in about ten minutes.
