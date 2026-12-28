# Ring once per prompt, whoever paints it

**Size:** small. **Kind:** less noise. From the timing rounds for the overtaken prompt.

**What was seen.** Several hooks can show the same prompt: its own, a parallel one that finds it not yet on the screen, and Claude
Code's notification six seconds later. Each rings. In 2 of 25 rounds on a busy Mac one prompt rang twice within half a second.

**Idea.** The open dialog's entry in the turn file already names the prompt by its time. Keep the time of the newest dialog that rang, and
let a hook ring only for a newer one. The notification could stay silent too when its prompt has rung, or ring on purpose as the
reminder. A lost render must not count as rung.
