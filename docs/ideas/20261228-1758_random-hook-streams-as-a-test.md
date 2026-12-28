# Random hook streams as a test

**Size:** medium. **Kind:** tests. From the final review of the aligned titles.

**What was seen.** A generator of plausible hook sequences (parallel calls, equal calls, prompts, refusals, failed tools, up to three
subagents, Esc, late hooks) found the hidden prompt of parallel calls within seconds in the old version: 118 of 1,599 hooks. People
had needed a day of live use for it.

**Idea.** Keep such a generator with a fixed seed in the test suite. In order it must report nothing, and with late hooks only what
the known limits name.

**What is missing.** The reviewer's version rebuilds the dispatcher by hand, so it tests the bookkeeping, not the painting. It has to
call the real `trigger.sh`, with a stand-in helper that needs no Python start per hook, or it takes minutes.
