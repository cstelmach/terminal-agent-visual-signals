# Break each step on purpose, once per release

**Size:** medium. **Kind:** quality.

**What I saw.** The driver in `tests/integration/render-delivery.bats` holds one lock and already found a lost render in every scenario. The
reviewer found the next fault by holding a second lock (the state table's) at the same time.

**Idea.** A matrix: for each step of a hook (intake, turn state, observation, render, state row, record, timer) let it be slow, fail, or be killed,
and for each combination check that the terminal ends in the right state within 10 seconds. About 7 steps times 3 faults times 4 states.

**How.** A stand-in for `lockf`, `mv` and the helper that reads its instruction from a file, as `fixture-late` in `hook_harness.bash` does. Run the
matrix only before a landing, spread over the lab's machines if the tests can be freed from macOS.
