# Signals that adapt to a busy Mac

**Size:** small. **Kind:** speed.

**What I saw.** At a load of 150 a render takes 0.5 to 4 s. At the same time the timers of all resting sessions go on repainting fades and cache
minutes, which nobody needs at that moment.

**Idea.** Three classes of signals. What the person waits for (question, permission, error, end of a turn) always goes at once. Working states
go when nothing more important waits. Fades and minutes pause while the load per core is above a limit, and catch up later in one step.

**How to know the load without a program.** A timer that notices that its own `sleep 15` took 19 s knows enough.
