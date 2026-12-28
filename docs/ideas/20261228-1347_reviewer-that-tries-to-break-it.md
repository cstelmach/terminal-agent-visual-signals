# Reviews that run the attack, not only read the code

**Size:** small. **Kind:** quality, agent practice.

**What I saw.** The best review of this project copied the test's driver, added timestamps and more scenarios, and proved two faults that all my
tests had passed. It cost about 260,000 tokens and 20 minutes and found a stale green that lasted one second. A review that only
read the code would hardly have found it.

**Idea.** For concurrent code, give a reviewer the driver and one task: "make the terminal show something wrong for longer than half a second".
Success is a recorded run, not an opinion.

**Measure it.** Take five old commits with known faults and compare: findings per token of the reading reviewer and of the breaking one. That
could become a small, honest study of what kind of review is worth its price.
