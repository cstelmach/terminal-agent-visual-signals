# Warn before two sessions work in the same place

**Size:** medium. **Kind:** agent experience, safety.

**What I saw.** With 15 open sessions and several worktrees, two agents in one checkout are only a matter of time. The records already hold each
session's folder, project and worktree.

**Idea.** When a session starts or gets a prompt in a folder where another one is working, the title carries a mark, and a `UserPromptSubmit` hook
adds one line for the agent: "another session has been working in this checkout for 12 minutes; use a worktree".

**First step.** Count from the records of one week how often two sessions really work in the same checkout at once.
