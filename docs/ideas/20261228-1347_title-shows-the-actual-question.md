# The title says what is asked

**Size:** small. **Kind:** user experience.

**What I saw.** `Ǝ[🟥 💬]E` says that a question waits, but not which one. A question carries a short header of at most 12 characters ("Push",
"Landing"), made for exactly such a place.

**Idea.** While a question is open, the name column shows that header, in the board also the whole question. For a permission prompt the tool or the
first word of the command: `git push`. Then one can decide from the list whether to go there now.

**Check first.** Does the hook's input for the question hold the header? The limits of `portable_metadata.py` (one lenient field, at most so many
bytes, no control characters) fit well.

**Care.** Commands and questions can hold private text, and titles can be seen in screen sharing. So it should be a setting.
