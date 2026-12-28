# A loop that notices when it points to the wrong spec

**Size:** small. **Kind:** agent experience. For the tool that carries prompts from session to session, not for TAVS itself.

**What I saw.** Five sessions in a row got a prompt with the spec "Attention", whose own start condition said "stop". Each session had to find that
out, work on the right spec instead, and ask the person to enter one command. The person had no reason to notice.

**Idea.** The checkpoint already names the spec it worked on. If it differs from the loop's spec, the loop offers the switch with one key, or
switches by itself when the checkpoint says `Mismatch:` twice in a row.

**More general.** Every instruction that a machine repeats should be able to go out of date visibly.

**Second part.** Start conditions of a spec as a command that can be run (`requires: tavs board check --installed`). Then a chain of specs can order
itself.
