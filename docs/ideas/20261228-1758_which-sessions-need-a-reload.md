# Say which sessions still run with old hooks

**Size:** small. **Kind:** after a landing. From the final review of the aligned titles.

**What was seen.** A running session keeps the hook routes it loaded at its start. Ten of 13 sessions had old ones on the day the
routes changed, and some faults appear only there. The person can only be told "restart or `/reload-plugins`, wherever".

**Idea.** `tavs board check` knows each agent's start time, and a sync could note when it last changed `hooks.json`. Then one line can
name the sessions that need a reload, by project and name.

**Watch out.** A `/reload-plugins` does not change the start time. The adapter could note the routes it was called with instead: the
argument `batch` of the permission route already tells them apart.
