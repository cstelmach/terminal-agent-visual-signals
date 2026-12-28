# The writer says "written" at once, and "finished" afterwards

**Size:** small. **Kind:** reliability.

**What I saw.** In `src/core/portable_device_writer.py` the child writes to the terminal and answers its parent only after the clean-up. When the
time limit passes in between, the parent reports a lost render that is on the screen already. The repeat then paints it again, and the bell
rings twice. I made it happen with a stall of 2.2 s after the write.

**Idea.** The child sends one byte right after the last byte for the terminal, and the full answer later. A parent that has the byte but no answer
knows: shown, only the clean-up is open. It can then report "rendered" and leave the clean-up to the next hook.

**First step.** Count in the field how often a render ends with "timed out" although its bytes were written.
