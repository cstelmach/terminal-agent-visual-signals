# Read a terminal's records once per render, not five times

**Size:** small. **Kind:** speed.

**What I saw.** One render checks about 77 paths and looks up about 73 processes, because each step reads the same files again. That is safe but
costs most of its 25 ms. Under load every single file access is another chance to wait: 25 ms of work took up to 4 s.

**Idea.** Hold the terminal's lock, open the folder once, read all records once, and decide everything on that snapshot. Check again only what
somebody outside the lock can change (the process is alive, the device is the same, the pause marker), right before the write.

**Risk.** The repeated checks were added on purpose, one by one. So first list what each of them protects against
(`src/core/portable_intent.py`, `portable_ownership.py`), and keep one test for each reason.
