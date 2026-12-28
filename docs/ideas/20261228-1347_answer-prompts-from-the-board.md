# Answer a question or a permission prompt from the menu bar

**Size:** large. **Kind:** user experience.

**What I saw.** The board will show which session waits and jump to it. But many answers are one key: "yes", "the recommended one". The jump, the
reading and the way back cost more than the answer.

**Idea.** The board shows the question itself with its options, and one click or one digit answers it. For permission prompts: the command, the
folder, "allow once", "deny with a comment".

**How it could work**
- The question's text is in the `PermissionRequest` hook's input for `AskUserQuestion` (check the exact fields).
- Claude Code lets a `PermissionRequest` hook answer the prompt itself. That hook would have to wait for the board, so it cannot be one of the
  asynchronous ones. A waiting hook must end the moment the person answers in the terminal.
- Without such a hook: send the key to the terminal through Ghostty. Dangerous if the prompt has changed meanwhile, so never for permissions.

**Safety.** The board must show exactly what will be allowed, never a shortened command, and must refuse when the prompt is not the newest.
