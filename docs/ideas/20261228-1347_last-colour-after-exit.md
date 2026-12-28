# The tab is clean again after `/exit`, always

**Size:** small. **Kind:** a known gap.

**What I saw.** When `claude` is gone before its last hook paints, the tab keeps its last colour, because the helper only paints for a living agent.
No later hook comes to repair it.

**Idea.** The shell knows best that the agent has ended: its prompt comes back. The optional shell integration (`src/shell/tavs-shellrc.sh`) could
compare, once at each prompt and without a program, whether a TAVS colour is still set for this terminal, and reset it.

**For people without the shell integration:** the last hook starts a small process that waits until the agent is gone and then uses the forced reset,
which may paint for an agent that has ended, as long as nobody newer owns the terminal.
