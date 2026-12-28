# Let the background clocks rest during a pause

**Size:** small. **Kind:** less work. From the review of the last repairs of the aligned titles.

**What was seen.** During a pause or a lock each resting session's clock goes on composing a title and asking the helper, which refuses
it: about 0.14 s of processor time per try, every 15 s at first and every 30 s later. With 30 sessions that is 14 to 28 % of one core
for as long as the pause lasts, for nothing.

**Idea.** The clock already asks in every tick whether TAVS is paused (`_tavs_check_mute_state`, shell builtins only). While it is, skip
composing and rendering. Then it can look more often for less, and the titles are right a few seconds after the pause ends.
