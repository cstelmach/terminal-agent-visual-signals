# The grace period counts from hook to hook, not from file to file

**Size:** small. **Kind:** reliability.

**What I saw.** For 0.4 s after a higher state (a permission prompt, a compaction, a failed tool) a lower one is refused. The 0.4 s run from the moment
the higher hook wrote its row in the state table to the moment the lower hook asks. Both moments move with the load: with real hooks and a load of 40 to
340 a hook that started 0.5 s later was sometimes refused and sometimes not. A subagent that starts right after a tool's result is then neither shown
nor counted.

**Idea.** Every hook of Claude Code knows when it was delivered (`TAVS_DELIVERED_MS`), and the order of hooks already uses that. Write this time into the
row and compare delivery with delivery. Then the same two hooks always end the same way, on a calm and on a busy Mac.

**The larger question.** Open dialogs have their own file now, and the newest delivery wins under the lock. What does the grace period still protect? If
the answer is only "a failed tool's flash" and "agents that name no dialogs", it can shrink to those two.

**First step.** Log for a day which hooks are refused, and what they would have painted.
