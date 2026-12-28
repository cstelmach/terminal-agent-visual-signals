# A simulator that plays every order of two hooks

**Size:** medium to large. **Kind:** quality, research.

**What I saw.** Nearly every serious bug of the last weeks was an order of events: an older hook that finishes last, two hooks that both lose
their observation, a timer that paints beside a repeat. Each was found by a reviewer or by the load of the day, and each test needs seconds
of real waiting. My own first repair opened a new hole (a stale green for a second), and my own test did not see it.

**Idea.** A model of the protocol (hook, observation, render, repeat, timer, lock) in about 200 lines of Python in which every step is an
explicit action. A search then plays all orders of two or three hooks with every possible time-out and checks three sentences:
1. The last thing painted belongs to the newest hook.
2. Nothing older is painted after a newer hook has started.
3. Every end of a turn is painted, or a newer hook has painted.

The orders that break a sentence become real tests with the driver of `tests/integration/render-delivery.bats`.

**Alternative.** The same model in TLA+ or Alloy. More exact, but fewer people and agents can read it.

**Why it is worth it.** Agents write concurrent shell code faster than anybody can review it. A model that says "no, here is the order that breaks
it" within a second is the best reviewer for exactly this kind of code.
