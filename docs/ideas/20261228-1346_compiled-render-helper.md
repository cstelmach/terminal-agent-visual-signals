# A tiny compiled helper for the hot path

**Size:** medium. **Kind:** speed. **Smaller sister of the daemon idea.**

**What I saw.** An empty `python3 -E -S` costs 61 million instructions, with the project's modules 245 million, and a hook starts four of them.
A small Swift, Rust or C program starts in 1 to 3 million.

**Idea.** The verbs of `portable_helper.py` (intake, observe, render, check) as one binary of a few hundred lines, with the Python file as the
reference and the fallback. The unit tests of the Python helper run against both, so the two can never drift apart.

**Why not only the app's helper?** The app is a big program with a user interface, is only there on the Mac, and its helper path is off at the
moment. A 100 kB binary could ship in the plugin for macOS and Linux.

**Open.** Signing and trust: a plugin that ships a binary needs a reproducible build and a published checksum. Building on the user's machine at
install time (`swiftc` or `cc` if there) avoids shipping one.

**First step.** Only `--organizer-observe` in C, measured in the hook bench (`tests/bench/hook-cost.sh`).
