# Columns in proportional fonts, as a library of its own

**Size:** medium. **Kind:** reuse, open source.

**What I saw.** The aligned titles solve a general problem: text in columns where only plain text in a proportional font is allowed (menus, window
lists, notifications, chat messages, file names). With seven kinds of spaces any target can be hit within 0.42 points, and a table with pair
kerning brought the error of the last column from 9.7 to 1.0 points over 3,605 titles.

**Idea.** The measuring script for any installed font (`scripts/measure-title-widths.swift`), a table per font, and `pad`, `cut` and `width`
in Bash, Python and JavaScript. Without a process start in Bash.

**Who needs it.** Menu bar tools, launchers, notification scripts, everybody who writes tables into Slack messages.

**First step.** Take `src/core/title-columns.sh` out of its surroundings and see what it still depends on.
