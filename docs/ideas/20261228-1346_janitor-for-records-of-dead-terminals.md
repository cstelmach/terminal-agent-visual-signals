# Clean up the records of terminals and owners that are gone

**Size:** small. **Kind:** robustness.

**What I saw.** `/tmp/tavs-<uid>/organizer/targets/` keeps a folder per process that ever owned a terminal. After three days without a restart
some terminals had 155 to 194. Since `edc6026` they cost nearly nothing to pass, but they still grow, and the app's own reader still
reads each of them.

**Idea.** At a session's start, move at most 20 folders of owners that are certainly gone (process gone, or the same pid with another start time)
into a `gone/` folder and delete that folder's content when it is older than a day. Never the current owner's, never under a lock held by
somebody else.

**Also worth knowing:** why does one terminal get 194 owners in three days? Probably test tools and agents that open pseudo terminals, which reuse
the numbers. If so, headless terminals should perhaps never get a record.
