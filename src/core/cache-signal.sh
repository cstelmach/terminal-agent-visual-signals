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
#   person), auto (automation carries it on), final (the work is complete), or empty), written
#
# Public functions (no other TAVS module needed; Bash 3.2, builtins only):
#   tavs_cache_load        - read the current session's file into _TAVS_CACHE_* (1 = none)
#   tavs_cache_eval <now>  - token, stage, minutes, coldness and next wake for unix time <now>
#   tavs_cache_token       - the {CACHE} text for this moment (empty without a usable file)
#   tavs_cache_color <stage> - the background colour of a stage (yellow, orange, red)
#   tavs_checkpoint_token  - the {CHECKPOINT} text: the dialog's icon while a question dialog is
#                            open (_TAVS_DIALOG=1), else the situation's icon, else empty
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

# A positive whole number from a setting, else the default.
_tavs_cache_setting() {
    local value="$1"
    if [[ "$value" =~ $_TAVS_CACHE_NUMBER_RE ]] && (( 10#$value > 0 )); then
        printf '%s' "$((10#$value))"
    else
        printf '%s' "$2"
    fi
}

tavs_cache_load() {
    _TAVS_CACHE_EXPIRES="" _TAVS_CACHE_TTL="" _TAVS_CACHE_TOKENS=0
    _TAVS_CACHE_KEEP=0 _TAVS_CACHE_KEEP_TEXT="" _TAVS_CACHE_REST=0 _TAVS_CACHE_CHECKPOINT=""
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
        esac
    done < "$file"
    [[ "$version" == 1 && "$session" == "$sid" && -n "$_TAVS_CACHE_EXPIRES" && -n "$_TAVS_CACHE_TTL" ]]
}

# From the loaded file at unix time $1:
#   _TAVS_CACHE_COLD   1 once expired
#   _TAVS_CACHE_MIN    whole minutes left, rounded up (as the status line counts them)
#   _TAVS_CACHE_TOKEN  ❄️ cold; the keep-alive's text while it promises; else 🔋25m, 🪫15m, 🪫3m
#   _TAVS_CACHE_STAGE  yellow (30 to 21 minutes), orange (20 to 11), red (10 or fewer), or empty:
#                      only a 1-hour cache of at least TAVS_CACHE_TINT_MIN_TOKENS tokens, with no
#                      keep-alive promise, no rest and no situation at a checkpoint, tints
#   _TAVS_CACHE_WAIT   seconds until the minutes change (or cold), at most TAVS_CACHE_TICK
#   _TAVS_CHECKPOINT_TOKEN  the situation's icon for {CHECKPOINT}, or empty
#   _TAVS_CHECKPOINT_TINT   waiting, questions or auto while that situation's tint applies, or empty
tavs_cache_eval() {
    local now="$1" left minutes next tick min_tokens
    tick=$(_tavs_cache_setting "${TAVS_CACHE_TICK:-}" 15)
    min_tokens=$(_tavs_cache_setting "${TAVS_CACHE_TINT_MIN_TOKENS:-}" 150000)
    _TAVS_CACHE_COLD=0 _TAVS_CACHE_MIN=0 _TAVS_CACHE_STAGE="" _TAVS_CACHE_WAIT="$tick"
    _tavs_checkpoint_icon "$_TAVS_CACHE_CHECKPOINT"
    _TAVS_CHECKPOINT_TOKEN="$_TAVS_CHECKPOINT_ICON" _TAVS_CHECKPOINT_TINT=""
    case "$_TAVS_CACHE_CHECKPOINT" in
        waiting|questions|auto)
            [[ "${ENABLE_CHECKPOINT_TINT:-true}" == "true" ]] && _TAVS_CHECKPOINT_TINT="$_TAVS_CACHE_CHECKPOINT" ;;
    esac
    left=$(( _TAVS_CACHE_EXPIRES - now ))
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
          && "$_TAVS_CACHE_KEEP" != 1 && "$_TAVS_CACHE_REST" != 1 && -z "$_TAVS_CACHE_CHECKPOINT" ]] \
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

# The {CACHE} text now. The cache phase pins its own evaluation (_TAVS_CACHE_PINNED=1) so that
# the title and the tint of one paint come from the same moment.
tavs_cache_token() {
    if [[ "${_TAVS_CACHE_PINNED:-0}" == 1 ]]; then
        printf '%s' "${_TAVS_CACHE_TOKEN:-}"
        return 0
    fi
    tavs_cache_load || return 0
    tavs_cache_eval "$(date +%s)"
    printf '%s' "$_TAVS_CACHE_TOKEN"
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

# The {CHECKPOINT} text now: the dialog's icon while a question dialog is open (the permission
# hook's question variant sets _TAVS_DIALOG=1), else the situation's icon; pinned like {CACHE}.
tavs_checkpoint_token() {
    if [[ "${_TAVS_DIALOG:-0}" == 1 ]]; then
        _tavs_checkpoint_icon dialog
        printf '%s' "$_TAVS_CHECKPOINT_ICON"
        return 0
    fi
    if [[ "${_TAVS_CACHE_PINNED:-0}" == 1 ]]; then
        printf '%s' "${_TAVS_CHECKPOINT_TOKEN:-}"
        return 0
    fi
    tavs_cache_load || return 0
    tavs_cache_eval "$(date +%s)"
    printf '%s' "$_TAVS_CHECKPOINT_TOKEN"
}

tavs_checkpoint_color() {
    case "$1" in
        waiting)   printf '%s' "${COLOR_CHECKPOINT_WAITING:-}" ;;
        questions) printf '%s' "${COLOR_CHECKPOINT_QUESTIONS:-}" ;;
        auto)      printf '%s' "${COLOR_CHECKPOINT_AUTO:-}" ;;
    esac
}
