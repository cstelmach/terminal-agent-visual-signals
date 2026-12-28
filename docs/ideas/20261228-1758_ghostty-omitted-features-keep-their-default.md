# Look for Ghostty settings that are written as if omitting meant off

**Size:** tiny. **Kind:** docs, setup.

**What was seen.** `bell-features = no-audio,attention` still puts the bell in front of titles: Ghostty reads an omitted feature as its
default, and `title` is on by default. Our own docs said "take `title` out". Only `no-title` works.

**Idea.** Check our other advice for list settings (`shell-integration-features` in the testing guide), and let `tavs status` read
Ghostty's effective value (`ghostty +show-config`) and say when a setting fights with the titles.
