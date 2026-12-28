# Warn when the board layout has no face

**Size:** tiny. **Kind:** settings. From the final review of the aligned titles.

**What was seen.** With `ENABLE_ANTHROPOMORPHISING="false"` or `TAVS_TITLE_SHOW_FACE="false"` the preset `board` leaves the first column
empty. The eyes in the face are the only place where that layout shows the state, so all titles look alike.

**Idea.** `tavs set title-preset board` and the wizard say so in one line, or the layout shows the two squares without the face.
