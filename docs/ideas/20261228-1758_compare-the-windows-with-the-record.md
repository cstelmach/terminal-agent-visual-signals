# Compare what the windows show with what the record says

**Size:** small. **Kind:** reliability, live check. From the final review of the aligned titles.

**What was seen.** `tavs board check` compares TAVS's records with Claude Code's own list. The faults the last reviews found are of
another kind: the record was right and the window was not (a prompt's colour refused as outdated, a title that a pause kept back).
No check sees those, a person has to notice them.

**Idea.** The record holds the eyes as shown. Ghostty tells its window titles through AppleScript without changing anything. A second
part of the check could list each window whose eyes differ from its record in two looks 30 seconds apart.

**First step.** Read the titles once, match them to the records by the session's id at the end of the title, and print the differences.
