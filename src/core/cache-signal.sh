#!/bin/bash
# ==============================================================================
# TAVS - Terminal Agent Visual Signals — Prompt Cache Signal
# ==============================================================================
# Reads a session's prompt cache signal, a small file claude-statusband writes whenever one of
# its fields changes, and derives the {CACHE} title token and the cache tint's stage from it, and
# the {CHECKPOINT} token and tint of a workflow checkpoint that waits for the person.
# The idle worker's cache phase (idle-worker-background.sh) repaints from it between hooks,
# because Claude Code runs no status line while a permission prompt or a question is open.
#
# The file: ${TAVS_CACHE_SIGNAL_DIR:-$HOME/.cache/claude-statusband/signal}/<session id>.env,
# one key=value per line:
#   v=1, session, expires (unix seconds; 0 once the cache is not warm), ttl (1h|5m), tokens,
#   keep (1: a keep-alive promises to keep the cache warm), keep_text (its item's text),
#   rest (1: the session rests at a workflow checkpoint that waits for the person),
#   checkpoint (the situation of that checkpoint: waiting, questions (open questions wait for the
#   person), auto (automation carries it on), final (the work is complete), or empty), spec (the
#   name of the spec the session works on) and progress (its phases, 3/6 or fin), both empty
#   without one and missing in a file of before 2026-12-30, written
#
# Public functions (no other TAVS module needed; Bash 3.2, builtins only):
#   tavs_cache_load        - read the current session's file and its prompt mark into _TAVS_CACHE_*
#                            (1 = no file)
#   tavs_cache_mark_prompt [now] - the new prompt's mark for this session (the processing hook)
#   tavs_cache_clear_prompt - drop this session's mark (the session's end)
#   tavs_cache_eval <now>  - token, stage, minutes, coldness and next wake for unix time <now>; from
#                            a prompt on, the cache shows renewed (see _tavs_cache_mark_expiry)
#   tavs_cache_color <stage> - the background colour of a stage (yellow, orange, red)
#   tavs_signal_tokens <title state> - both title tokens from one read of the file, into
#                            _TAVS_TOKEN_CACHE and _TAVS_TOKEN_CHECKPOINT (no subshell)
#   tavs_checkpoint_token <title state> - the {CHECKPOINT} text: the dialog's icon while a question
#                            dialog is open (_TAVS_DIALOG=1); the situation's icon only in the
#                            titles of complete, idle and reset (no turn runs); else empty
#   tavs_checkpoint_color <situation> - the background colour of waiting, questions or auto
#
# Settings: TAVS_CACHE_SIGNAL_DIR, ENABLE_CACHE_TINT ("true"), TAVS_CACHE_TINT_MIN_TOKENS
# (150000), TAVS_CACHE_TICK (15, seconds between the cache phase's checks at most),
# ENABLE_CHECKPOINT_TINT ("true"), TAVS_CHECKPOINT_ICON_WAITING (🔖), _QUESTIONS (❔), _AUTO (⏩),
# _FINAL and _DIALOG.
# ==============================================================================

# Session ids as claude-statusband accepts them; no path is built from any other.
_TAVS_CACHE_SESSION_RE='^[A-Za-z0-9][A-Za-z0-9-]{0,63}$'
_TAVS_CACHE_NUMBER_RE='^[0-9]{1,12}$'

# True when text carries no C0 or C1 control character (the managed writer refuses them in titles).
_tavs_cache_text_safe() {
    local LC_ALL=C
    case "$1" in
        *[$'\001'-$'\037'$'\177']*|*$'\302'[$'\200'-$'\237']*) return 1 ;;
    esac
    return 0
}

# A positive whole number from a setting, else the default, into _TAVS_CACHE_NUM (no subshell).
_tavs_cache_number() {
    if [[ "$1" =~ $_TAVS_CACHE_NUMBER_RE ]] && (( 10#$1 > 0 )); then
        _TAVS_CACHE_NUM=$((10#$1))
    else
        _TAVS_CACHE_NUM="$2"
    fi
}

# A positive whole number from a setting, else the default.
_tavs_cache_setting() {
    local value="$1"
    if [[ "$value" =~ $_TAVS_CACHE_NUMBER_RE ]] && (( 10#$value > 0 )); then
        printf '%s' "$((10#$value))"
    else
        printf '%s' "$2"
    fi
}

# The session's prompt mark, "<unix time> <the file's expiry then, or ->", in the TAVS state folder
# (as its title files), into _TAVS_CACHE_PROMPT_FILE: one file per session, so a session's end
# never drops a newer session's mark on the same TTY (a /clear); 1 without a session id.
_tavs_cache_prompt_file() {
    _TAVS_CACHE_PROMPT_FILE=""
    [[ "${TAVS_SESSION_ID:-}" =~ $_TAVS_CACHE_SESSION_RE ]] || return 1
    _TAVS_CACHE_PROMPT_FILE="${_TAVS_TMP_DIR:-${TAVS_TMP_DIR:-/tmp/tavs}}/prompt.$TAVS_SESSION_ID"
}

# The processing hook of a new prompt marks it (cache-keeper SPEC appendix P.11): the request renews
# the cache, warm or cold, but the status line writes the renewed expiry only after the reply
# begins, and may rewrite its file before that with the old one. The mark keeps the file's expiry
# at the prompt. Written whole by a rename.
tavs_cache_mark_prompt() {
    local now="${1:-}" expires="-"
    _tavs_cache_prompt_file || return 0
    [[ "$now" =~ $_TAVS_CACHE_NUMBER_RE ]] || now=$(date +%s)
    tavs_cache_load && expires="$_TAVS_CACHE_EXPIRES"
    { printf '%s %s\n' "$now" "$expires" > "$_TAVS_CACHE_PROMPT_FILE.$$" \
        && mv -f "$_TAVS_CACHE_PROMPT_FILE.$$" "$_TAVS_CACHE_PROMPT_FILE"; } 2>/dev/null \
        || rm -f "$_TAVS_CACHE_PROMPT_FILE.$$" 2>/dev/null
    return 0
}

tavs_cache_clear_prompt() {
    _tavs_cache_prompt_file && rm -f "$_TAVS_CACHE_PROMPT_FILE" 2>/dev/null
    return 0
}

# The expiry at unix time $1, into _TAVS_CACHE_NOW_EXPIRES: from a prompt on (its mark) the cache
# shows renewed, the prompt's time plus the ttl, while the file still has the expiry it had at the
# prompt and for at most 5 minutes. Any other expiry ends it (the renewal, or 0 once the cache is
# not warm), and a request that has not renewed the file within 5 minutes failed (review 12b).
_tavs_cache_mark_expiry() {
    local renewed
    _TAVS_CACHE_NOW_EXPIRES="$_TAVS_CACHE_EXPIRES"
    [[ -n "$_TAVS_CACHE_MARK_AT" && "$_TAVS_CACHE_MARK_EXPIRES" == "$_TAVS_CACHE_EXPIRES" ]] || return 0
    (( $1 >= _TAVS_CACHE_MARK_AT && $1 - _TAVS_CACHE_MARK_AT < 300 )) || return 0
    renewed=$(( _TAVS_CACHE_MARK_AT + 3600 ))
    [[ "$_TAVS_CACHE_TTL" == 5m ]] && renewed=$(( _TAVS_CACHE_MARK_AT + 300 ))
    (( renewed > _TAVS_CACHE_NOW_EXPIRES )) && _TAVS_CACHE_NOW_EXPIRES="$renewed"
    return 0
}

tavs_cache_load() {
    _TAVS_CACHE_EXPIRES="" _TAVS_CACHE_TTL="" _TAVS_CACHE_TOKENS=0
    _TAVS_CACHE_KEEP=0 _TAVS_CACHE_KEEP_TEXT="" _TAVS_CACHE_REST=0 _TAVS_CACHE_CHECKPOINT=""
    _TAVS_CHECKPOINT_SITUATION="" _TAVS_CACHE_SPEC="" _TAVS_CACHE_PROGRESS="" _TAVS_CACHE_WRITTEN=0
    _TAVS_CACHE_MARK_AT="" _TAVS_CACHE_MARK_EXPIRES=""
    local sid="${TAVS_SESSION_ID:-}"
    [[ "$sid" =~ $_TAVS_CACHE_SESSION_RE ]] || return 1
    local file="${TAVS_CACHE_SIGNAL_DIR:-$HOME/.cache/claude-statusband/signal}/$sid.env"
    [[ -f "$file" && ! -L "$file" ]] || return 1
    local key value version="" session="" lines=0
    while IFS='=' read -r key value || [[ -n "$key" ]]; do
        (( ++lines > 16 )) && break
        case "$key" in
            v) version="$value" ;;
            session) session="$value" ;;
            expires) [[ "$value" =~ $_TAVS_CACHE_NUMBER_RE ]] && _TAVS_CACHE_EXPIRES=$((10#$value)) ;;
            ttl) case "$value" in 1h|5m) _TAVS_CACHE_TTL="$value" ;; esac ;;
            tokens) [[ "$value" =~ $_TAVS_CACHE_NUMBER_RE ]] && _TAVS_CACHE_TOKENS=$((10#$value)) ;;
            keep) [[ "$value" == 1 ]] && _TAVS_CACHE_KEEP=1 ;;
            keep_text) _tavs_cache_text_safe "$value" && _TAVS_CACHE_KEEP_TEXT="${value:0:64}" ;;
            rest) [[ "$value" == 1 ]] && _TAVS_CACHE_REST=1 ;;
            checkpoint) case "$value" in waiting|questions|auto|final) _TAVS_CACHE_CHECKPOINT="$value" ;; esac ;;
            spec) _tavs_cache_text_safe "$value" && _TAVS_CACHE_SPEC="$value" ;;
            progress) _tavs_cache_text_safe "$value" && _TAVS_CACHE_PROGRESS="$value" ;;
            written) [[ "$value" =~ ^[0-9]{1,16}$ ]] && _TAVS_CACHE_WRITTEN=$((10#$value)) ;;
        esac
    done < "$file"
    [[ "$version" == 1 && "$session" == "$sid" && -n "$_TAVS_CACHE_EXPIRES" && -n "$_TAVS_CACHE_TTL" ]] || return 1
    local at="" expires=""
    if _tavs_cache_prompt_file && [[ -f "$_TAVS_CACHE_PROMPT_FILE" ]]; then
        read -r at expires < "$_TAVS_CACHE_PROMPT_FILE" 2>/dev/null || true
        if [[ "$at" =~ $_TAVS_CACHE_NUMBER_RE && "$expires" =~ $_TAVS_CACHE_NUMBER_RE ]]; then
            _TAVS_CACHE_MARK_AT=$((10#$at)) _TAVS_CACHE_MARK_EXPIRES=$((10#$expires))
        fi
    fi
    return 0
}

# A checkpoint counts after a turn only once the file was written after the turn's end, or 15 s after it: until then the
# file can still hold the checkpoint from before the turn. Else the seconds left until it counts go into
# _TAVS_CHECKPOINT_WAIT. So for the board's record; of the eye modes only "waits" asks, the others take the file as it is.
_tavs_checkpoint_counts() {
    type tavs_waits_mode &>/dev/null && tavs_waits_mode || return 0
    _tavs_checkpoint_settled "$1"
}
_tavs_checkpoint_settled() {
    [[ -n "$_TAVS_CACHE_CHECKPOINT" ]] && type tavs_turn_read &>/dev/null || return 0
    tavs_turn_read && [[ -n "$_TAVS_TURN_ENDED" ]] || return 0
    (( _TAVS_CACHE_WRITTEN > _TAVS_TURN_ENDED || $1 * 1000 >= _TAVS_TURN_ENDED + 15000 )) && return 0
    _TAVS_CHECKPOINT_WAIT=$(( _TAVS_TURN_ENDED / 1000 + 16 - $1 ))
    return 1
}

# From the loaded file at unix time $1:
#   _TAVS_CACHE_COLD   1 once expired
#   _TAVS_CACHE_MIN    whole minutes left, rounded up (as the status line counts them)
#   _TAVS_CACHE_TOKEN  ❄️ cold; the keep-alive's text while it promises; else 🔋25m, 🪫15m, 🪫3m
#   _TAVS_CACHE_STAGE  yellow (30 to 21 minutes), orange (20 to 11), red (10 or fewer), or empty:
#                      only a 1-hour cache of at least TAVS_CACHE_TINT_MIN_TOKENS tokens, with no
#                      keep-alive promise, no rest and no situation at a checkpoint, tints
#   _TAVS_CACHE_WAIT   seconds until the minutes change (or cold), at most TAVS_CACHE_TICK
#   _TAVS_CHECKPOINT_SITUATION  the file's checkpoint, or empty while it does not count yet (_tavs_checkpoint_counts)
#   _TAVS_CHECKPOINT_TOKEN  the situation's icon for {CHECKPOINT}, or empty
#   _TAVS_CHECKPOINT_TINT   waiting, questions or auto while that situation's tint applies, or empty
#   _TAVS_CHECKPOINT_HOLDS  1 while waiting, questions or auto holds (tinted or not), else 0
tavs_cache_eval() {
    local now="$1" left minutes next tick min_tokens
    _TAVS_CHECKPOINT_WAIT=""
    _TAVS_CHECKPOINT_SITUATION="$_TAVS_CACHE_CHECKPOINT"
    _tavs_checkpoint_counts "$now" || _TAVS_CHECKPOINT_SITUATION=""
    _tavs_cache_number "${TAVS_CACHE_TICK:-}" 15; tick="$_TAVS_CACHE_NUM"
    _tavs_cache_number "${TAVS_CACHE_TINT_MIN_TOKENS:-}" 150000; min_tokens="$_TAVS_CACHE_NUM"
    _TAVS_CACHE_COLD=0 _TAVS_CACHE_MIN=0 _TAVS_CACHE_STAGE="" _TAVS_CACHE_WAIT="$tick"
    [[ -z "$_TAVS_CHECKPOINT_WAIT" ]] || (( _TAVS_CHECKPOINT_WAIT >= tick )) || _TAVS_CACHE_WAIT="$_TAVS_CHECKPOINT_WAIT"
    _tavs_checkpoint_icon "$_TAVS_CHECKPOINT_SITUATION"
    _TAVS_CHECKPOINT_TOKEN="$_TAVS_CHECKPOINT_ICON" _TAVS_CHECKPOINT_TINT="" _TAVS_CHECKPOINT_HOLDS=0
    case "$_TAVS_CHECKPOINT_SITUATION" in
        waiting|questions|auto)
            _TAVS_CHECKPOINT_HOLDS=1
            [[ "${ENABLE_CHECKPOINT_TINT:-true}" == "true" ]] && _TAVS_CHECKPOINT_TINT="$_TAVS_CHECKPOINT_SITUATION" ;;
    esac
    _tavs_cache_mark_expiry "$now"
    left=$(( _TAVS_CACHE_NOW_EXPIRES - now ))
    if (( left <= 0 )); then
        _TAVS_CACHE_COLD=1 _TAVS_CACHE_TOKEN="❄️"
        return 0
    fi
    minutes=$(( (left + 59) / 60 ))
    _TAVS_CACHE_MIN="$minutes"
    if [[ "$_TAVS_CACHE_KEEP" == 1 && -n "$_TAVS_CACHE_KEEP_TEXT" ]]; then
        _TAVS_CACHE_TOKEN="$_TAVS_CACHE_KEEP_TEXT"
    elif [[ "$_TAVS_CACHE_TTL" == 5m ]] || (( minutes <= 20 )); then
        _TAVS_CACHE_TOKEN="🪫${minutes}m"
    else
        _TAVS_CACHE_TOKEN="🔋${minutes}m"
    fi
    if [[ "${ENABLE_CACHE_TINT:-true}" == "true" && "$_TAVS_CACHE_TTL" == 1h \
          && "$_TAVS_CACHE_KEEP" != 1 && "$_TAVS_CACHE_REST" != 1 && -z "$_TAVS_CHECKPOINT_SITUATION" ]] \
          && (( _TAVS_CACHE_TOKENS >= min_tokens )); then
        if (( minutes <= 10 )); then _TAVS_CACHE_STAGE=red
        elif (( minutes <= 20 )); then _TAVS_CACHE_STAGE=orange
        elif (( minutes <= 30 )); then _TAVS_CACHE_STAGE=yellow
        fi
    fi
    next=$(( left - (minutes - 1) * 60 ))
    (( next < _TAVS_CACHE_WAIT )) && _TAVS_CACHE_WAIT="$next"
    (( _TAVS_CACHE_WAIT < 1 )) && _TAVS_CACHE_WAIT=1
    return 0
}

tavs_cache_color() {
    case "$1" in
        yellow) printf '%s' "${COLOR_CACHE_YELLOW:-}" ;;
        orange) printf '%s' "${COLOR_CACHE_ORANGE:-}" ;;
        red)    printf '%s' "${COLOR_CACHE_RED:-}" ;;
    esac
}

# Sets _TAVS_CHECKPOINT_ICON to a situation's icon (settings with defaults), without a subshell.
_tavs_checkpoint_icon() {
    case "$1" in
        waiting)   _TAVS_CHECKPOINT_ICON="${TAVS_CHECKPOINT_ICON_WAITING-🔖}" ;;
        questions) _TAVS_CHECKPOINT_ICON="${TAVS_CHECKPOINT_ICON_QUESTIONS-❔}" ;;
        auto)      _TAVS_CHECKPOINT_ICON="${TAVS_CHECKPOINT_ICON_AUTO-⏩}" ;;
        final)     _TAVS_CHECKPOINT_ICON="${TAVS_CHECKPOINT_ICON_FINAL-🌟}" ;;
        dialog)    _TAVS_CHECKPOINT_ICON="${TAVS_CHECKPOINT_ICON_DIALOG-💬}" ;;
        *)         _TAVS_CHECKPOINT_ICON="" ;;
    esac
}

# Both title tokens for a title of state $1, from one read of the file (or the pinned evaluation):
# _TAVS_TOKEN_CACHE (none in the session-end title: a closed tab keeps its last title, R13),
# and _TAVS_TOKEN_CHECKPOINT, which is the dialog's icon while a question dialog
# is open (the permission hook's question variant sets _TAVS_DIALOG=1) and the situation's icon
# only in the titles of complete, idle and reset, when no turn runs (not the session-end title):
# the file is the status line's, written after a turn begins, so a running turn's title never
# shows a checkpoint it has left.
tavs_signal_tokens() {
    local state="${1:-}"
    _TAVS_TOKEN_CACHE="" _TAVS_TOKEN_CHECKPOINT=""
    if [[ "${_TAVS_CACHE_PINNED:-0}" != 1 ]]; then
        if tavs_cache_load; then
            tavs_cache_eval "$(date +%s)"
        else
            _TAVS_CACHE_TOKEN="" _TAVS_CHECKPOINT_TOKEN=""
        fi
    fi
    _TAVS_TOKEN_CACHE="${_TAVS_CACHE_TOKEN:-}"
    [[ "${_TAVS_RESET_FINAL:-}" == "true" ]] && _TAVS_TOKEN_CACHE=""
    if [[ "${_TAVS_DIALOG:-0}" == 1 ]]; then
        _tavs_checkpoint_icon dialog
        _TAVS_TOKEN_CHECKPOINT="$_TAVS_CHECKPOINT_ICON"
        return 0
    fi
    case "$state" in
        complete|error|background|idle*|reset) [[ "${_TAVS_RESET_FINAL:-}" == "true" ]] || _TAVS_TOKEN_CHECKPOINT="${_TAVS_CHECKPOINT_TOKEN:-}" ;;
    esac
}

# The {CHECKPOINT} text now for a title of state $1 (see tavs_signal_tokens).
tavs_checkpoint_token() {
    tavs_signal_tokens "${1:-}"
    printf '%s' "$_TAVS_TOKEN_CHECKPOINT"
}

tavs_checkpoint_color() {
    case "$1" in
        waiting)   printf '%s' "${COLOR_CHECKPOINT_WAITING:-}" ;;
        questions) printf '%s' "${COLOR_CHECKPOINT_QUESTIONS:-}" ;;
        auto)      printf '%s' "${COLOR_CHECKPOINT_AUTO:-}" ;;
    esac
}
