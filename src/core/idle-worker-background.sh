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

# Every timer a hook starts on this TTY is listed with its start time in the TTY's timers file, so
# the ones the state table lost (two hooks racing, a row rewritten) can still be ended: a worker is
# a subshell with its hook's command line, which no process pattern tells apart (R26).
_tavs_timer_started() {
    _TAVS_TIMER_STARTED=$(ps -o lstart= -p "$1" 2>/dev/null) || { _TAVS_TIMER_STARTED=""; return 1; }
    read -r _TAVS_TIMER_STARTED <<< "$_TAVS_TIMER_STARTED"
    [[ -n "$_TAVS_TIMER_STARTED" ]]
}

_tavs_timer_register() {
    [[ "$1" =~ ^[0-9]+$ && -n "${TTY_SAFE:-}" ]] && _tavs_timer_started "$1" || return 0
    printf '%s %s\n' "$1" "$_TAVS_TIMER_STARTED" >> "${_TAVS_TMP_DIR}/timers.${TTY_SAFE}" 2>/dev/null || true
}

# Ends every timer the TTY's list names whose process still has its start time (a pid the system
# has given to another process since is left alone), then empties the list.
cleanup_stale_timers() {
    local file="${_TAVS_TMP_DIR}/timers.${TTY_SAFE}" pid started
    [[ -n "${TTY_SAFE:-}" && -f "$file" && ! -L "$file" ]] || return 0
    while read -r pid started; do
        [[ "$pid" =~ ^[0-9]+$ && "$pid" != "$$" ]] && kill -0 "$pid" 2>/dev/null || continue
        _tavs_timer_started "$pid" && [[ "$_TAVS_TIMER_STARTED" == "$started" ]] || continue
        kill "$pid" 2>/dev/null || true
        [[ "$IDLE_DEBUG" == "1" ]] && echo "[$(date)] cleanup_stale_timers: killed stale PID $pid" >> "$IDLE_DEBUG_LOG"
    done < "$file"
    rm -f "$file" 2>/dev/null
    return 0
}

# The main worker function
unified_timer_worker() {
    local tty_device="$1"
    export TAVS_ORGANIZER_SYNTHETIC=1
    local start_seconds=$SECONDS
    local current_stage=0
    local last_applied_stage=-1
    local last_fade_token=""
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

        # A TTY no longer writable (a closed tab) ends the timer, as the cache phase's: skipping
        # the tick left it looping past its safety timeout forever (P.11, no orphan timer)
        [[ -w "$tty_device" ]] || return 0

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

        # Each tick reads the signal: a workflow checkpoint's tinted situation replaces the fade
        # (the cache phase keeps it until the person acts); otherwise a change of the cache's
        # minutes or the checkpoint's icon recomposes the fade's title, which reads it again. No
        # takeover before the first tick: at Stop the file can still hold the situation from
        # before the turn, until the status line writes the turn's end.
        local fade_token=""
        if type tavs_cache_load &>/dev/null && tavs_cache_load; then
            tavs_cache_eval "$(date +%s)"
            if [[ -n "$_TAVS_CHECKPOINT_TINT" ]]; then
                write_session_state "reset" "$my_pid"
                _tavs_cache_phase "$tty_device" reset
                return 0
            fi
            fade_token="$_TAVS_CACHE_TOKEN|$_TAVS_CHECKPOINT_TOKEN"
        fi

        # Safety Timeout
        if [[ $elapsed -ge $max_runtime ]]; then
            [[ "$IDLE_DEBUG" == "1" ]] && echo "[$(date)] Max runtime reached" >> "$IDLE_DEBUG_LOG"

            _tavs_managed_forced_reset "$SHORT_CWD" || true
            return 0
        fi

        # Completion Check
        if [[ $current_stage -ge ${#UNIFIED_STAGE_COLORS[@]} ]]; then
            write_session_state "reset" "$my_pid"
            # A session with a prompt cache signal keeps the worker on as its clock (cache phase,
            # below): while warm until cold, or, cold already, for its last paint (❄️ in the title).
            if type tavs_cache_load &>/dev/null && tavs_cache_load; then
                _tavs_cache_phase "$tty_device" reset
                return 0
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
            if [[ "$render_result" == 0 ]]; then
                last_applied_stage=$current_stage last_fade_token="$fade_token"
            fi
        elif [[ "$fade_token" != "$last_fade_token" && $last_applied_stage -ge 0 \
                && "$ENABLE_TITLE_PREFIX" == "true" ]] && type compose_title &>/dev/null; then
            # A title-only render when the cache's minutes change within a stage
            local fade_state="complete" fade_title fade_result=0
            [[ $current_stage -gt 0 ]] && fade_state="idle_${current_stage}"
            _TAVS_CONTEXT_LOADED=""
            fade_title=$(compose_title "$fade_state" "$SHORT_CWD")
            _tavs_render_begin
            _tavs_render_queue title "$fade_title"
            _tavs_render_flush || fade_result=$?
            [[ "$fade_result" == 3 ]] && return 0
            [[ "$fade_result" == 0 ]] && last_fade_token="$fade_token"
        fi
    done
}

# ==============================================================================
# CACHE PHASE
# ==============================================================================
# Between hooks the worker is the prompt cache's clock (cache-signal.sh): it paints the cache
# tint's stages and keeps {CACHE} in the title current until the cache is cold, then paints its
# state's own background with ❄️ in the title and ends. During a turn (processing, subagent,
# compacting, a tool error) it keeps only the title current, past cold too, and paints no
# background (cache-keeper SPEC appendix P.11). While a workflow checkpoint's situation
# holds it paints that situation's colour instead (when tinted), warm or cold, and keeps
# {CHECKPOINT} current, until a hook ends it or the situation ends. Claude Code runs no status line while a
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

# The background for a stage over a base state: the stage's colour (a cache stage, or a checkpoint
# situation as checkpoint-<situation>), else the state's own.
_tavs_cache_background() {
    case "$1" in
        checkpoint-*) tavs_checkpoint_color "${1#checkpoint-}"; return 0 ;;
        ?*) tavs_cache_color "$1"; return 0 ;;
    esac
    case "$2" in
        permission) [[ "$ENABLE_PERMISSION" == "true" ]] && printf '%s' "$COLOR_PERMISSION" ;;
        question) [[ "$ENABLE_PERMISSION" == "true" ]] && printf '%s' "${COLOR_PERMISSION_QUESTION:-$COLOR_PERMISSION}" ;;
        *) printf 'reset' ;;
    esac
}

# One managed batch with the base state's own background, after a stage was painted (or its paint
# failed, "?"), with title $3 when given: the worker's exits other than cold and stale leave no
# tint behind, and a vanished signal no tokens in the title (R26).
_tavs_cache_restore() {
    local base="$1" last_stage="$2" title="${3:-}" bg=""
    if [[ -n "$last_stage" ]] && should_send_bg_color; then
        bg=$(_tavs_cache_background "" "$base")
    fi
    [[ -n "$bg" || -n "$title" ]] || return 0
    _tavs_render_begin
    if [[ -n "$bg" ]]; then
        send_osc_bg "$bg"
        [[ "$bg" == reset ]] && _idle_reset_palette
    fi
    [[ -n "$title" ]] && _tavs_render_queue title "$title" 1
    _tavs_render_flush || true
}

# Paints until the cache is cold. $1: the TTY; $2: the base state, reset (after the idle stages,
# or at a session's start), permission (a prompt waits) or question (permission's variant for a
# question dialog), under the last two only the red stage paints, and none when the permission
# state paints no colour (ENABLE_PERMISSION). Over reset a workflow checkpoint's situation paints
# its tint instead and keeps the worker on past cold while it holds. Titles follow set_tavs_title's
# guards (a locked title, a user's title under full respect, stay) and are composed only when a
# token changes. It also ends on a stale render, a gone signal file or TAVS_CACHE_MAX_RUNTIME
# (8 hours; both repaint the base first, except that the cap leaves a painted situation as it is
# until the person acts), a TTY no longer writable, a stale context check every five
# minutes, and 20 failed renders in a row. At cold without a situation it ends after its last
# paint, or after 3 failed tries at it.
_tavs_cache_phase() {
    local tty_device="$1" base="$2"
    local started=$SECONDS checked=$SECONDS result stage bg title base_title max_runtime fails=0
    local last_stage="" last_title="" last_token="" titles=1 title_state="$2" token turn=0
    # The question dialog titles as permission, with the dialog's icon in {CHECKPOINT}
    if [[ "$base" == question ]]; then
        title_state=permission
        _TAVS_DIALOG=1
    fi
    case "$base" in processing|subagent|compacting|tool_error) turn=1 ;; esac
    trap '[[ -n "${_TAVS_CACHE_SLEEP_PID:-}" ]] && kill "$_TAVS_CACHE_SLEEP_PID" 2>/dev/null; exit 0' TERM INT
    max_runtime=$(_tavs_cache_setting "${TAVS_CACHE_MAX_RUNTIME:-}" 28800)
    base_title=$(get_base_title 2>/dev/null) || base_title=""
    [[ -n "$base_title" ]] || base_title=$(get_short_cwd)
    if [[ "$ENABLE_TITLE_PREFIX" != "true" || "${TAVS_TITLE_MODE:-skip-processing}" == off ]] \
        || ! type compose_title &>/dev/null; then
        titles=0
    elif type load_title_state &>/dev/null; then
        load_title_state 2>/dev/null || true
        [[ "${TITLE_LOCKED:-}" == "true" ]] && titles=0
        [[ "${TAVS_RESPECT_USER_TITLE:-prefix}" == full && -n "${TITLE_USER_BASE:-}" ]] && titles=0
    fi
    if [[ "$turn" == 1 ]]; then
        # A turn's clock is its title: none to keep, nothing to do. It starts from the hook's own
        # title (the same file, a moment ago) and repaints at the first change of a token.
        [[ "$titles" == 1 ]] && tavs_cache_load || return 0
        tavs_cache_eval "$(date +%s)"
        last_token="$_TAVS_CACHE_TOKEN|$_TAVS_CHECKPOINT_TOKEN" last_title="(hook)"
    fi
    while true; do
        [[ -w "$tty_device" ]] || return 0
        if ! tavs_cache_load; then
            title=""
            if [[ "$titles" == 1 && -n "$last_title" ]]; then
                _TAVS_CONTEXT_LOADED=""
                title=$(compose_title "$title_state" "$base_title")
            fi
            _tavs_cache_restore "$base" "$last_stage" "$title"
            return 0
        fi
        tavs_cache_eval "$(date +%s)"
        stage="$_TAVS_CACHE_STAGE"
        if [[ "$turn" == 1 ]]; then
            stage=""
            # A tool error's flash returns to the turn's state (trigger.sh's restoration)
            if [[ "$base" == tool_error ]]; then
                title_state=processing
                type has_active_subagents &>/dev/null && has_active_subagents 2>/dev/null && title_state=subagent
            fi
        elif [[ "$base" == permission || "$base" == question ]]; then
            [[ "$stage" != red || "$ENABLE_PERMISSION" != "true" ]] && stage=""
        elif [[ -n "$_TAVS_CHECKPOINT_TINT" ]]; then
            stage="checkpoint-$_TAVS_CHECKPOINT_TINT"
        fi
        token="$_TAVS_CACHE_TOKEN|$_TAVS_CHECKPOINT_TOKEN"
        title="$last_title"
        if [[ "$titles" == 1 ]] && [[ "$token" != "$last_token" || -z "$last_title" ]]; then
            _TAVS_CONTEXT_LOADED=""
            title=$(_TAVS_CACHE_PINNED=1 compose_title "$title_state" "$base_title")
        fi
        result=0
        if [[ "$stage" != "$last_stage" || "$title" != "$last_title" ]]; then
            _tavs_render_begin
            if [[ "$stage" != "$last_stage" ]] && should_send_bg_color; then
                bg=$(_tavs_cache_background "$stage" "$base")
                [[ -n "$bg" ]] && send_osc_bg "$bg"
                [[ "$bg" == reset ]] && _idle_reset_palette
            fi
            [[ -n "$title" && "$title" != "$last_title" ]] && _tavs_render_queue title "$title" 1
            _tavs_render_flush || result=$?
            [[ "$result" == 3 ]] && return 0
            if [[ "$result" == 0 ]]; then
                last_stage="$stage" last_title="$title" last_token="$token" checked=$SECONDS fails=0
            else
                # The helper may have published the batch's background as intent without painting
                # it (a lock, a mute), so the next batch sends the background and title again.
                last_stage="?" last_title="" last_token="" fails=$(( fails + 1 ))
            fi
        fi
        if (( SECONDS - checked >= 300 )); then
            local check=0
            _tavs_managed_check_context || check=$?
            [[ "$check" == 3 ]] && return 0
            checked=$SECONDS
        fi
        # Over reset a situation keeps the worker on past cold, tinted or not (its icon follows);
        # a turn's clock stays on, to take the file the turn's next request brings
        [[ "$_TAVS_CACHE_COLD" == 1 && "$turn" != 1 ]] && [[ "$base" != reset || "$_TAVS_CHECKPOINT_HOLDS" != 1 ]] \
            && (( result == 0 || fails >= 3 )) && return 0
        (( fails >= 20 )) && return 0
        if (( SECONDS - started >= max_runtime )); then
            [[ "$last_stage" == checkpoint-* ]] || _tavs_cache_restore "$base" "$last_stage"
            return 0
        fi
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

# Called by the permission hook (base permission, or question for a question dialog) and at a
# session's start or a checkpoint's idle notification (reset): starts the cache phase when the
# session's prompt cache is warm, or, over reset, when a workflow checkpoint's situation holds. A
# turn's hooks (processing, subagent, compacting, tool_error) start it whenever the session has a
# signal file, warm or cold, and their state's titles are TAVS's (a session without claude-
# statusband gets no timer; one before its first reply has no file yet). The hook's own
# render is flushed first; the state table records the worker (its row's time $2 when given, so a
# restart never lengthens a state's grace period), so the next hook's kill_idle_timer ends it, and
# the TTY's list names it for cleanup_stale_timers.
_tavs_cache_start() {
    local base="$1" pid flushed=0
    type tavs_cache_load &>/dev/null && tavs_cache_load || return 0
    tavs_cache_eval "$(date +%s)"
    case "$base" in
        processing|subagent|compacting|tool_error)
            if type should_send_title &>/dev/null; then
                should_send_title "$base" || return 0
            fi ;;
        *) [[ "$_TAVS_CACHE_COLD" == 1 && ( "$base" != reset || "$_TAVS_CHECKPOINT_HOLDS" != 1 ) ]] && return 0 ;;
    esac
    # A hook already stale (a newer hook owns the terminal) starts nothing and records nothing.
    # With nothing queued (the idle hook) the flush cannot tell; the worker then ends on its
    # first render, which the helper refuses as stale.
    _tavs_render_flush || flushed=$?
    [[ "$flushed" == 3 ]] && return 0
    ( _tavs_cache_worker "$TTY_DEVICE" "$base" ) </dev/null >/dev/null 2>&1 &
    pid=$!
    disown "$pid" 2>/dev/null || true
    _tavs_timer_register "$pid"
    write_session_state "$base" "$pid" "${2:-}" || kill "$pid" 2>/dev/null || true
}

# Every hook restarts the session's cache timer for the state it leaves the terminal in
# (cache-keeper SPEC appendix P.11): the last hook's timer can no longer paint (the managed helper
# refuses an older delivery), so after the hook's own kill_idle_timer every other timer the TTY
# lists ends too, and one starts with this hook's delivery. $2: the state row's time to keep (a
# hook the grace period refused).
_tavs_cache_restart() {
    cleanup_stale_timers
    _tavs_cache_start "$1" "${2:-}"
}

# A hook the grace period refuses (a lower state just after a higher one) still made the last
# timer unable to paint: it restarts the timer for the state that holds, keeping that state's time.
_tavs_cache_hold() {
    [[ "${TAVS_ORGANIZER_SYNTHETIC:-0}" == 1 ]] && return 0
    read_session_state || return 0
    case "$SESSION_STATE" in
        processing|subagent|compacting|tool_error|permission|question)
            kill_idle_timer
            _tavs_cache_restart "$SESSION_STATE" "$SESSION_TIME" ;;
    esac
    return 0
}
