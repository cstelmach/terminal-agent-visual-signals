# Dynamic Title Templates & Context Awareness

Per-state title formats with context window data, enabling the terminal title to show
different information for each trigger state — most notably, context window fill level
during permission and idle states.

## Title Presets

Quick-switch presets that configure face mode + all per-state format strings in one go.
Set `TAVS_TITLE_PRESET` in `~/.tavs/user.conf` or via `./tavs set title-preset <name>`.

| Preset | Face Mode | Style | Example |
|--------|-----------|-------|---------|
| `compact_project_sorted` **(default)** | compact (mirror) | Dir flag + mirror eyes + context guillemets | `🇩🇪 Ǝ[🟧 🟧]E «🧀50%» abc123de ~/proj` |
| `compact` | compact (mirror) | Same as above (alias) | `🇩🇪 Ǝ[🟧 🟧]E «🧀50%» abc123de ~/proj` |
| `dashboard` | standard (text) | Info group in parentheses after face | `Ǝ[• •]E˙°(🟠\|🧀\|🇩🇪\|🦊) +2 75% ~/proj  abc123de` |
| `board` | compact (waits) | Aligned columns for the macOS Window menu; the right eye shows what is waited for | `Ǝ[🟥 💬]E 🔋55m web-shop ⎇ checkout-fix 🍟187k abc123de` |

### Board Preset

For many windows side by side. Ghostty and other apps list their windows in the Window menu, sorted by title. With this
preset that list reads like a table: sessions that need you stand on top, and each part has its own column.

```
Ǝ[🟥 💬]E  🔋55m  web-shop                phase 4b      🍫381k       2a1b2c3d
Ǝ[🟧 🟧]E  🔋60m  api-server          ⎇   checkout-fix  🥗42k   +2   3a1b2c3d
│          │      │                   │   │             │       │    └─ session ID
│          │      │                   │   │             │       └─ running subagents
│          │      │                   │   │             └─ context: food and thousands of tokens
│          │      │                   │   └─ the spec, else the worktree's folder or the session's own name
│          │      │                   └─ ⎇ in a linked worktree
│          │      └─ the repository's folder (outside of one, the folder)
│          └─ prompt cache minutes
└─ left eye: state, right eye: what the session waits for (see Waits Mode)
```

Format: `{FACE:67} {CACHE:47} {PROJECT:132} {WORKTREE:13} {NAME:84} {USAGE:51} {AGENTS:17} {SESSION_ID}`
(see [Columns](#columns)). `{CACHE}` needs claude-statusband's signal file
and stays empty without it; `{USAGE}` then takes the StatusLine bridge's data or an estimate from the transcript.

Use it with `./tavs set title-mode full`: in the default mode `skip-processing` a working session shows Claude Code's own title,
which has no columns. In Ghostty, set `no-title` in `bell-features` (leaving `title` out is
not enough, it is on by default): its 🔔 in front of a title would move the whole row.
`./tavs status` shows three example rows, and `./tavs set title-preset none` brings your own format back.

### Dashboard Preset

Text-based faces with a parenthesized info group connected by `˙°`:

```
Ǝ[• •]E˙°(🟠|🧀|🇩🇪|🦊) +2 75% ~/proj  abc123de
│         │               │    │   │        └─ session ID
│         │               │    │   └─ base title
│         │               │    └─ context percentage
│         │               └─ subagent count
│         └─ info group: status | food | dir flag | session animal
└─ face (standard text eyes)
```

Compacting state drops food emoji (just percentage). All other states share the global
format. Agents placement and context percentage are outside parentheses.

### Compact / Compact Project Sorted Preset (Default)

Mirror-eye faces where both eyes show the same state color square. Context data
(food emoji + percentage) shown in guillemets. Dir flag as visual anchor:

```
🇩🇪 Ǝ[🟧 🟧]E «🧀50%» abc123de ~/proj
│   │            │        │        └─ base title
│   │            │        └─ session ID (first 8 chars)
│   │            └─ context guillemets: food emoji + percentage
│   └─ face with mirror eyes (both = state color square)
└─ directory flag (deterministic per cwd)
```

Same format used for all states. Both eyes always match — processing = `🟧 🟧`,
permission = `🟥 🟥`, complete = `🟩 🟩`, idle = `🟪 🟪`, etc. Context data
(food + percentage) appears in guillemets outside the face.

Format: `{DIR_ICON} {FACE} «{CONTEXT_FOOD}{CONTEXT_PCT}» {SESSION_ID} {BASE}`

| Condition | Guillemet | Resolved Example |
|-----------|-----------|-----------------|
| Context available | `«🧀50%»` | Food + percentage |
| No context data | `«💧0%»` | Fresh session default |
| Bridge with high usage | `«🍔85%»` | Danger zone visible |

> **Note:** The previous `compact_project_sorted` format used pipe-delimited info groups
> with session animals (`«🦊|+2|75%»`). That format is still achievable via custom
> `TAVS_TITLE_FORMAT` — see [Configuration Examples](#configuration-examples) below.

### Configuration

```bash
# In ~/.tavs/user.conf
TAVS_TITLE_PRESET="dashboard"    # "dashboard" | "compact" | "compact_project_sorted" | "board" | "none"

# Via CLI
./tavs set title-preset dashboard
./tavs set title-preset compact
./tavs set title-preset compact_project_sorted
./tavs set title-preset board
```

### How Presets Work

When `TAVS_TITLE_PRESET` is set, the function `_apply_title_preset()` in
`theme-config-loader.sh` **unconditionally overwrites** these variables:

- `TAVS_FACE_MODE` — sets to `"standard"` or `"compact"` depending on preset
- `TAVS_COMPACT_CONTEXT_EYE` — `"mirror"`, or `"waits"` for `board`; `dashboard` leaves it
- `TAVS_TITLE_FORMAT` — the global default format (Level 4)
- `TAVS_TITLE_FORMAT_PERMISSION` — permission-specific format (Level 3)
- `TAVS_TITLE_FORMAT_IDLE` — idle-specific format (Level 3)
- `TAVS_TITLE_FORMAT_COMPACTING` — compacting-specific format (Level 3)
- (Other per-state formats as needed by the preset)

This runs **after** `user.conf` is loaded, so the preset's values take priority over
any `TAVS_TITLE_FORMAT_*` variables you set manually. However, per-agent overrides
(Levels 1-2, e.g., `CLAUDE_TITLE_FORMAT_PERMISSION`) still take priority via the
4-level fallback chain in `compose_title()`.

**To override a single state while using a preset:** use per-agent variables:
```bash
TAVS_TITLE_PRESET="compact"
# Override permission format just for Claude:
CLAUDE_TITLE_FORMAT_PERMISSION="{FACE} {STATUS_ICON} {MODEL} {CONTEXT_PCT} {BASE}"
```

**To stop using a preset:** clear the variable:
```bash
TAVS_TITLE_PRESET=""
```
This restores manual configuration — your `TAVS_TITLE_FORMAT_*` variables take effect.

---

## Per-State Title Formats

Instead of one global `TAVS_TITLE_FORMAT` for all states, each trigger state can have
its own format string. This uses a **4-level fallback chain**:

```
Level 1: {AGENT}_TITLE_FORMAT_{STATE}  (e.g., CLAUDE_TITLE_FORMAT_PERMISSION)
Level 2: {AGENT}_TITLE_FORMAT          (e.g., CLAUDE_TITLE_FORMAT)
Level 3: TAVS_TITLE_FORMAT_{STATE}     (e.g., TAVS_TITLE_FORMAT_PERMISSION)
Level 4: TAVS_TITLE_FORMAT             (global default — current behavior)
```

States use UPPERCASE with hyphens converted to underscores: `subagent-start` becomes
`SUBAGENT_START`.

### Default Per-State Formats

When the default preset (`compact_project_sorted`) is active, **all states use the same
global format**: `{DIR_ICON} {FACE} «{CONTEXT_FOOD}{CONTEXT_PCT}» {SESSION_ID} {BASE}`.
No per-state overrides are set.

When no preset is active (`TAVS_TITLE_PRESET=""`), the following per-state formats apply.
Three states have per-state formats. The remaining five fall back to the
global `TAVS_TITLE_FORMAT`:

**States with custom default formats:**

| State | Default Format | Example Output |
|-------|---------------|----------------|
| Permission | `{FACE} {STATUS_ICON} {SESSION_ICON} {CONTEXT_FOOD}{CONTEXT_PCT} {BASE}` | `Ǝ[° °]E 🔴 «🇩🇪\|🦊» 🧀50% ~/proj` |
| Idle | `{FACE} {STATUS_ICON} {CONTEXT_FOOD}{CONTEXT_PCT} {SESSION_ICON} {BASE}` | `Ǝ[· ·]E 🟣 🌽45% «🇩🇪\|🦊» ~/proj` |
| Compacting | `{FACE} {STATUS_ICON} {CONTEXT_PCT} {BASE}` | `Ǝ[~ ~]E 🔄 83% ~/proj` |

**States using global format (examples at 50% context, dual identity):**

| State | Example Output |
|-------|----------------|
| Processing | `Ǝ[• •]E 🟠 «🇩🇪\|🦊» ~/proj` |
| Processing (+2 subagents) | `Ǝ[• •]E 🟠 +2 «🇩🇪\|🦊» ~/proj` |
| Complete | `Ǝ[◠ ◠]E 🟢 «🇩🇪\|🦊» ~/proj` |
| Subagent | `Ǝ[⇆ ⇆]E 🔀 +2 «🇩🇪\|🦊» ~/proj` |
| Tool Error | `Ǝ[✕ ✕]E ❌ «🇩🇪\|🦊» ~/proj` |
| Reset (start) | `Ǝ[• •]E ⚪ «🇩🇪\|🦊» ~/proj` |
| Reset (end) | `Ǝ[— —]E ⚪ ~/proj` |

### Configuration Examples

Set in `~/.tavs/user.conf`:

```bash
# Show context on processing too
TAVS_TITLE_FORMAT_PROCESSING="{FACE} {STATUS_ICON} {CONTEXT_FOOD}{CONTEXT_PCT} {AGENTS} {BASE}"

# Show cost on completion
TAVS_TITLE_FORMAT_COMPLETE="{FACE} {STATUS_ICON} {COST} {SESSION_ICON} {BASE}"

# Agent-specific: show model name during Claude permission
CLAUDE_TITLE_FORMAT_PERMISSION="{FACE} {STATUS_ICON} {CONTEXT_FOOD}{CONTEXT_PCT} {MODEL} {BASE}"

# Gemini: same format for all states (Level 2 — agent-wide)
GEMINI_TITLE_FORMAT="{FACE} {STATUS_ICON} {BASE}"
```

### Fallback Chain Walk-Through

When TAVS composes a title for `permission` state with `TAVS_AGENT=claude`:

1. Check `CLAUDE_TITLE_FORMAT_PERMISSION` — if set, use it
2. Check `CLAUDE_TITLE_FORMAT` — if set, use it for all Claude states
3. Check `TAVS_TITLE_FORMAT_PERMISSION` — if set, use it (global per-state)
4. Fall back to `TAVS_TITLE_FORMAT` (current behavior, backward compatible)

**Implementation:** `compose_title()` in `src/core/title-management.sh` handles format
selection. Agent-prefixed variables (Levels 1-2) are resolved by
`_resolve_agent_variables()` in `src/core/theme-config-loader.sh`.

---

## Context Tokens

These tokens display context window data, session metadata, identity, the project and the prompt cache in
titles.

### Context Display Tokens

These visualize the context window fill percentage in different styles:

| Token | Description | 0% | 25% | 50% | 75% | 100% |
|-------|-------------|-----|-----|-----|-----|------|
| `{CONTEXT_PCT}` | Percentage | `0%` | `25%` | `50%` | `75%` | `100%` |
| `{CONTEXT_FOOD}` | Food 21-stage (5% steps) | `💧` | `🥝` | `🧀` | `🍕` | `🍫` |
| `{CONTEXT_FOOD_10}` | Food 11-stage (10% steps) | `💧` | `🥦` | `🧀` | `🌮` | `🍫` |
| `{CONTEXT_ICON}` | Color circles | `⚪` | `🔵` | `🟡` | `🔴` | `⚫` |
| `{CONTEXT_BAR_H}` | Horizontal bar (5 char) | `░░░░░` | `▓░░░░` | `▓▓░░░` | `▓▓▓░░` | `▓▓▓▓▓` |
| `{CONTEXT_BAR_HL}` | Horizontal bar (10 char) | `░░░░░░░░░░` | `▓▓░░░░░░░░` | `▓▓▓▓▓░░░░░` | `▓▓▓▓▓▓▓░░░` | `▓▓▓▓▓▓▓▓▓▓` |
| `{CONTEXT_BAR_V}` | Vertical block | `▁` | `▂` | `▄` | `▆` | `█` |
| `{CONTEXT_BAR_VM}` | Vertical + max | `▁▒` | `▂▒` | `▄▒` | `▆▒` | `█▒` |
| `{CONTEXT_BRAILLE}` | Braille fill | `⠀` | `⠄` | `⠤` | `⠷` | `⠿` |
| `{CONTEXT_NUMBER}` | Number emoji | `0️⃣` | `2️⃣` | `5️⃣` | `7️⃣` | `🔟` |

### Session Metadata Tokens

| Token | Source | Example | Format |
|-------|--------|---------|--------|
| `{MODEL}` | StatusLine `.model.display_name` | `Opus` | Raw string |
| `{COST}` | StatusLine `.cost.total_cost_usd` | `$0.42` | `$` + 2 decimals |
| `{DURATION}` | StatusLine `.cost.total_duration_ms` | `5m32s` | Minutes + seconds |
| `{LINES}` | StatusLine `.cost.total_lines_added` | `+156` | `+` prefix |
| `{MODE}` | Hook `permission_mode` payload | `plan` | Raw string |

### Identity Tokens

| Token | Source | Example | Available When |
|-------|--------|---------|----------------|
| `{SESSION_ICON}` | `get_session_icon()` | `🦊` or `🦊🐙` | `TAVS_IDENTITY_MODE` != `off` |
| `{DIR_ICON}` | `get_dir_icon()` | `🇩🇪` or `🇩🇪→🇯🇵` | `TAVS_IDENTITY_MODE=dual` |
| `{SESSION_ID}` | `TAVS_SESSION_ID[:8]` | `abc123de` | Claude Code (session_id in hook JSON) |

In dual mode, `compose_title()` dynamically injects guillemets around `{SESSION_ICON}`:
`{SESSION_ICON}` → `«{DIR_ICON}|{SESSION_ICON}»`. This only happens when the format
contains `{SESSION_ICON}` but not `{DIR_ICON}` (to avoid double-injection). Guillemet
cleanup handles empty tokens: `«|🦊»` → `«🦊»`, `«🇩🇪|»` → `«🇩🇪»`, `«|»` → empty.

### Project Tokens

| Token | Shows | Example | Empty when |
|-------|-------|---------|------------|
| `{PROJECT}` | The repository's folder; in a linked worktree the main repository's; outside a repository the folder's own name; `~` at home | `web-shop` | never |
| `{WORKTREE}` | A mark for a linked worktree | `⎇` | in an ordinary checkout or a submodule |
| `{NAME}` | The spec the session works on; without one in a worktree its folder; else the session's own name (`--name`, `/rename`), of `web-shop · phase 4b` the part after the last ` · ` | `phase 4b` | the session has no name of its own |
| `{PROGRESS}` | How far that spec is, as claude-statusband shows it | `[3/6]`, `[fin]` | there is no spec, or none with a status table |
| `{USAGE}` | Context as food icon and thousands of tokens | `🍫381k` | there is no claude-statusband signal file |

Project, worktree and the names of worktree and session are taken at the session's start and at each prompt. A `cd` during a turn
does not change them, and a `/rename` shows at the next prompt. The spec and its progress come from claude-statusband's
[signal file](../API_REFERENCE.md#prompt-cache-signal), so they follow the status line, also between hooks while the prompt cache is warm.
A finished spec shows only while its final checkpoint 🌟 stands: a session that goes on works on something else and shows its own name.
In a worktree a spec without phases does not replace the folder. Without claude-statusband `{NAME}` never shows a spec and `{PROGRESS}` stays empty. For a column of their
own: `{NAME:200} {PROGRESS:62}`.

### Columns

`{TOKEN:N}` gives any token a column of N points in the 13 pt font of the macOS menus, so that the titles of all windows line up in
a list. Shorter text is padded with narrow spaces; a longer name is cut in its middle (`data_7_pipelin…_fruit`). Text that
cannot be cut, such as an emoji, moves the rest of its row and breaks nothing. The widths fit only that font: in tabs and
title bars the order stays, but the columns do not line up exactly.

A title over 255 bytes, which Ghostty would ignore, first loses `{AGENTS}`, then `{USAGE}`, `{PROGRESS}` and `{NAME}`; the session ID stays.
The widths are measured by `scripts/measure-title-widths.swift`; `--check` tells whether they still fit the installed macOS.

### Prompt Cache Token

`{CACHE}` shows how long Claude Code's prompt cache stays warm. Its source is a small signal
file that the claude-statusband status line writes for each session whenever one of its fields
changes: `~/.cache/claude-statusband/signal/<session id>.env` (`TAVS_CACHE_SIGNAL_DIR` names
another folder). TAVS finds the file by the hook's session id. Any status line can write it; the
format is in the [API reference](../API_REFERENCE.md#prompt-cache-signal).

| Cache | `{CACHE}` | Example |
|-------|-----------|---------|
| 1-hour cache, more than 20 minutes left | `🔋` + minutes | `🔋55m` |
| 20 minutes or fewer, or a 5-minute cache | `🪫` + minutes | `🪫15m` |
| A keep-alive promises to keep it warm | the keep-alive's own text | `🫖2` |
| Cold (expired) | `❄️` | `❄️` |
| No usable signal file | empty | |

Minutes are rounded up, as the status line counts them. A hook composes the title from the file
as it is at that moment, and every hook restarts the worker that keeps the token current until
the next hook, in every state: it repaints when the minute changes (see the
[architecture](architecture.md#cache-signalsh-prompt-cache-signal)). That clock also runs while a
permission prompt or a question is open, when Claude Code runs no status line at all, and during a
long turn (a slow tool or a subagent), when no hook runs. From a new prompt on the token shows the
cache as the request renews it (`🔋60m` for a 1-hour cache), never the minutes from before the
prompt, until the status line's file carries a new expiry: the renewed one, or `0` when the cache
is not warm. A request that has not renewed the file within 5 minutes failed, and the token then
shows the file's own minutes again. The session's end title shows no `{CACHE}`.

**Known limit: Claude Code's own title during a turn.** Unless `CLAUDE_CODE_DISABLE_TERMINAL_TITLE`
is `1` (which full mode asks for, see the README), Claude Code writes its own title while it
works, a spinner and the session's topic (`◐ Fix login`), about once a second. The tab then shows
that title for the whole turn: TAVS still repaints `{CACHE}` at each minute and mark, but Claude
Code's next write covers it within a second. Outside a turn Claude Code writes one static title
(`✳ <name>`) when a turn ends, a dialog opens, the session is renamed (`/rename`) or a turn is
interrupted (Esc); the last two run no hook. TAVS paints after the first two, and its timer takes
the tab back from the others within a minute while the cache is warm (seen: 29 s after a
`/rename`, 6 s after an Esc). Once the cache is cold TAVS paints `❄️` and stops, so a later write
of Claude Code's stays until the next hook. Seen live on Claude Code 2.1.352 (2026-12-19); a setting
of `1` also drops Claude Code's generated session titles, which is why a setup can keep `0`.

The token is empty without claude-statusband, for agents other than Claude Code, and for a file
TAVS refuses: a symlink, another session's file, an unknown version, or a field that fails its
check. Add it where it should show, for example after the face:

```bash
TAVS_TITLE_FORMAT="{DIR_ICON} {FACE} {CACHE} {AGENTS} «{CONTEXT_FOOD}{CONTEXT_PCT}» {SESSION_ID} {BASE}"
```

While the cache is warm, the title keeps its face and `{CACHE}` after the idle stages end,
instead of turning into the plain folder name; at cold it shows `❄️` until the next hook.

The same file drives the **cache tint**: the background of a session of at least
`TAVS_CACHE_TINT_MIN_TOKENS` tokens (150000) turns yellow at 30 minutes left, orange at 20 and red
at 10, and returns to its state's own colour at cold. Over a permission prompt only red paints.
There is no tint while a keep-alive promises to keep the cache warm or the session rests at a
workflow checkpoint that waits for the person. `ENABLE_CACHE_TINT="false"` turns it off; the
title token stays.

### Checkpoint Token

`{CHECKPOINT}` shows where a workflow stops for the person, from the same signal file's
`checkpoint` field, in the complete, idle and reset titles (while no turn runs), and the question
dialog's state:

| Situation | `{CHECKPOINT}` | Tint |
|-----------|----------------|------|
| A checkpoint waits for the person | `🔖` (`TAVS_CHECKPOINT_ICON_WAITING`) | `CHECKPOINT_WAITING` |
| It waits with open questions | `❔` (`TAVS_CHECKPOINT_ICON_QUESTIONS`) | `CHECKPOINT_QUESTIONS` |
| Automation carries it on (a countdown) | `⏩` (`TAVS_CHECKPOINT_ICON_AUTO`) | `CHECKPOINT_AUTO` |
| The work is complete | `🌟` (`TAVS_CHECKPOINT_ICON_FINAL`) | none |
| A question dialog (AskUserQuestion) is open | `💬` (`TAVS_CHECKPOINT_ICON_DIALOG`) | `PERMISSION_QUESTION` |
| None of these | empty | |

A situation's tint replaces the complete, idle and reset colours (after a turn, at the idle
worker's first check, about 15 seconds) and stays until the person acts:
the next prompt, or the situation's end in the file. Every state of a running turn wins over it.
The cache tint does not paint while a situation holds. The question dialog is permission's
variant: the permission title and face with its own colour and icon. `ENABLE_CHECKPOINT_TINT="false"`
keeps the icons and drops the situations' tints. Add the token beside `{CACHE}`, for example:

```bash
TAVS_TITLE_FORMAT="{DIR_ICON} {FACE} {CACHE} {CHECKPOINT} {AGENTS} «{CONTEXT_FOOD}{CONTEXT_PCT}» {SESSION_ID} {BASE}"
```

### Data Availability

| Token | With Bridge | Without Bridge | Without Either |
|-------|-------------|----------------|----------------|
| Context tokens | Real-time % from StatusLine | Estimated from transcript | Defaults to 0% |
| `{MODEL}`, `{COST}`, `{DURATION}`, `{LINES}` | Real-time from StatusLine | Empty | Empty |
| `{MODE}` | Always available | Always available | Always available |
| `{CACHE}` | From claude-statusband's signal file | Same | Empty without that file |
| `{CHECKPOINT}` | From the signal file, and the dialog's hook | Same | Empty without either |

`{MODE}` comes from the hook payload directly, not the bridge — it's always available.
`{CACHE}` needs neither the bridge nor the transcript, only claude-statusband's signal file.

When tokens resolve to empty, guillemet-aware cleanup (`«|` → `«`, `|»` → `»`,
`«»` → empty) and space collapse (`sed 's/  */ /g'`) keep titles clean regardless of
data availability.

---

## StatusLine Bridge

The bridge enables **real-time** context window data in titles by reading Claude Code's
StatusLine JSON. It's a silent script — reads JSON from stdin, writes a state file,
produces **no stdout output**.

### How It Works

```
Claude Code StatusLine → JSON on stdin → statusline-bridge.sh → ~/.cache/tavs/context.{TTY_SAFE}
                                                                        ↑
                                                              (read by compose_title)
```

The bridge extracts `used_percentage`, `display_name`, `total_cost_usd`,
`total_duration_ms`, `total_lines_added`, `total_lines_removed` from the JSON and
writes them as key=value pairs. The state file is written atomically (mktemp+mv) and
per-TTY isolated via `{TTY_SAFE}` suffix.

### Setup

**Step 1:** Create `~/.claude/statusline.sh`:

```bash
#!/bin/bash
input=$(cat)
# TAVS bridge — silent, no output
echo "$input" | ~/.claude/plugins/cache/terminal-agent-visual-signals/tavs/*/src/agents/claude/statusline-bridge.sh
# Your statusline output (optional):
echo "$input" | jq -r '"[\(.model.display_name)] \(.context_window.used_percentage // 0)%"'
```

**Step 2:** Add to `~/.claude/settings.json`:

```json
{
  "statusLine": {
    "command": "bash ~/.claude/statusline.sh"
  }
}
```

**Step 3:** Restart Claude Code. Context tokens will now show real-time data in titles.

### Coexistence With Existing StatusLine

The bridge is designed to coexist. Your script captures stdin into `$input` first, then
pipes a copy to the bridge. The bridge consumes its own stdin (the piped JSON), not the
parent script's `$input`. Your existing statusline output continues to work normally.

### Staleness & Freshness

Bridge data is considered stale after `TAVS_CONTEXT_BRIDGE_MAX_AGE` seconds (default: 30).
Stale data is ignored and TAVS falls back to transcript estimation.

---

## Context Data Fallback Chain

Three-tier data resolution ensures context tokens work with or without the bridge:

```
1. Bridge state file exists AND fresh (< 30 seconds)?
   → Use bridge data (accurate, real-time from StatusLine JSON)

2. No bridge data? TAVS_TRANSCRIPT_PATH set and file exists?
   → Parse JSONL transcript for token counts
   → Per-agent context window sizing (200k Claude, 1M Gemini)
   → Approximate but fast, no external dependencies

3. Neither available?
   → Context percentage defaults to 0% (session start / no activity yet)
   → Metadata tokens (MODEL, COST, etc.) resolve to empty string
   → Empty metadata collapsed by space cleanup — no visual disruption
```

### Transcript Estimation Details

When no bridge is configured, TAVS parses the JSONL transcript file (path from hook
payload) to count actual token usage. It reads `usage` entries in the transcript and sums
`input_tokens`, `cache_creation_input_tokens`, and `cache_read_input_tokens`. This is
more accurate than file-size heuristics but requires the transcript file to exist.

Context window size is per-agent: Claude uses 200k, Gemini uses 1M (configurable via
`CLAUDE_CONTEXT_WINDOW_SIZE`, `GEMINI_CONTEXT_WINDOW_SIZE` in `defaults.conf`).

---

## Icon Scale Customization

All icon arrays can be overridden in `~/.tavs/user.conf`:

```bash
# Replace the 21-stage food scale
TAVS_CONTEXT_FOOD_21=("🌱" "🌿" "🍃" "🌾" "🥬" "🥦" "🥒" "🥗" "🥝" "🥑" "🍋" "🍌" "🌽" "🧀" "🍞" "🌮" "🍕" "🍔" "🍟" "🍩" "🔥")

# Replace color circles
TAVS_CONTEXT_CIRCLES_11=("⬜" "🟦" "🟦" "🟩" "🟩" "🟨" "🟧" "🟧" "🟥" "🟥" "⬛")

# Replace bar characters
TAVS_CONTEXT_BAR_FILL="█"
TAVS_CONTEXT_BAR_EMPTY="░"
```

### Default Icon Scales

All defaults are defined in `src/config/defaults.conf`:

| Array | Stages | Step | Token |
|-------|--------|------|-------|
| `TAVS_CONTEXT_FOOD_21` | 21 entries | 5% | `{CONTEXT_FOOD}` |
| `TAVS_CONTEXT_FOOD_11` | 11 entries | 10% | `{CONTEXT_FOOD_10}` |
| `TAVS_CONTEXT_CIRCLES_11` | 11 entries | 10% | `{CONTEXT_ICON}` |
| `TAVS_CONTEXT_NUMBERS` | 11 entries | 10% | `{CONTEXT_NUMBER}` |
| `TAVS_CONTEXT_BLOCKS` | 8 entries | ~14% | `{CONTEXT_BAR_V}` |
| `TAVS_CONTEXT_BRAILLE` | 7 entries | ~17% | `{CONTEXT_BRAILLE}` |

---

## Compact Context Eye

When compact face mode is active (`TAVS_FACE_MODE="compact"`), the right eye shows the
context window fill level — turning the face into a **two-signal dashboard**: left eye =
state color, right eye = context fill.

```
Ǝ[🟧 🧀]E +2 «🇩🇪|🦊» ~/proj  processing at 50%, 2 subagents
Ǝ[🟥 🍔]E «🇩🇪|🦊» ~/proj     permission at 85% — danger zone!
Ǝ[🟩 🥝]E «🇩🇪|🦊» ~/proj     complete at 25%
Ǝ[— —]E                    reset — em dash resting eyes
```

### Configuration

```bash
# In ~/.tavs/user.conf
TAVS_COMPACT_CONTEXT_EYE="mirror"   # "mirror" (default) | "true" | "false" | "waits"
TAVS_COMPACT_CONTEXT_STYLE="food"   # See style catalog below (used when context eye = "true")
```

### Mirror Mode (Default)

Both eyes show the same state color square. Context data moves to title guillemets:

```
Ǝ[🟧 🟧]E «🧀50%»   processing at 50%
Ǝ[🟥 🟥]E «🍔85%»   permission at 85%
Ǝ[🟩 🟩]E «🥝25%»   complete at 25%
Ǝ[— —]E              reset — em dash resting eyes
```

Mirror mode keeps the face simple and symmetrical while context data is shown separately
in the title format via `{CONTEXT_FOOD}` and `{CONTEXT_PCT}` tokens.

### Waits Mode

`TAVS_COMPACT_CONTEXT_EYE="waits"`: the left eye shows the state, the right eye what the session waits for. The squares sort red,
blue, orange, yellow, green, purple, brown, so a list sorted by title has the sessions that need you on top.

| Face | Situation | Needs you |
|------|-----------|-----------|
| `Ǝ[🟥 💬]E` | A question dialog is open | yes |
| `Ǝ[🟥 🟥]E` | A permission prompt is open | yes |
| `Ǝ[🟥 ⚠️]E` | An API error ended the turn; stays until the next prompt | yes |
| `Ǝ[🟦 🔖]E`, `Ǝ[🟦 ❔]E` | A workflow checkpoint waits, the second one with open questions | yes |
| `Ǝ[🟧 🟧]E`, `Ǝ[🟧 🔄]E`, `Ǝ[🟧 ⏩]E` | Working; compacting; an automation carries the checkpoint on | no |
| `Ǝ[🟨 🟨]E` | Subagents are running | no |
| `Ǝ[🟨 ⏳]E` | The turn is over, background work still runs (shells alone count for 30 minutes) | no |
| `Ǝ[🟩 🟩]E`, `Ǝ[🟩 🌟]E` | Finished; the final checkpoint | no |
| `Ǝ[🟪 🟪]E` | Resting | no |
| `Ǝ[🟫 🟫]E`, `Ǝ[🟫 —]E` | New, without a prompt so far; ended | no |

A failed tool flashes the window and leaves the title. `{CHECKPOINT}` is empty in this mode, because the eye shows it; its icons are
still set by `TAVS_CHECKPOINT_ICON_*`.

### Style Catalog

All styles at different context levels (left eye = 🟧 processing, squares theme):

| Style | 0% | 25% | 50% | 75% | 100% |
|-------|----|-----|-----|-----|------|
| `food` (default) | `Ǝ[🟧 💧]E` | `Ǝ[🟧 🥝]E` | `Ǝ[🟧 🧀]E` | `Ǝ[🟧 🍕]E` | `Ǝ[🟧 🍫]E` |
| `food_10` | `Ǝ[🟧 💧]E` | `Ǝ[🟧 🥦]E` | `Ǝ[🟧 🧀]E` | `Ǝ[🟧 🌮]E` | `Ǝ[🟧 🍫]E` |
| `circle` | `Ǝ[🟧 ⚪]E` | `Ǝ[🟧 🔵]E` | `Ǝ[🟧 🟡]E` | `Ǝ[🟧 🔴]E` | `Ǝ[🟧 ⚫]E` |
| `block` | `Ǝ[🟧 ▁]E` | `Ǝ[🟧 ▂]E` | `Ǝ[🟧 ▄]E` | `Ǝ[🟧 ▆]E` | `Ǝ[🟧 █]E` |
| `block_max` | `Ǝ[🟧 ▁▒]E` | `Ǝ[🟧 ▂▒]E` | `Ǝ[🟧 ▄▒]E` | `Ǝ[🟧 ▆▒]E` | `Ǝ[🟧 █▒]E` |
| `braille` | `Ǝ[🟧 ⠀]E` | `Ǝ[🟧 ⠄]E` | `Ǝ[🟧 ⠤]E` | `Ǝ[🟧 ⠷]E` | `Ǝ[🟧 ⠿]E` |
| `number` | `Ǝ[🟧 0️⃣]E` | `Ǝ[🟧 2️⃣]E` | `Ǝ[🟧 5️⃣]E` | `Ǝ[🟧 7️⃣]E` | `Ǝ[🟧 🔟]E` |
| `percent` | `Ǝ[🟧 0%]E` | `Ǝ[🟧 25%]E` | `Ǝ[🟧 50%]E` | `Ǝ[🟧 75%]E` | `Ǝ[🟧 100%]E` |

### Per-Agent Faces

Each agent's face frame wraps the same two-signal pattern:

| Agent | 50% Context | Reset |
|-------|-------------|-------|
| Claude | `Ǝ[🟧 🧀]E` | `Ǝ[— —]E` |
| Gemini | `ʕ🟧ᴥ🧀ʔ` | `ʕ—ᴥ—ʔ` |
| Codex | `ฅ^🟧ﻌ🧀^ฅ` | `ฅ^—ﻌ—^ฅ` |
| OpenCode | `(🟧-🧀)` | `(—-—)` |

### Subagent Count Displacement

When context eye is active, the subagent count (`+N`) moves from the right eye to the
`{AGENTS}` title token outside the face:

| Mode | Face | Title |
|------|------|-------|
| Context eye ON + 2 subagents | `Ǝ[🟧 🧀]E` | `Ǝ[🟧 🧀]E +2 «🇩🇪\|🦊» ~/proj` |
| Context eye OFF + 2 subagents | `Ǝ[🟧 +2]E` | `Ǝ[🟧 +2]E «🇩🇪\|🦊» ~/proj` |

Token suppression matrix:

| Mode | `{STATUS_ICON}` | `{AGENTS}` | `{CONTEXT_*}` |
|------|-----------------|------------|---------------|
| Standard mode | Shown | Shown | Shown |
| Compact, mirror (default) | Suppressed | **Shown** | Shown (not in eye) |
| Compact, context eye ON | Suppressed | **Shown** | Matching token suppressed |
| Compact, context eye OFF | Suppressed | Suppressed (in right eye) | Shown |

### No-Data Fallback

When no context data is available (no bridge, no transcript), the right eye falls back
to the theme status emoji — the face looks identical to standard compact mode. No broken
visual state.

### Reset State Faces

The reset state distinguishes between session-start and session-end:

| Trigger | Face | Status Icon | Purpose |
|---------|------|-------------|---------|
| `reset` (SessionStart) | Standard eyes (`Ǝ[• •]E`) | ⚪ | Fresh session — inviting |
| `reset session-end` (SessionEnd) | Em dash eyes (`Ǝ[— —]E`) | ⚪ | Session closing — muted |

Each agent has both `FACES_RESET` (session-start, multiple variants) and
`FACES_RESET_FINAL` (session-end, single em dash variant). In compact mode, session-end
shows `Ǝ[— —]E` while session-start shows theme emoji eyes with context.

### Per-Agent Customization

Via `_resolve_agent_variables()` in `theme-config-loader.sh`:

```bash
# Different context style per agent
CLAUDE_COMPACT_CONTEXT_STYLE="food"
GEMINI_COMPACT_CONTEXT_STYLE="block"

# Disable context eye for specific agent
CODEX_COMPACT_CONTEXT_EYE="false"
```

### Automatic Token Suppression

When context eye is active, the matching `{CONTEXT_*}` token is **automatically suppressed**
from the title format to avoid showing the same info twice. For example, with `food` style
the `{CONTEXT_FOOD}` token resolves to empty in the title — but `{CONTEXT_PCT}` still shows:

```
Default permission format: {FACE} {STATUS_ICON} {CONTEXT_FOOD}{CONTEXT_PCT} {BASE}
Context eye ON (food):     Ǝ[🟥 🧀]E 50% ~/proj     ← food only in eye, pct in title
Context eye OFF:           Ǝ[🟥 🟥]E 🧀50% ~/proj   ← food in title (no eye)
```

Which token is suppressed depends on the style:

| Style | Suppressed Token | Still Available |
|-------|-----------------|-----------------|
| `food` | `{CONTEXT_FOOD}` | `{CONTEXT_PCT}`, all others |
| `percent` | `{CONTEXT_PCT}` | `{CONTEXT_FOOD}`, all others |
| `block` | `{CONTEXT_BAR_V}` | `{CONTEXT_PCT}`, `{CONTEXT_FOOD}`, etc. |

### Combining Eye + Title Tokens

Use a different token in the title from what's in the eye for maximum info density:

```bash
# Food in eye + percentage in title (default behavior — no config needed)
# Result: Ǝ[🟥 🍔]E 85% ~/proj  (food in eye + number in title)

# Block in eye + food in title (custom)
TAVS_COMPACT_CONTEXT_STYLE="block"
TAVS_TITLE_FORMAT_PERMISSION="{FACE} {STATUS_ICON} {CONTEXT_FOOD}{CONTEXT_PCT} {BASE}"
# Result: Ǝ[🟥 ▇]E 🍔85% ~/proj  (block in eye + food in title)
```

---

## Key Files

| File | Purpose |
|------|---------|
| `src/core/context-data.sh` | Context data resolution, token resolvers, fallback chain |
| `src/agents/claude/statusline-bridge.sh` | Silent StatusLine bridge (reads JSON, writes state) |
| `src/core/title-columns.sh` | `{TOKEN:N}`: width table, cut and padding |
| `src/core/session-facts.sh` | `{PROJECT}`, `{WORKTREE}`, `{NAME}`, `{PROGRESS}`, `{USAGE}` |
| `src/core/title-management.sh` | `compose_title()` — per-state format selection, token substitution, guillemet injection, context eye suppression |
| `src/core/idle-worker-background.sh` | Background idle timer — uses `compose_title()` for idle/complete titles |
| `src/core/theme-config-loader.sh` | `_resolve_agent_variables()` — agent-prefixed TITLE_FORMAT_*, IDENTITY_MODE, DIR_ICON_TYPE resolution |
| `src/core/session-icon.sh` | Deterministic session identity (animal per session_id, 2-icon collision overflow) |
| `src/core/dir-icon.sh` | Directory identity (flag per cwd, worktree detection, fallback pools) |
| `src/core/identity-registry.sh` | Shared registry: round-robin assignment, mkdir locking, active-sessions index |
| `src/config/defaults.conf` | Icon arrays, per-state format defaults, identity config, bridge config |

## Related

- [Architecture](architecture.md) — System design and data flow
- [Testing](testing.md) — Verification commands for context tokens and bridge
- [Troubleshooting](../troubleshooting/overview.md) — Common issues with context data
