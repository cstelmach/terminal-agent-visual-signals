# Tests that do not depend on how busy the Mac is

**Size:** medium. **Kind:** developer and agent experience. **Saves hours per week.**

**What I saw.** A full test run takes 10 minutes on a calm Mac and more than an hour on a busy one, because it waits for a low load. It still
fails about 30 tests by time limits that then have to be repeated alone, here and on `main`. At a load of 100 to 460, which was normal today,
"is this failure mine?" costs more than the change itself.

**Idea.** Give the code a clock it is handed, not one it takes:
- Python: the 100 ms and 2 s budgets come from one object. Tests use a clock that only moves when the test moves it.
- Shell: `sleep` and "now" behind two functions that a test replaces, so that a fade of 180 s takes 0.2 s.
- A handful of tests stay with real time and are marked `real-time`; only they wait for a calm Mac.

**First step.** `tests/unit/test_portable_renderer.py` and `test_portable_no_output.py`: at a load above 100 two to eight of their tests fail,
always with error 60.
