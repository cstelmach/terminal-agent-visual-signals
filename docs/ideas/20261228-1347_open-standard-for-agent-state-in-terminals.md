# A small open standard: how an agent tells its terminal what it is doing

**Size:** vast. **Kind:** ecosystem.

**What I saw.** TAVS spends most of its code on guessing: which terminal belongs to a hook, which hook is newest, how wide a title is in a menu's
font, how to sort by emoji because a menu sorts by text. All of that would vanish if a terminal knew one thing: the state of the program in it.

**Idea.** An escape sequence with a few fields: state (working, waiting for a person, finished, failed, resting), what is waited for, a name, a
progress, a time, and a counter so that older messages are ignored. The terminal decides how to show it: tab colour, badge, sorting, a list
"needs you".

**There are neighbours to learn from:** the progress sequence `OSC 9;4` that several terminals show, notifications by `OSC 9` and `OSC 777`, the
shell marks of `OSC 133`. First check what Ghostty, iTerm2, WezTerm, Kitty and Windows Terminal support today, and whether a proposal of this
kind already exists.

**Way.** Write one page, implement it in TAVS as a second output, build a small patch or plugin for one open terminal, then propose it. TAVS has
14 kinds of events from four agents, so it can show with real data which fields matter.
