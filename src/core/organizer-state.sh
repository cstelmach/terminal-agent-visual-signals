#!/bin/bash

source "${BASH_SOURCE[0]%/*}/helper-selection.sh"
unset _TAVS_ORGANIZER_HELPER_CHECKED _TAVS_MANAGED_HELPER_CHECKED _TAVS_OBSERVATION _TAVS_RENDER_LOST
export -n _TAVS_ORGANIZER_HELPER _TAVS_MANAGED_HELPER

_tavs_organizer_helper() {
    _tavs_helper_select || { _TAVS_ORGANIZER_HELPER=""; return 1; }
    _TAVS_ORGANIZER_HELPER="$_TAVS_HELPER_BIN"
}

_tavs_organizer_call() {
    if [[ "$_TAVS_HELPER_BACKEND" == native ]]; then
        env -u TAVS_SESSIONS_TEST_ROOT -u TAVS_SESSIONS_TEST_FIXTURE \
            -u TAVS_SESSIONS_TEST_TARGETS "$_TAVS_HELPER_BIN" "$@"
    else
        _tavs_helper_call "$@"
    fi
}

_tavs_organizer_intake() {
    local provider="$1" caller="$2" key value valid=0
    local selected=0 legacy=0
    local mode="default" transcript="" session="" cwd="" context=""
    unset _TAVS_HELPER_CHECKED _TAVS_HELPER_BIN _TAVS_HELPER_BACKEND
    unset _TAVS_HOOK_PAYLOAD TAVS_ORGANIZER_INTAKE TAVS_ORGANIZER_CONTEXT
    unset TAVS_SESSION_TITLE TAVS_HOOK_AGENT_ID TAVS_HOOK_TOOL TAVS_HOOK_CALL TAVS_HOOK_SOURCE TAVS_HOOK_BACKGROUND \
        TAVS_HOOK_NESTED TAVS_AGENT_PID TAVS_AGENT_STARTED TAVS_DELIVERED_MS
    if _tavs_organizer_helper; then selected=1; fi
    while IFS= read -r -d '' key && IFS= read -r -d '' value; do
        case "$key" in
            TAVS_PERMISSION_MODE) mode="$value" ;;
            TAVS_TRANSCRIPT_PATH) transcript="$value" ;;
            TAVS_SESSION_ID) session="$value" ;;
            TAVS_CWD) cwd="$value" ;;
            TAVS_SESSION_TITLE|TAVS_HOOK_AGENT_ID|TAVS_HOOK_TOOL|TAVS_HOOK_CALL|TAVS_HOOK_SOURCE|TAVS_HOOK_BACKGROUND|\
            TAVS_HOOK_NESTED|TAVS_AGENT_PID|TAVS_AGENT_STARTED|TAVS_DELIVERED_MS) export "$key=$value" ;;
            TAVS_ORGANIZER_CONTEXT) context="$value" ;;
            TAVS_ORGANIZER_INTAKE) [[ "$value" == 1 ]] && valid=1 ;;
            TAVS_LEGACY_METADATA_INTAKE) [[ "$value" == 1 ]] && legacy=1 ;;
        esac
    done < <(
        if [[ "$selected" == 1 ]]; then
            _tavs_organizer_call --organizer-intake "$provider" "$caller"
        else
            command -v python3 >/dev/null && \
                python3 -E "${BASH_SOURCE[0]%/*}/portable_metadata.py" --legacy-intake "$provider"
        fi
    )
    export TAVS_PERMISSION_MODE="$mode" TAVS_TRANSCRIPT_PATH="$transcript"
    export TAVS_SESSION_ID="$session" TAVS_CWD="$cwd"
    if [[ "$valid" == 1 && -n "$context" ]]; then
        export TAVS_ORGANIZER_CONTEXT="$context" TAVS_ORGANIZER_INTAKE=1
        export _TAVS_HELPER_CHECKED _TAVS_HELPER_BIN _TAVS_HELPER_BACKEND
        return 0
    fi
    if [[ "$selected" == 1 ]]; then
        export TAVS_ORGANIZER_INTAKE=0
        export _TAVS_HELPER_CHECKED _TAVS_HELPER_BIN _TAVS_HELPER_BACKEND
    fi
    if [[ "$legacy" == 1 ]]; then printf 'tavs: organizer coverage unavailable\n' >&2
    else printf 'tavs: organizer metadata unavailable\n' >&2
    fi
    return 1
}

_tavs_organizer_begin() {
    if [[ "${TAVS_ORGANIZER_SYNTHETIC:-0}" == 1 ]]; then return 0; fi
    _tavs_hook_started "$1:${2:-}"
    _tavs_organizer_helper || return 0
    if [[ "${TAVS_ORGANIZER_INTAKE:-0}" != 1 ]]; then
        TAVS_ORGANIZER_CONTEXT=$(_tavs_organizer_call --organizer-context \
            "${TAVS_AGENT:-unknown}" "$$") || return 0
        export TAVS_ORGANIZER_CONTEXT
    fi
    unset TAVS_ORGANIZER_INTAKE
    [[ -n "${TAVS_ORGANIZER_CONTEXT:-}" ]] || return 0
    _TAVS_OBSERVATION="$1"
    _tavs_organizer_observe || printf 'tavs: organizer observation unavailable\n' >&2
}

# Every hook that is going to paint a whole state leaves its delivery time and that state here, without a lock, before the
# helper can hold it up. An observation can pass its time limit like a render, and then nothing else would tell an older
# hook's repeat that a newer one is there. A hook that paints nothing must not: the older one's lost colour would never come.
_tavs_hook_started() {
    local file="${_TAVS_TMP_DIR:-}/hooks.${TTY_SAFE:-}"
    [[ -O "${_TAVS_TMP_DIR:-}" && -n "${TTY_SAFE:-}" && ! -L "$file" && "${TAVS_DELIVERED_MS:-}" =~ ^[0-9]+$ ]] || return 0
    # A prompt and a session's start and end begin the list anew, unless a newer hook is on it already
    case "$1" in
        reset:*|processing:new-prompt)
            if ! _tavs_hook_overtaken; then printf '%s %s\n' "$TAVS_DELIVERED_MS" "${1%%:*}" 2>/dev/null > "$file" || true; return 0; fi ;;
    esac
    printf '%s %s\n' "$TAVS_DELIVERED_MS" "${1%%:*}" 2>/dev/null >> "$file" || true
}

_tavs_hook_overtaken() {
    local file="${_TAVS_TMP_DIR:-}/hooks.${TTY_SAFE:-}" time state
    [[ -f "$file" && "${TAVS_DELIVERED_MS:-}" =~ ^[0-9]+$ ]] || return 1
    while read -r time state; do
        [[ "$time" =~ ^[0-9]+$ ]] && (( time > TAVS_DELIVERED_MS )) && return 0
    done < "$file"
    return 1
}

# The state of the newest hook on the list, into _TAVS_NEWEST_STATE: what stays on the screen once all have painted. Empty
# when nobody knows (no list, or a line without a state from before an update).
_tavs_hook_newest() {
    local file="${_TAVS_TMP_DIR:-}/hooks.${TTY_SAFE:-}" time state newest=0
    _TAVS_NEWEST_STATE=""
    [[ -f "$file" ]] || return 0
    while read -r time state; do
        [[ "$time" =~ ^[0-9]+$ ]] && (( time > newest )) && newest="$time" _TAVS_NEWEST_STATE="$state"
    done < "$file"
    return 0
}

# Publishes the hook's observation, once: _TAVS_OBSERVATION keeps the state until the helper has answered. Without it no
# background process can paint for this hook, so what passed its time limit is published before the next render or check.
# Returns 3 when a newer hook owns the terminal.
_tavs_organizer_observe() {
    local result=0
    [[ -n "${_TAVS_OBSERVATION:-}" ]] || return 0
    _tavs_organizer_call --organizer-observe "$TTY_DEVICE" "$TAVS_ORGANIZER_CONTEXT" "$_TAVS_OBSERVATION" || result=$?
    [[ "$result" != 0 && "$result" != 3 ]] || _TAVS_OBSERVATION=""
    return "$result"
}

_tavs_managed_helper() {
    _tavs_helper_select || { _TAVS_MANAGED_HELPER=""; return 1; }
    _TAVS_MANAGED_HELPER="$_TAVS_HELPER_BIN"
}

_tavs_managed_context() {
    [[ -n "${TAVS_ORGANIZER_CONTEXT:-}" ]] && return 0
    [[ "${TAVS_ORGANIZER_SYNTHETIC:-0}" == 1 ]] && return 3
    _tavs_organizer_helper || return 1
    TAVS_ORGANIZER_CONTEXT=$(_tavs_organizer_call --organizer-context \
        "${TAVS_AGENT:-unknown}" "$$") || return 1
    export TAVS_ORGANIZER_CONTEXT
    [[ -n "$TAVS_ORGANIZER_CONTEXT" ]]
}

_tavs_managed_forced_reset() {
    _tavs_managed_helper && _tavs_managed_context || return 1
    _tavs_helper_call --managed-forced-reset "$HOME/.tavs/visual-restrictions.state" \
        "${TAVS_RUNTIME_DIR:-/tmp/tavs-$UID}" "$TTY_DEVICE" "$TAVS_ORGANIZER_CONTEXT" \
        "$1" >/dev/null
}

_tavs_managed_check_context() {
    _TAVS_MANAGED_STALE=0
    local result=0
    if _tavs_managed_helper && _tavs_managed_context; then
        _tavs_organizer_observe || result=$?
        [[ "$result" != 0 ]] || _tavs_helper_call --managed-check-context "$HOME/.tavs/visual-restrictions.state" \
            "${TAVS_RUNTIME_DIR:-/tmp/tavs-$UID}" "$TTY_DEVICE" "$TAVS_ORGANIZER_CONTEXT" \
            >/dev/null || result=$?
    else
        result=1
    fi
    [[ "$result" == 0 ]] || _TAVS_MANAGED_STALE=1
    return "$result"
}

_tavs_managed_reconcile() {
    _tavs_managed_helper || return 1
    _tavs_helper_call --managed-reconcile "$HOME/.tavs/visual-restrictions.state" \
        "${TAVS_RUNTIME_DIR:-/tmp/tavs-$UID}" "$1" "$$" >/dev/null
}

_tavs_render_begin() {
    _TAVS_RENDER_ACTIVE=1 _TAVS_RENDER_PENDING=0
    _TAVS_RENDER_BG="" _TAVS_RENDER_PALETTE="" _TAVS_RENDER_TITLE=""
    _TAVS_RENDER_TITLE_FLAG=0 _TAVS_RENDER_TITLE_SAVE=0
    _TAVS_RENDER_IMAGE="" _TAVS_RENDER_IMAGE_PATH="" _TAVS_RENDER_BELL=0
    _TAVS_RENDER_COLORS=()
    local i
    for ((i=0; i<16; i++)); do _TAVS_RENDER_COLORS[i]=""; done
}

_tavs_render_queue() {
    [[ "$1" == bell && "${TAVS_ORGANIZER_SYNTHETIC:-0}" == 1 ]] && return 0
    local own_batch=0 i
    if [[ "${_TAVS_RENDER_ACTIVE:-0}" != 1 ]]; then
        _tavs_render_begin
        own_batch=1
    fi
    case "$1" in
        background) _TAVS_RENDER_BG="$2" ;;
        palette)
            _TAVS_RENDER_PALETTE="$2"
            shift 2
            _TAVS_RENDER_COLORS=("$@")
            for ((i=${#_TAVS_RENDER_COLORS[@]}; i<16; i++)); do _TAVS_RENDER_COLORS[i]=""; done ;;
        title)
            _TAVS_RENDER_TITLE_FLAG=1 _TAVS_RENDER_TITLE="$2"
            _TAVS_RENDER_TITLE_SAVE="${3:-0}" ;;
        image) _TAVS_RENDER_IMAGE="$2" _TAVS_RENDER_IMAGE_PATH="${3:-}" ;;
        bell) _TAVS_RENDER_BELL=1 ;;
        *) return 1 ;;
    esac
    _TAVS_RENDER_PENDING=1
    if [[ "$own_batch" == 1 ]]; then _tavs_render_flush; fi
}

_tavs_render_payload() {
    printf '%s\0' "$_TAVS_RENDER_BG" "$_TAVS_RENDER_PALETTE" "${_TAVS_RENDER_COLORS[@]}" \
        "$_TAVS_RENDER_TITLE_FLAG" "$_TAVS_RENDER_TITLE" "$_TAVS_RENDER_IMAGE" \
        "$_TAVS_RENDER_IMAGE_PATH" "$_TAVS_RENDER_BELL"
}

_tavs_render_flush() {
    _TAVS_RENDER_ACTIVE=0 _TAVS_MANAGED_STALE=0
    [[ "${_TAVS_RENDER_PENDING:-0}" == 1 ]] || return 0
    local result=0 outcome="" lost=1 synthetic="${1:-${TAVS_ORGANIZER_SYNTHETIC:-0}}"
    if _tavs_managed_helper; then
        _tavs_managed_context || result=$?
    else
        result=1
    fi
    # A background process asks the list of started hooks first: the helper does not know a newer one whose observation was lost
    if [[ "$result" == 0 && "${TAVS_ORGANIZER_SYNTHETIC:-0}" == 1 ]] && _tavs_hook_overtaken; then result=3; fi
    if [[ "$result" == 0 ]]; then
        _tavs_organizer_observe || result=$?
        # The hook itself may paint without its observation, unless a newer one is known; a background process may not
        if [[ "$result" != 0 && "$result" != 3 ]]; then
            if _tavs_hook_overtaken; then result=3
            elif [[ "${TAVS_ORGANIZER_SYNTHETIC:-0}" != 1 ]]; then result=0; fi
        fi
    fi
    if [[ "$result" == 0 ]]; then
        outcome=$(_tavs_render_payload | _tavs_helper_call --managed-render \
            "$HOME/.tavs/visual-restrictions.state" "${TAVS_RUNTIME_DIR:-/tmp/tavs-$UID}" \
            "$TTY_DEVICE" "$TAVS_ORGANIZER_CONTEXT" "$synthetic") || result=$?
        case "$result" in
            # Without its observation a hook is not overtaken, only not yet known as the newest
            3) [[ -z "${_TAVS_OBSERVATION:-}" ]] || _tavs_hook_overtaken || result=1 ;;
            # A lock, a pause or a preview owns the terminal: refused, not lost
            4) result=1 lost=0 ;;
        esac
    fi
    _TAVS_RENDER_PENDING=0
    if [[ "$result" == 0 ]]; then
        case "$outcome" in
            rendered)
                if [[ "$_TAVS_RENDER_TITLE_SAVE" == 1 ]]; then
                    _tavs_render_title_delivered
                fi ;;
            restricted|unaffected) ;;
            *) result=1 ;;
        esac
    fi
    _TAVS_RENDER_LOST=0
    if [[ "$result" != 0 ]]; then
        if [[ "$result" == 3 ]]; then _TAVS_MANAGED_STALE=1; else _TAVS_RENDER_LOST="$lost"; fi
        printf 'tavs: current render unavailable\n' >&2
    fi
    return "$result"
}

# Paints the hook's own render again when it was lost (it passed its time limit, or another writer kept the lock), until it
# is delivered, a newer hook owns the terminal, or the session or its terminal is gone. After a minute and a half it tries
# every 30 seconds, for about four hours: macOS lets a terminal app in the background stand still on a busy Mac, and then no
# terminal takes anything. Only for the background process that goes on for the hook, before it paints anything of its own:
# so one process paints, never two. Returns 3 when nothing is left to paint for.
_tavs_render_repeat() {
    local try result synthetic=1
    # The hook's own render still has its bell to ring, which no other background render may
    [[ "$_TAVS_HELPER_BACKEND" != portable || "${_TAVS_RENDER_BELL:-0}" != 1 ]] || synthetic=repeat
    for (( try = 1; try <= 500; try++ )); do
        [[ "${_TAVS_RENDER_LOST:-0}" == 1 ]] || return 0
        sleep "$(( try < 5 ? try : try <= 20 ? 5 : 30 ))"
        ! _tavs_hook_overtaken || return 3
        if (( try > 20 )); then
            [[ -w "$TTY_DEVICE" ]] || return 3
            # Of an agent without an intake nobody knows whether it still runs
            [[ -n "${TAVS_AGENT_PID:-}" ]] || break
            kill -0 "$TAVS_AGENT_PID" 2>/dev/null || return 3
            # The board reads the record, not the terminal
            ! type tavs_record_follow &>/dev/null || tavs_record_follow
        fi
        result=0 _TAVS_RENDER_PENDING=1
        _tavs_render_flush "$synthetic" || result=$?
        [[ "$result" != 3 ]] || return 3
    done
    _TAVS_RENDER_LOST=0
}
