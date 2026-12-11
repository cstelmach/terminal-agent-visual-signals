#!/bin/bash
# ==============================================================================
# TAVS - Terminal Agent Visual Signals — Idle Worker
# ==============================================================================
# Contains the logic for the background idle timer.
#
# Note: This file uses shared helper functions from palette-mode-helpers.sh:
#   - should_send_bg_color()  - Decides whether to send background color
#   - _get_palette_mode()     - Gets current palette mode (dark/light)
#
# These are sourced by trigger.sh before idle-worker-background.sh, so they are available.
#
# Backgrounds and forced resets use native validation; muted signals are discarded.
# ==============================================================================

# Helper: Queue palette values for the current managed render.
_idle_send_palette() {
    local mode="$1"

    type should_enable_palette_theming &>/dev/null || return 0
    should_enable_palette_theming || return 0

    send_osc_palette "$mode"
}

# Helper: Queue a palette reset in the current managed render.
_idle_reset_palette() {
    type should_enable_palette_theming &>/dev/null || return 0
    should_enable_palette_theming || return 0
    send_osc_palette_reset
}

# Calculate current stage from elapsed seconds
get_unified_stage() {
    local elapsed=$1
    local cumulative=0
    RESULT_STAGE=0

    for duration in "${UNIFIED_STAGE_DURATIONS[@]}"; do
        cumulative=$((cumulative + duration))
        if [[ $elapsed -lt $cumulative ]]; then
            return
        fi
        RESULT_STAGE=$((RESULT_STAGE + 1))
    done
}

kill_idle_timer() {
    read_session_state || return 0
    if [[ -n "$SESSION_TIMER_PID" ]] && kill -0 "$SESSION_TIMER_PID" 2>/dev/null; then
        kill "$SESSION_TIMER_PID" 2>/dev/null || true
        [[ "$IDLE_DEBUG" == "1" ]] && echo "[$(date)] kill_idle_timer: killed PID $SESSION_TIMER_PID" >> "$IDLE_DEBUG_LOG"
    fi
}

cleanup_stale_timers() {
    local stale_pids
    stale_pids=$(pgrep -f "unified_timer_worker.*${TTY_DEVICE}" 2>/dev/null) || true

    if [[ -n "$stale_pids" ]]; then
        for pid in $stale_pids;
 do
            kill "$pid" 2>/dev/null || true
            [[ "$IDLE_DEBUG" == "1" ]] && echo "[$(date)] cleanup_stale_timers: killed stale PID $pid" >> "$IDLE_DEBUG_LOG"
        done
    fi
}

# The main worker function
unified_timer_worker() {
    local tty_device="$1"
    export TAVS_ORGANIZER_SYNTHETIC=1
    local start_seconds=$SECONDS
    local current_stage=0
    local last_applied_stage=-1
    local initial_state=complete
    if [[ "${2:-}" == idle ]]; then
        start_seconds=$((SECONDS - UNIFIED_STAGE_DURATIONS[0]))
        initial_state=idle
    fi

    local max_runtime=${MAX_TIMER_RUNTIME:-450}

    trap 'exit 0' TERM INT

    local my_pid
    my_pid=$( sh -c 'echo $PPID' )

    # Keep the inherited delivery context so superseded workers cannot paint.
    TTY_DEVICE="$tty_device"
    TTY_SAFE="${TTY_DEVICE//\//_}"

    local SHORT_CWD
    SHORT_CWD=$(get_short_cwd)

    local SESSION_ICON=""
    if [[ "${ENABLE_SESSION_ICONS:-false}" == "true" ]] && type get_session_icon &>/dev/null; then
        SESSION_ICON=$(get_session_icon 2>/dev/null)
    fi

    write_session_state "$initial_state" "$my_pid"

    [[ "$IDLE_DEBUG" == "1" ]] && echo "[$(date)] Unified timer started, tty=$tty_device, pid=$my_pid" >> "$IDLE_DEBUG_LOG"

    while true; do
        sleep "$UNIFIED_CHECK_INTERVAL"

        [[ ! -w "$tty_device" ]] && continue

        # Re-check mute state each tick (mute can change during worker lifetime)
        if type _tavs_check_mute_state &>/dev/null; then
            _tavs_check_mute_state || true
        fi

        # Check for skip signal (Jump form Complete -> Idle)
        if check_and_clear_skip_signal && [[ $current_stage -eq 0 ]]; then
            [[ "$IDLE_DEBUG" == "1" ]] && echo "[$(date)] Skip signal received" >> "$IDLE_DEBUG_LOG"
            start_seconds=$((SECONDS - UNIFIED_STAGE_DURATIONS[0]))
        fi

        local elapsed=$(( SECONDS - start_seconds ))
        get_unified_stage $elapsed
        current_stage=$RESULT_STAGE

        # Safety Timeout
        if [[ $elapsed -ge $max_runtime ]]; then
            [[ "$IDLE_DEBUG" == "1" ]] && echo "[$(date)] Max runtime reached" >> "$IDLE_DEBUG_LOG"

            _tavs_managed_forced_reset "$SHORT_CWD" || true
            return 0
        fi

        # Completion Check
        if [[ $current_stage -ge ${#UNIFIED_STAGE_COLORS[@]} ]]; then
            write_session_state "reset" "$my_pid"
            # A warm prompt cache keeps the worker on as its clock (cache phase, below)
            if type tavs_cache_load &>/dev/null && tavs_cache_load; then
                tavs_cache_eval "$(date +%s)"
                if [[ "$_TAVS_CACHE_COLD" != 1 ]]; then
                    _tavs_cache_phase "$tty_device" reset
                    return 0
                fi
            fi
            continue
        fi

        # State Transition
        if [[ $current_stage -ne $last_applied_stage ]]; then
            _tavs_render_begin

            if [[ $current_stage -eq 0 ]]; then
                write_session_state "complete" "$my_pid"
            else
                write_session_state "idle" "$my_pid"
            fi

            local stage_color="${UNIFIED_STAGE_COLORS[$current_stage]}"
            local stage_status_icon="${UNIFIED_STAGE_STATUS_ICONS[$current_stage]}"

            # Native flush validates the whole synthetic render under the writer lock.
            if should_send_bg_color; then
                send_osc_bg "$stage_color"
            fi

            if [[ "$stage_color" == "reset" ]]; then
                _idle_reset_palette
            else
                _idle_send_palette "$(_get_palette_mode)"
            fi

            # Apply Title using compose_title()
            if [[ "$ENABLE_TITLE_PREFIX" == "true" ]] && type compose_title &>/dev/null; then
                _TAVS_CONTEXT_LOADED=""

                local title_state
                if [[ $current_stage -eq 0 ]]; then
                    title_state="complete"
                else
                    title_state="idle_${current_stage}"
                fi

                local title
                title=$(compose_title "$title_state" "$SHORT_CWD")
                _tavs_render_queue title "$title"
            fi

            local render_result=0
            _tavs_render_flush || render_result=$?
            [[ "$render_result" == 3 ]] && return 0
            [[ "$render_result" == 0 ]] && last_applied_stage=$current_stage
        fi
    done
}

# ==============================================================================
# CACHE PHASE
# ==============================================================================
# Between hooks the worker is the prompt cache's clock (cache-signal.sh): it paints the cache
# tint's stages and keeps {CACHE} in the title current until the cache is cold, then paints its
# state's own background with ❄️ in the title and ends. Claude Code runs no status line while a
# permission prompt or a question is open, so this clock keeps counting there too. A worker can
# paint only until the next hook (the managed helper refuses an older delivery as stale), and
# every hook ends it through kill_idle_timer; it lives between hooks only.

# Sleeps interruptibly, so a worker ended by kill_idle_timer leaves no sleep behind.
_tavs_cache_sleep() {
    sleep "$1" &
    _TAVS_CACHE_SLEEP_PID=$!
    wait "$_TAVS_CACHE_SLEEP_PID" 2>/dev/null
    _TAVS_CACHE_SLEEP_PID=""
}

# The background for a stage over a base state: the stage's colour, else the state's own.
_tavs_cache_background() {
    if [[ -n "$1" ]]; then
        tavs_cache_color "$1"
        return 0
    fi
    case "$2" in
        permission) [[ "$ENABLE_PERMISSION" == "true" ]] && printf '%s' "$COLOR_PERMISSION" ;;
        *) printf 'reset' ;;
    esac
}

# Paints until the cache is cold. $1: the TTY; $2: the base state, reset (after the idle stages,
# or at a session's start) or permission (a prompt or a question waits), under which only the red
# stage paints. It also ends on a stale render, a gone signal file, a TTY no longer writable, five
# quiet minutes whose context check is stale, or TAVS_CACHE_MAX_RUNTIME (8 hours).
_tavs_cache_phase() {
    local tty_device="$1" base="$2"
    local started=$SECONDS checked=$SECONDS result stage bg title base_title max_runtime
    local last_stage="" last_title=""
    trap '[[ -n "${_TAVS_CACHE_SLEEP_PID:-}" ]] && kill "$_TAVS_CACHE_SLEEP_PID" 2>/dev/null; exit 0' TERM INT
    max_runtime=$(_tavs_cache_setting "${TAVS_CACHE_MAX_RUNTIME:-}" 28800)
    base_title=$(get_base_title 2>/dev/null) || base_title=""
    [[ -n "$base_title" ]] || base_title=$(get_short_cwd)
    while true; do
        [[ -w "$tty_device" ]] || return 0
        tavs_cache_load || return 0
        tavs_cache_eval "$(date +%s)"
        stage="$_TAVS_CACHE_STAGE"
        [[ "$base" == permission && "$stage" != red ]] && stage=""
        title=""
        if [[ "$ENABLE_TITLE_PREFIX" == "true" && "${TAVS_TITLE_MODE:-skip-processing}" != off ]] \
            && type compose_title &>/dev/null; then
            _TAVS_CONTEXT_LOADED=""
            title=$(_TAVS_CACHE_PINNED=1 compose_title "$base" "$base_title")
        fi
        result=0
        if [[ "$stage" != "$last_stage" || "$title" != "$last_title" ]]; then
            _tavs_render_begin
            if [[ "$stage" != "$last_stage" ]] && should_send_bg_color; then
                bg=$(_tavs_cache_background "$stage" "$base")
                [[ -n "$bg" ]] && send_osc_bg "$bg"
            fi
            [[ -n "$title" && "$title" != "$last_title" ]] && _tavs_render_queue title "$title"
            _tavs_render_flush || result=$?
            [[ "$result" == 3 ]] && return 0
            if [[ "$result" == 0 ]]; then
                last_stage="$stage" last_title="$title" checked=$SECONDS
            fi
        elif (( SECONDS - checked >= 300 )); then
            _tavs_managed_check_context || result=$?
            [[ "$result" == 3 ]] && return 0
            result=0 checked=$SECONDS
        fi
        [[ "$_TAVS_CACHE_COLD" == 1 && "$result" == 0 ]] && return 0
        (( SECONDS - started >= max_runtime )) && return 0
        _tavs_cache_sleep "$_TAVS_CACHE_WAIT"
        if type _tavs_check_mute_state &>/dev/null; then
            _tavs_check_mute_state || true
        fi
    done
}

# The worker a hook starts: the hook's delivery context, synthetic renders, the cache phase.
_tavs_cache_worker() {
    export TAVS_ORGANIZER_SYNTHETIC=1
    TTY_DEVICE="$1"
    TTY_SAFE="${TTY_DEVICE//\//_}"
    _tavs_cache_phase "$1" "$2"
}

# Called by the permission hook and at a session's start (reset): starts the cache phase when the
# session's prompt cache is warm. The hook's own render is flushed first, and the state table
# records the worker, so the next hook's kill_idle_timer ends it.
_tavs_cache_start() {
    local base="$1" pid
    type tavs_cache_load &>/dev/null && tavs_cache_load || return 0
    tavs_cache_eval "$(date +%s)"
    [[ "$_TAVS_CACHE_COLD" == 1 ]] && return 0
    _tavs_render_flush || true
    ( _tavs_cache_worker "$TTY_DEVICE" "$base" ) </dev/null >/dev/null 2>&1 &
    pid=$!
    disown "$pid" 2>/dev/null || true
    write_session_state "$base" "$pid"
}
