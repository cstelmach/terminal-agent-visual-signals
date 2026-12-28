# Notice a terminal that takes nothing before starting a program for it

**Size:** small. **Kind:** reliability, less work.

**What I saw.** On a Mac with a load of 150 macOS gave the terminal app in the background no processor time for more than 15 minutes (App Nap).
The output queue of nine terminals was full (1024 bytes). TAVS did not know why its writes failed: it started a program every few seconds for each
of them, each one waited its 100 ms and gave up. That is work on a Mac that has none to spare.

**Idea.** Ask the terminal first. `select` for writing or `TIOCOUTQ` tells in a microsecond whether it takes anything, without writing. While it does
not, the repeat waits, and the moment it does, the colour goes out at once instead of up to 30 seconds later.

**Further.** All terminals of one app stop at the same time. `tavs status` or the menu bar board could say so in one sentence ("Ghostty stands still
since 15:05, bring it to the front"), because from outside it looks as if every session hung.

**First step.** Let the write's child wait in `select` for up to 60 s in the repeat, instead of a new program per try.
