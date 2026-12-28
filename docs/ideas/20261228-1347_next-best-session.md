# Which session should I look at next?

**Size:** medium. **Kind:** user experience, saves money.

**What I saw.** The Attention spec jumps to the session that has waited longest. But the waiting time is only one part of what a wait costs. A
session with 380,000 tokens of context whose prompt cache goes cold in four minutes is worth more than one that has waited an hour and is cold.

**Idea.** An order by what is lost if I come later:
- minutes until the cache is cold, times the price of reading that context again
- does it block other work (a lead session with waiting subagents, a loop)?
- how long will the answer take: a permission prompt 5 seconds, a review of a plan 10 minutes?
- a project the person has pinned for today

The key then goes to the most valuable session, and the board says why in five words: "cache cold in 4 min".

**First step.** Compute the order from today's records and compare it for one day with the order in which the person really went through them.
