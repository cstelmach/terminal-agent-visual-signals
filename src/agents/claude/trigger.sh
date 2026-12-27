#!/bin/bash
# ==============================================================================
# Claude Code Trigger - Agent-Specific Entry Point
# ==============================================================================
# Sets agent identifier, extracts allowlisted metadata from hook JSON,
# and delegates to unified core trigger.
# This enables agent-specific theming (colors, faces, settings) and
# mode-aware processing colors (plan, acceptEdits, bypassPermissions).
# ==============================================================================

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"

# Set agent identifier for theme loading
export TAVS_AGENT="claude"

case "${1:-}" in
    processing|permission|complete|idle|compacting|reset|subagent-start|subagent-stop|tool_error) ;;
    *) printf 'tavs: unsupported hook state\n' >&2; exit 1 ;;
esac
_tavs_args=("$1")
case "$1:${2:-}" in
    processing:new-prompt|processing:batch|reset:session-end|permission:question|permission:notify|\
    complete:interrupted|complete:failed) _tavs_args+=("$2") ;;
esac

# "batch" at the end of a permission route: this session's routes also send PostToolBatch. A session that started before
# that route came keeps its old ones, and nothing would tell TAVS there that a prompt was refused with a comment.
unset TAVS_HOOK_BATCH
[[ "$1" != permission || "${!#}" != batch ]] || export TAVS_HOOK_BATCH=1

# PostToolBatch follows every batch of tools, but matters only to an open dialog: a refusal with a comment sends no
# other hook. Without a dialog of this session (of any, when Claude Code names none in the environment) it ends here,
# before the payload is read and without a process.
if [[ "$1:${2:-}" == processing:batch ]]; then
    source "$SCRIPT_DIR/../../core/turn-state.sh"
    tavs_turn_any_dialog "${CLAUDE_CODE_SESSION_ID:-}" || exit 0
fi

unset _TAVS_HOOK_PAYLOAD
source "$SCRIPT_DIR/../../core/organizer-state.sh"
if [[ -t 0 ]]; then
    _tavs_organizer_intake claude "$PPID" </dev/null || :
else
    _tavs_organizer_intake claude "$PPID" || :
fi

# A session without a terminal inside another one's tool call (claude -p): the terminal is the outer session's
[[ "${TAVS_HOOK_NESTED:-}" != 1 ]] || exit 0

exec "$SCRIPT_DIR/../../core/trigger.sh" "${_tavs_args[@]}" </dev/null
