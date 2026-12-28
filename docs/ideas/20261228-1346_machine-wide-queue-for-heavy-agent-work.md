# Agents on one Mac take turns with heavy work

**Size:** medium. **Kind:** agent experience, cost. **Reaches far beyond this project.**

**What I saw.** The load was 90 to 468 while I worked. My own tests waited for a calm Mac, which never came, because other agents' tests made it
busy and waited for the same thing. Everyone was polite, and everyone was slow.

**Idea.** A small command, `turn run --weight 4 -- <command>`: it queues heavy work across all sessions, runs as much at once as the machine can
take, and says how long the queue is. Fair by project, urgent work first, a lease that ends when the process ends.

- TAVS could show the state: a session that waits for the machine is neither "working" nor "needs you". It deserves an eye of its own.
- Timing tests ask for a "quiet slot": nothing else heavy starts for two minutes.
- The board shows "3 sessions wait for the processor", which explains why everything feels slow.

**Why it pays.** Ten sessions with one heavy job each finish sooner one after another than side by side, because the machine stops swapping.

**First step.** A lock file per slot and `flock`; measure one evening with and without it.
