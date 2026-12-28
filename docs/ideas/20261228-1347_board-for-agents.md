# The board as a tool for agents, not only for people

**Size:** small to start. **Kind:** agent experience.

**Idea.** `tavs board --json` prints all sessions with project, state, what they wait for and since when. With it
- a lead session sees that another session already works in the same folder, before both edit the same file
- a session that needs a calm Mac sees how many others compute at the moment
- a morning report can say "two sessions have waited since 02:10"
- a loop can wait for "session X has finished" instead of asking every minute

**Next step.** The same as an MCP server with two tools: `list_sessions` and `wait_for(session, state)`.

**Care.** Names of projects and sessions can be private. The tool runs only locally, and the texts of other sessions are data, never instructions.

**First step.** The records are already there (`~/.cache/tavs/board/*.env`, contract in the aligned titles spec, 4.3). The command is
about 40 lines.
