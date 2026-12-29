# The test runner keeps only the folders of failed runs

**Size:** small. **Kind:** housekeeping.

**What I saw.** `tests/run-isolated.sh` keeps the folder of every run, on purpose, so that a failure can be read later. After three days of
work 2,485 of them lay in macOS's temporary folder, 1.2 GB, while the drive had 3.5 GB left. All but a few came from runs that had passed.

**Idea.** Remove the folder when the command ends with 0, keep it otherwise. A variable (`TAVS_TEST_KEEP=1`) keeps every one, for a benchmark
whose raw numbers are read afterwards (`tests/bench/hook-cost.sh`).

**Mind.** The folder cannot simply live on another drive: TAVS refuses its lock files below a folder that a group may write, and
`/Volumes/external` is one. A background worker of the test can still write while the folder goes; the runner ends its process group first.
