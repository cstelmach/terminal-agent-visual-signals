# `tavs doctor`: finds what is wrong and repairs it

**Size:** medium. **Kind:** user experience.

**What I saw.** Three different faults looked the same to the person ("the tab stays orange"): hundreds of records of dead owners, a
`bound-intent.json` whose target macOS had removed, and a lost render. Each took an agent hours to tell apart.

**Idea.** One command that checks in a few seconds, in plain words, and offers the repair:
- terminals with many old records, orphaned records, locks held by nobody
- sessions whose shown state differs from Claude Code's own list (`tavs board check` does this already)
- sessions that still run old hook routes (started before the last sync) and need `/reload-plugins`
- plugin copies per account that differ from the source
- a terminal that has not been painted although its hooks ran
- the Mac itself: load, free disk, a clean-up tool that empties `/tmp`

`tavs doctor --fix` repaints from the record, which is the one truth. `--json` for agents.

**First step.** Collect the checks that exist (`cmd-board.sh`, `cmd-sync.sh`, `login-item-doctor.sh`) behind one command.
