# One helper call per hook instead of four

**Size:** small to medium. **Kind:** speed, no new technology.

**What I saw.** Each hook starts Python four times: the capability question, the intake, the observation and the render. The capability answer
is the same for the lifetime of an installed version.

**Idea, in steps**
1. Remember the capability answer in a file named after the helper's size, time and inode. Saves about 245 million of 3,000 to 3,900 million
   instructions. (`helper-selection.sh` belongs to the board chain at the moment.)
2. Let the intake publish the observation itself. It knows the event, the terminal and the provider. What is missing is the state, and that is
   already the argument of the hook. This also closes the window between "the hook started" and "others can see that it started".
3. Then a hook has two helper calls: one at the start, one at the end.

**Watch out.** `turn-state.sh` decides after the intake whether a hook may touch the terminal at all, and such a hook must not publish. So step 2
needs that decision in the intake, or a "withdrawn" mark.
