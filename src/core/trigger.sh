#!/bin/bash
# ==============================================================================
# TAVS - Terminal Agent Visual Signals — Unified Trigger
# ==============================================================================
# Single entry point for all agent visual state changes.
# Used by Claude, Gemini, and (future) Codex hooks.
# ==============================================================================

# ==============================================================================
# TAVS_STATUS KILL SWITCH
# ==============================================================================
# Exit immediately if TAVS_STATUS environment variable is set to disabled.
# This allows users to run agents without visual signals by setting:
#   TAVS_STATUS=false claude
#   TAVS_STATUS=0 gemini
#
# Recognized disabled values (case-insensitive): false, 0, off, no, disabled
# ==============================================================================
_tavs_status_lower=$(printf '%s' "$TAVS_STATUS" | tr '[:upper:]' '[:lower:]')
case "$_tavs_status_lower" in
    false|0|off|no|disabled)
        exit 0
        ;;
esac
unset _tavs_status_lower

unset _TAVS_HOOK_PAYLOAD
case "${1:-}" in
    processing|permission|complete|idle|compacting|reset|subagent|subagent-start|subagent-stop|tool_error|tool-error|replay) ;;
    *) printf 'tavs: unsupported signal state\n' >&2; exit 1 ;;
esac

# ==============================================================================
# Mute state is evaluated after all helpers have loaded, before dispatch.
# ==============================================================================
_TAVS_SUPPRESS_OUTPUT=0

# Resolve Script Directory and Project Root
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" && pwd )"
CORE_DIR="$SCRIPT_DIR"

# Source Core Modules
# Note: mute-gate.sh is sourced early (defines helpers) but init is deferred
# until after terminal-osc-sequences.sh resolves TTY_DEVICE/TTY_SAFE.
# palette-mode-helpers.sh must come before idle-worker-background.sh.
source "$CORE_DIR/mute-gate.sh"
source "$CORE_DIR/theme-config-loader.sh"
source "$CORE_DIR/session-state.sh"
source "$CORE_DIR/turn-state.sh"          # Open dialogs, the running turn, work left after it
source "$CORE_DIR/session-facts.sh"       # Project, worktree, name and usage of the session
source "$CORE_DIR/terminal-osc-sequences.sh"
source "$CORE_DIR/spinner.sh"
source "$CORE_DIR/palette-mode-helpers.sh"
source "$CORE_DIR/cache-signal.sh"        # Prompt cache signal: {CACHE} and the cache tint
source "$CORE_DIR/idle-worker-background.sh"
source "$CORE_DIR/terminal-detection.sh"
source "$CORE_DIR/backgrounds.sh"
source "$CORE_DIR/title-management.sh"
source "$CORE_DIR/subagent-counter.sh"  # Subagent tracking
source "$CORE_DIR/session-icon.sh"     # Session icon per terminal tab
source "$CORE_DIR/dir-icon.sh"        # Dir icon read (get_dir_icon) — assign needs registry via _load_identity_modules
source "$CORE_DIR/context-data.sh"    # Context window data for title tokens
source "$CORE_DIR/board-record.sh"    # The terminal's record for the board

# Source iTerm2-specific title detection if applicable
[[ "$TERM_PROGRAM" == "iTerm.app" && -f "$CORE_DIR/title-iterm2.sh" ]] && \
    source "$CORE_DIR/title-iterm2.sh"

# Mute gate stage-1: now that TTY_SAFE is resolved, validate liveness,
# register the active TTY, and suppress current nonbackground signals if muted.
_tavs_mute_gate_init

# === DEBUG LOGGING ===
debug_log_invocation() {
    [[ "$DEBUG_ALL" != "1" ]] && return 0
    local state="$1" agent="${TAVS_AGENT:-unknown}" ts
    case "$agent" in claude|codex|gemini|opencode) ;; *) agent=unknown ;; esac
    ts=$(date +%Y%m%d-%H%M%S)
    local context_available=0
    [[ "${TAVS_ORGANIZER_INTAKE:-0}" == 1 ]] && context_available=1
    _tavs_debug_append "$DEBUG_LOG_DIR/${ts}-$$-${state}.log" \
        "pid=$$ agent=$agent state=$state context_available=$context_available"
}

# === TITLE TRACE LOGGING ===
# Dedicated title trace log — records compose_title input/output for each state
debug_log_title_trace() {
    [[ "$DEBUG_ALL" != "1" ]] && return 0
    local state="$1"
    case "$state" in
        processing|permission|complete|error|background|idle|idle_[0-9]*|compacting|reset|subagent|tool_error) ;;
        *) state=unknown ;;
    esac
    _tavs_debug_append "$DEBUG_LOG_DIR/title-trace.log" "event=title-update state=$state"
}

# Log this invocation
debug_log_invocation "$@"

# Exit silently if no TTY available. A session's end still removes the session's record.
if [[ -z "$TTY_DEVICE" ]]; then
    [[ "$1:${2:-}" != reset:session-end ]] || tavs_record_remove
    exit 0
fi

# What the hook means for its session's turn and open dialogs, and whether it may touch the terminal at all: a
# hook that leaves does so before the observation, so that the shown state's timer keeps the terminal.
if [[ "$1" != replay && "${TAVS_ORGANIZER_SYNTHETIC:-0}" != 1 ]]; then
    tavs_turn_gate "$@" || exit 0
    set -- "$_TAVS_HOOK_STATE" "$_TAVS_HOOK_ARG"
fi

# A SubagentStop while no turn runs changes nothing: Claude Code fires one for its own internal agents
# too (the session recap 180 s after a turn, a mod's fork), with no SubagentStart before it. It leaves
# before the observation, so that the resting state's timer keeps the terminal. A turn's end writes its state only after
# its render: a working state from before that end is over too. In eye mode "waits" one from after it is as well (a late
# hook wrote it): the gate above lets no hook work on after the turn there.
if [[ "$1" == subagent-stop && "${_TAVS_DIALOG_CLOSED:-0}" != 1 ]] && read_session_state; then
    [[ -z "${_TAVS_TURN_ENDED:-}" ]] || { ! tavs_waits_mode && (( SESSION_TIME > _TAVS_TURN_ENDED )); } || SESSION_STATE=ending
    case "$SESSION_STATE" in
        processing|subagent|compacting|tool_error) ;;
        *) if [[ "$SESSION_STATE" == ending ]] || (( $(get_subagent_count) <= 1 )); then
               decrement_subagent_count >/dev/null
               exit 0
           fi ;;
    esac
fi

# Helper: Queue ordinary palette values in the current managed render.
_apply_palette_if_enabled() {
    should_enable_palette_theming || return 0
    local mode
    mode=$(_get_palette_mode)
    send_osc_palette "$mode"
}

# Helper: Reset palette if enabled
_reset_palette_if_enabled() {
    should_enable_palette_theming || return 0
    send_osc_palette_reset
}

# Helper: Check if we should send title for current state
# Returns 0 (true) if title should be sent, 1 (false) to skip
# Respects TAVS_TITLE_MODE: full (all), skip-processing (skip processing), off (none)
should_send_title() {
    local state="${1:-}"

    # Master toggle must be on
    [[ "$ENABLE_TITLE_PREFIX" != "true" ]] && return 1

    # Check title mode
    case "$TAVS_TITLE_MODE" in
        "full"|"prefix-only")
            # Send title for all states (prefix-only preserves user names but still updates)
            return 0
            ;;
        "skip-processing")
            # Skip only processing state (let Claude Code handle it)
            [[ "$state" == "processing" ]] && return 1
            return 0
            ;;
        "off")
            # Never send titles
            return 1
            ;;
        *)
            # Default: skip-processing behavior
            [[ "$state" == "processing" ]] && return 1
            return 0
            ;;
    esac
}

# === IDENTITY SYSTEM HELPERS ===
# Lazy-load identity modules only when needed (reset and new-prompt).
# Most hook invocations (~10+ per prompt) don't need identity logic.
_load_identity_modules() {
    [[ "${_TAVS_IDENTITY_LOADED:-}" == "true" ]] && return 0
    source "$CORE_DIR/identity-registry.sh"
    source "$CORE_DIR/dir-icon.sh"
    _TAVS_IDENTITY_LOADED="true"
}

# Re-validate identity on each UserPromptSubmit (new-prompt).
# - Session: idempotent assign_session_icon handles key changes + collision re-check
# - Directory: always re-check (cwd may have changed between prompts)
# Per spec Decision D14: re-evaluated at SessionStart + UserPromptSubmit.
_revalidate_identity() {
    local _default_mode="dual"
    local _id_mode="${IDENTITY_MODE:-${TAVS_IDENTITY_MODE:-$_default_mode}}"
    [[ "$_id_mode" == "off" ]] && return 0

    # Session: assign_session_icon is idempotent — on cache hit with same key,
    # it re-checks collision status only. On key mismatch, it re-assigns.
    assign_session_icon

    # Directory: assign/update (only in dual mode; single = session only)
    [[ "$_id_mode" == "dual" ]] && assign_dir_icon
}

# A prompt's own work, also when its colour is refused
_tavs_new_prompt() {
    [[ "${TAVS_ORGANIZER_SYNTHETIC:-0}" != 1 ]] || return 0
    # The request renews the prompt cache: {CACHE} shows it renewed from here (P.11)
    tavs_cache_mark_prompt
    reset_subagent_count
    # Revalidate identity: re-check collision status + assign/update dir icon
    _default_mode_p="dual"
    if [[ "${IDENTITY_MODE:-${TAVS_IDENTITY_MODE:-$_default_mode_p}}" != "off" ]]; then
        _load_identity_modules
        _revalidate_identity
    fi
}

# The legacy debug command reconciles current typed intent, never cached OSC.
if [[ "${1:-}" == "replay" ]]; then
    local_tty_safe="${2:-}"
    case "$local_tty_safe" in
        _dev_ttys[0-9]*|dev_ttys[0-9]*) ;;
        *) printf 'Usage: %s replay <tty_safe>\n' "$0" >&2; exit 1 ;;
    esac
    local_tty_dev="${local_tty_safe#_}"
    local_tty_dev="/${local_tty_dev//_//}"
    _tavs_managed_reconcile "$local_tty_dev" || {
        printf 'tavs: current background reconciliation unavailable\n' >&2
        exit 1
    }
    exit 0
fi

# A state that the grace period refuses (a lower one right after a higher one) paints nothing. It leaves here, before the
# observation, like a hook that an open dialog stops: the shown state keeps the terminal, its timer and the repeat of its
# render. A hook that goes on from here paints the whole state. A dialog that just closed needs no protection.
case "$1" in
    processing) [[ "${_TAVS_DIALOG_CLOSED:-0}" == 1 ]] || should_change_state processing ;;
    compacting) should_change_state compacting ;;
    subagent|subagent-start) should_change_state subagent ;;
esac || {
    case "$1:${2:-}" in
        processing:new-prompt) _tavs_new_prompt ;;
        subagent*) [[ "${TAVS_ORGANIZER_SYNTHETIC:-0}" == 1 ]] || increment_subagent_count ;;
    esac
    exit 0
}

_observation_state="$1"
case "$_observation_state" in
    subagent-start|subagent-stop) _observation_state=subagent ;;
    tool-error) _observation_state=tool_error ;;
esac
_tavs_organizer_begin "$_observation_state" "${2:-}"
unset _observation_state

# Main Logic
STATE="${1:-}"
_tavs_render_begin

case "$STATE" in
    processing)
        # On new prompt (UserPromptSubmit): reset subagent counter + revalidate identity
        [[ "${2:-}" != "new-prompt" ]] || _tavs_new_prompt
        if [[ "$ENABLE_PROCESSING" == "true" ]]; then
            should_send_bg_color && send_osc_bg "$COLOR_PROCESSING"
            _apply_palette_if_enabled
            # Use new title system with user override detection
            should_send_title "processing" && set_tavs_title "processing"
            set_state_background_image "processing"
        else
            should_send_bg_color && send_osc_bg "reset"
            _reset_palette_if_enabled
            should_send_title "processing" && reset_tavs_title
            clear_background_image
        fi
        send_bell_if_enabled "$STATE"
        # Synthetic restoration paints only; a live timer belongs to a newer hook.
        if [[ "${TAVS_ORGANIZER_SYNTHETIC:-0}" != 1 ]]; then
            record_state "$STATE"
            # The turn's timer keeps {CACHE} current until the next hook (P.11)
            _tavs_cache_restart processing "${_TAVS_STATE_TIME_MS:-}"
        fi
        ;;

    permission)
        # A question dialog (AskUserQuestion; the hook's argument "question") is permission's question
        # variant: its own colour and the dialog's icon in {CHECKPOINT}. The notification that follows
        # a prompt ("notify") keeps the variant the open prompt has.
        _tavs_permission_base=permission
        if [[ "${2:-}" == question ]]; then
            _tavs_permission_base=question
        elif [[ "${2:-}" == notify ]] && read_session_state && [[ "$SESSION_STATE" == question ]]; then
            _tavs_permission_base=question
        fi
        if [[ "$ENABLE_PERMISSION" == "true" ]]; then
            _tavs_permission_bg="$COLOR_PERMISSION"
            if [[ "$_tavs_permission_base" == question ]]; then
                _tavs_permission_bg="${COLOR_PERMISSION_QUESTION:-$COLOR_PERMISSION}"
                _TAVS_DIALOG=1
            fi
            should_send_bg_color && send_osc_bg "$_tavs_permission_bg"
            _apply_palette_if_enabled
            # Use new title system with user override detection
            should_send_title "permission" && set_tavs_title "permission"
            set_state_background_image "permission"
        fi
        send_bell_if_enabled "$STATE"
        record_state "$_tavs_permission_base"
        # The prompt cache keeps counting while the prompt hides the status line
        _tavs_cache_restart "$_tavs_permission_base" "${_TAVS_STATE_TIME_MS:-}"
        # The row, written first so that no other hook paints the same prompt meanwhile, says that a prompt is on the screen.
        # A newer hook can own the terminal, whether this render was refused, lost or is painted over in a moment. If the newest
        # one shows a prompt, often this very one, the row is right. If it is a parallel call's result, the row takes the state
        # that this one shows, or no later hook shows the prompt. A newer hook leaves its line before it writes its row, so none
        # is missed here.
        if _tavs_hook_overtaken; then
            _tavs_hook_newest
            if [[ -n "$_TAVS_NEWEST_STATE" && "$_TAVS_NEWEST_STATE" != permission ]] && read_session_state \
                && [[ "$SESSION_STATE $SESSION_TIME" == "$_tavs_permission_base ${_TAVS_STATE_TIME_MS:-}" ]]; then
                if [[ "$_TAVS_NEWEST_STATE" == complete ]]; then
                    tavs_turn_read || true
                    tavs_turn_end_state
                    _TAVS_NEWEST_STATE="$_TAVS_END_STATE"
                fi
                record_state "$_TAVS_NEWEST_STATE"
            fi
        fi
        ;;

    complete)
        # The end of a turn is never refused by the grace period: no later hook would repeat it. Under load the hooks
        # of a short turn run side by side, and the last working state is then written just before this one. "resume"
        # shows again how the turn ended (after a dialog of a background subagent, or a compaction).
        [[ "${2:-}" == resume ]] || reset_subagent_count  # Reset subagent tracking on complete

        # An API error waits for the person (the calm red of a question); background work goes on (eye mode "waits")
        tavs_turn_end_state
        _tavs_end="$_TAVS_END_STATE"
        case "$_tavs_end" in
            error) _tavs_end_bg="${COLOR_PERMISSION_QUESTION:-$COLOR_PERMISSION}" _tavs_end_image=permission ;;
            background) _tavs_end_bg="$COLOR_SUBAGENT" _tavs_end_image=subagent ;;
            *) _tavs_end_bg="$COLOR_COMPLETE" _tavs_end_image=complete ;;
        esac

        if [[ "$ENABLE_COMPLETE" == "true" ]]; then
            should_send_bg_color && send_osc_bg "$_tavs_end_bg"
            _apply_palette_if_enabled
            # Use new title system with user override detection
            should_send_title "$_tavs_end" && set_tavs_title "$_tavs_end"
            set_state_background_image "$_tavs_end_image"
        else
            should_send_bg_color && send_osc_bg "reset"
            _reset_palette_if_enabled
            should_send_title "complete" && reset_tavs_title
            clear_background_image
        fi

        [[ "${2:-}" == resume ]] || send_bell_if_enabled "$STATE"

        # The render first: a stale Stop (a newer hook owns the terminal) ends no timer, starts none
        _tavs_timers_supersede || exit 0
        _tavs_record "$_tavs_end"
        # Neither an API error nor background work fades: their timers keep the prompt cache's minutes, and end a
        # session "at work" that has only shells left
        if [[ "$_tavs_end" != complete ]]; then
            record_state "$_tavs_end"
            if [[ "$_tavs_end" == error ]]; then _tavs_cache_start error "${_TAVS_STATE_TIME_MS:-}"
            else _tavs_background_start "${_TAVS_STATE_TIME_MS:-}"; fi
            _tavs_repeat_start
            exit 0
        fi
        # Start Idle Timer (redirect fds to prevent parent blocking)
        ( unified_timer_worker "$TTY_DEVICE" ) </dev/null >/dev/null 2>&1 &
        _tavs_timer_register "$!"
        disown 2>/dev/null || true
        ;;

    idle)
        # A new notification must transfer its delivery into a new timer. At a workflow checkpoint
        # whose tinted situation holds, the cache phase takes it over at once, with no idle frame
        # in between (also with ENABLE_IDLE off).
        if tavs_cache_load && { tavs_cache_eval "$(date +%s)"; [[ -n "$_TAVS_CHECKPOINT_TINT" ]]; }; then
            _tavs_cache_restart reset
        elif [[ "$ENABLE_IDLE" == "true" ]]; then
            should_send_bg_color && send_osc_bg "${UNIFIED_STAGE_COLORS[1]}"
            _apply_palette_if_enabled
            should_send_title "idle" && set_tavs_title "idle_1"
            set_state_background_image "idle"
            _tavs_timers_supersede || exit 0
            _tavs_record idle
            ( unified_timer_worker "$TTY_DEVICE" idle ) </dev/null >/dev/null 2>&1 &
            _tavs_timer_register "$!"
            disown 2>/dev/null || true
        fi
        ;;

    compacting)
        if [[ "$ENABLE_COMPACTING" == "true" ]]; then
            should_send_bg_color && send_osc_bg "$COLOR_COMPACTING"
            _apply_palette_if_enabled
            # Use new title system with user override detection
            should_send_title "compacting" && set_tavs_title "compacting"
            set_state_background_image "compacting"
        fi
        send_bell_if_enabled "$STATE"
        record_state "$STATE"
        _tavs_cache_restart compacting "${_TAVS_STATE_TIME_MS:-}"
        ;;

    reset)
        # SessionEnd: release identity icons before reset cleanup
        if [[ "${2:-}" == "session-end" ]]; then
            _load_identity_modules
            release_session_icon 2>/dev/null || true
            release_dir_icon 2>/dev/null || true
        fi

        reset_subagent_count  # Reset subagent tracking on session reset
        # Validate the background before emitting palette or title signals
        should_send_bg_color && send_osc_bg "reset"
        _reset_palette_if_enabled
        clear_background_image
        send_bell_if_enabled "$STATE"
        record_state "$STATE"
        reset_spinner

        if [[ "${2:-}" != "session-end" ]]; then
            # SessionStart: initialize spinner + assign identity icons
            [[ "$TAVS_SESSION_IDENTITY" == "true" ]] && init_session_spinner

            # Assign session icon BEFORE title (so compose_title includes it)
            _default_mode_r="dual"
            _id_mode_r="${IDENTITY_MODE:-${TAVS_IDENTITY_MODE:-$_default_mode_r}}"
            if [[ "$_id_mode_r" != "off" ]]; then
                _load_identity_modules
                assign_session_icon
                # Assign dir icon now (dual mode only)
                if [[ "$_id_mode_r" == "dual" ]]; then
                    assign_dir_icon
                fi
            elif [[ "${ENABLE_SESSION_ICONS:-true}" == "true" ]]; then
                assign_session_icon  # Legacy random (IDENTITY_MODE=off)
            fi
        fi

        # Flag session-end for compact face (em dash vs ⚪ distinction)
        [[ "${2:-}" == "session-end" ]] && _TAVS_RESET_FINAL="true"

        # Clear stale title state, then set composed title (includes session icon)
        clear_title_state 2>/dev/null || true
        should_send_title "reset" && set_tavs_title "reset"
        if [[ "${2:-}" == "session-end" ]]; then
            # The session's end ends every timer it supersedes, and its own prompt mark (P.11, R26)
            _tavs_cache_restart ""
            tavs_record_remove
            tavs_cache_clear_prompt
        else
            # A resumed session's warm prompt cache gets its clock
            _tavs_cache_restart reset "${_TAVS_STATE_TIME_MS:-}"
        fi
        ;;

    # ===========================================================================
    # NEW: Subagent State (SubagentStart hook)
    # ===========================================================================
    # Fires when Task tool spawns a subagent (Explore, Plan, Bash, custom)
    subagent|subagent-start)
        [[ "${TAVS_ORGANIZER_SYNTHETIC:-0}" == 1 ]] || increment_subagent_count
        if [[ "$ENABLE_SUBAGENT" == "true" ]]; then
            should_send_bg_color && send_osc_bg "$COLOR_SUBAGENT"
            _apply_palette_if_enabled
            should_send_title "subagent" && set_tavs_title "subagent"
            set_state_background_image "subagent"
        fi
        send_bell_if_enabled "subagent"
        if [[ "${TAVS_ORGANIZER_SYNTHETIC:-0}" != 1 ]]; then
            record_state "subagent"
            _tavs_cache_restart subagent "${_TAVS_STATE_TIME_MS:-}"
        fi
        ;;

    # ===========================================================================
    # NEW: Subagent Stop (SubagentStop hook)
    # ===========================================================================
    # Fires when a subagent completes. Decrements counter.
    # If no more subagents, returns to processing state.
    subagent-stop)
        remaining_count=$(decrement_subagent_count)

        if [[ $remaining_count -eq 0 ]]; then
            # All subagents done - return to processing state
            [[ "$DEBUG_ALL" == "1" ]] && echo "[TAVS] All subagents complete, returning to processing" >&2

            if [[ "$ENABLE_PROCESSING" == "true" ]]; then
                should_send_bg_color && send_osc_bg "$COLOR_PROCESSING"
                _apply_palette_if_enabled
                should_send_title "processing" && set_tavs_title "processing"
                set_state_background_image "processing"
            fi
            record_state "processing"
            _tavs_cache_restart processing "${_TAVS_STATE_TIME_MS:-}"
        else
            [[ "$DEBUG_ALL" == "1" ]] && echo "[TAVS] Subagent complete, $remaining_count still active" >&2
            # The state stays, and its title takes the new count. Its colour comes along: from here on this hook owns the
            # terminal, so nobody else would bring back one that was lost, or end a tool error's flash.
            # When its dialog went with it, that is the working state, whatever a busy table still says.
            if [[ "${_TAVS_DIALOG_CLOSED:-0}" == 1 ]]; then record_state "subagent"; SESSION_STATE=subagent
            else read_session_state || SESSION_STATE=subagent; fi
            _tavs_stop_state="" _tavs_stop_bg=""
            case "$SESSION_STATE" in
                processing) [[ "$ENABLE_PROCESSING" != "true" ]] || _tavs_stop_state=processing _tavs_stop_bg="$COLOR_PROCESSING" ;;
                compacting) [[ "$ENABLE_COMPACTING" != "true" ]] || _tavs_stop_state=compacting _tavs_stop_bg="$COLOR_COMPACTING" ;;
                subagent|tool_error) [[ "$ENABLE_SUBAGENT" != "true" ]] || _tavs_stop_state=subagent _tavs_stop_bg="$COLOR_SUBAGENT" ;;
            esac
            if [[ -n "$_tavs_stop_state" ]]; then
                should_send_bg_color && send_osc_bg "$_tavs_stop_bg"
                _apply_palette_if_enabled
                set_state_background_image "$_tavs_stop_state"
            fi
            # An open prompt keeps its title: a session without the PostToolBatch route tracks no dialog that would stop this hook
            case "$SESSION_STATE" in
                permission|question) ;;
                *) should_send_title "subagent" && set_tavs_title "subagent" ;;
            esac
            # The row stays as it is (subagents still run, or a dialog is open): the timer restarts
            # for the state it holds, with its time
            if [[ "${_TAVS_DIALOG_CLOSED:-0}" == 1 ]]; then _tavs_cache_restart subagent "${_TAVS_STATE_TIME_MS:-}"
            elif [[ "$SESSION_STATE" == compacting ]]; then _tavs_cache_restart_held compacting
            else _tavs_cache_restart_held subagent; fi
        fi
        ;;

    # ===========================================================================
    # NEW: Tool Error State (PostToolUseFailure hook)
    # ===========================================================================
    # Fires when a tool execution fails. Shows brief error indication.
    tool_error|tool-error)
        # Don't check should_change_state - errors should always show briefly
        if [[ "$ENABLE_TOOL_ERROR" == "true" ]]; then
            should_send_bg_color && send_osc_bg "$COLOR_TOOL_ERROR"
            _apply_palette_if_enabled
            # In eye mode "waits" the title stays: the session goes on working, and the row must not jump. Only a
            # dialog that this error answered gives way to the working title.
            _tavs_error_title=tool_error
            if tavs_waits_mode; then
                _tavs_error_title=""
                [[ "${_TAVS_DIALOG_CLOSED:-0}" == 1 ]] && _tavs_turn_title tool_error && _tavs_error_title="$_TAVS_TURN_TITLE"
            fi
            [[ -n "$_tavs_error_title" ]] && should_send_title "$_tavs_error_title" && set_tavs_title "$_tavs_error_title"
            set_state_background_image "tool_error"
        fi
        send_bell_if_enabled "tool_error"
        record_state "tool_error"
        # The timer of the turn the flash returns to (its title follows the restoration below)
        _tavs_cache_restart tool_error "${_TAVS_STATE_TIME_MS:-}"

        _tavs_render_flush || true
        # Auto-return to previous state after 1.5 seconds
        # Use background process to avoid blocking the hook
        (
            sleep 1.5
            for restore_wait in .05 1 2 4 ""; do
                restore_result=0
                _tavs_managed_check_context || restore_result=$?
                if [[ "$restore_result" == 0 ]]; then
                    # Recheck current delivery on every attempt; never revive superseded work.
                    if has_active_subagents 2>/dev/null; then
                        TAVS_ORGANIZER_SYNTHETIC=1 "$SCRIPT_DIR/trigger.sh" subagent || restore_result=$?
                    else
                        TAVS_ORGANIZER_SYNTHETIC=1 "$SCRIPT_DIR/trigger.sh" processing || restore_result=$?
                    fi
                fi
                case "$restore_result" in
                    0|3) exit 0 ;;
                    1) ;;
                    *) exit "$restore_result" ;;
                esac
                [[ -z "$restore_wait" ]] || sleep "$restore_wait"
            done
            exit "$restore_result"
        ) </dev/null >/dev/null 2>&1 &
        disown 2>/dev/null || true
        ;;

    *)
        echo "Usage: $0 {permission|idle|complete|processing|compacting|reset|subagent|subagent-stop|tool_error}" >&2
        exit 1
        ;;
esac

render_result=0
_tavs_render_flush || render_result=$?
if [[ "${TAVS_ORGANIZER_SYNTHETIC:-0}" == 1 ]]; then
    # The flash of a tool error is over, for the record too
    [[ "$render_result" == 3 ]] || _tavs_record "$STATE"
    exit "$render_result"
fi
exit 0
