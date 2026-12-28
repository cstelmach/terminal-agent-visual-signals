# Paint only from the record

**Size:** large. **Kind:** architecture.

**What I saw.** Each hook carries its own picture (colour, title, bell) and tries to deliver it. That is why it matters so much whether an older
picture comes late.

**Idea.** Turn it round. A hook only changes the terminal's record: "since 13:44:07 a question is open". A painter then compares what the record
says with what was painted last, and paints the difference. It never matters which hook called it or how late it comes: it always paints the
present. A lost render repairs itself at the next call, and a repeat needs no memory of its picture.

**This is how screens are updated in user interfaces** (state first, picture computed from it), and it would replace stale checks, grace period,
repeats, the restoration after an error flash and most of the reconciliation.

**What is missing for it.** The record is written after the render today, on purpose, because a stale hook must not write. With the time of the
hook's process start as the order, the record can decide that by itself.

**Fits together with** the daemon idea, but does not need it.

**First step.** On paper: which of the 17 routes cannot be expressed as a change of the record? The error flash of 1.5 s and the bell are
events, not states, and need a place of their own.
