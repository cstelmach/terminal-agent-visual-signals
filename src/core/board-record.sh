#!/bin/bash
# ==============================================================================
# TAVS - Terminal Agent Visual Signals — Board Record
# ==============================================================================
# One small file per terminal that says what its session does, for the menu bar board and `tavs board check`:
# $HOME/.cache/tavs/board/ttysNNN.env, key=value lines (docs/API_REFERENCE.md; samples of every situation in
# tests/fixtures/board-records, which the app tests against too).
#
# A hook writes it once the helper has answered that no newer hook owns the terminal, whatever the title settings are,
# and the idle worker when a state, an eye or the cache's minutes change. Of one that would say the same only the
# delivery time is noted, in place.
#
# Hooks run side by side. The new file is the lock too, as git's index.lock: it is made only where none is, and renamed
# over the record when it is complete. So a write costs one process, and an older hook that comes last finds the newer
# delivery time and leaves.
#
# Public functions (Bash 3.2; no process unless something changes):
#   tavs_record_write <state> [count]  the record of a terminal that shows this state (a state of the state table); with
#                              "count" only the number of subagents has changed
#   tavs_record_follow         the same state again with what the signal file says now: a worker's, while it waits for a
#                              terminal that takes nothing
#   tavs_record_remove         at the session's end: removes the record, if it is still this session's
# ==============================================================================

_TAVS_RECORD_TTY_RE='^/dev/ttys[0-9]{1,6}$'
_TAVS_RECORD_NUMBER_RE='^[0-9]{1,16}$'
_TAVS_RECORD_PID_RE='"pid":([0-9]{1,10})[,}]'
_TAVS_RECORD_STARTED_RE='"startSeconds":([0-9]{1,12})[,}]'
_TAVS_RECORD_OBSERVED_RE='"observedAt":([0-9]{1,12})(\.([0-9]{1,9}))?[,}]'

# The record's file and the hook's agent process and delivery time; 1 without one of them
_tavs_record_begin() {
    local context fraction
    [[ "${TTY_DEVICE:-}" =~ $_TAVS_RECORD_TTY_RE ]] || return 1
    case "${TAVS_AGENT:-}" in claude|codex|gemini|opencode) ;; *) return 1 ;; esac
    if [[ -z "${TAVS_DELIVERED_MS:-}" && -n "${TAVS_ORGANIZER_CONTEXT:-}" ]]; then
        # An agent whose hooks have no intake: the delivery's context names its process
        context=$(base64 --decode <<< "$TAVS_ORGANIZER_CONTEXT" 2>/dev/null) || return 1
        [[ "$context" =~ $_TAVS_RECORD_PID_RE ]] && TAVS_AGENT_PID="${BASH_REMATCH[1]}"
        [[ "$context" =~ $_TAVS_RECORD_STARTED_RE ]] && TAVS_AGENT_STARTED="${BASH_REMATCH[1]}"
        if [[ "$context" =~ $_TAVS_RECORD_OBSERVED_RE ]]; then
            fraction="${BASH_REMATCH[3]}000"
            TAVS_DELIVERED_MS="${BASH_REMATCH[1]}${fraction:0:3}"
        fi
    fi
    [[ "${TAVS_DELIVERED_MS:-}" =~ $_TAVS_RECORD_NUMBER_RE && "${TAVS_AGENT_PID:-}" =~ $_TAVS_RECORD_NUMBER_RE \
        && "${TAVS_AGENT_STARTED:-}" =~ $_TAVS_RECORD_NUMBER_RE ]] || return 1
    _TAVS_RECORD_FILE="$HOME/.cache/tavs/board/${TTY_DEVICE##*/}.env"
}

# The record as it stands, into _TAVS_RECORD_OLD_*; BODY is all of it but the two times of its writing
_tavs_record_read() {
    local line
    _TAVS_RECORD_OLD_AT=0 _TAVS_RECORD_OLD_SESSION="" _TAVS_RECORD_OLD_PID="" _TAVS_RECORD_OLD_STATE=""
    _TAVS_RECORD_OLD_WAITS="" _TAVS_RECORD_OLD_SINCE="" _TAVS_RECORD_OLD_USAGE="" _TAVS_RECORD_OLD_BODY=""
    [[ -f "$_TAVS_RECORD_FILE" && ! -L "$_TAVS_RECORD_FILE" ]] || return 1
    while IFS= read -r line; do
        case "$line" in
            at=*) [[ "${line#*=}" =~ $_TAVS_RECORD_NUMBER_RE ]] && _TAVS_RECORD_OLD_AT="${line#*=}"; continue ;;
            written=*) continue ;;
            session=*) _TAVS_RECORD_OLD_SESSION="${line#*=}" ;;
            pid=*) _TAVS_RECORD_OLD_PID="${line#*=}" ;;
            state=*) _TAVS_RECORD_OLD_STATE="${line#*=}" ;;
            waits=*) _TAVS_RECORD_OLD_WAITS="${line#*=}" ;;
            since=*) _TAVS_RECORD_OLD_SINCE="${line#*=}" ;;
            usage=*) _TAVS_RECORD_OLD_USAGE="${line#*=}" ;;
        esac
        _TAVS_RECORD_OLD_BODY+="$line"$'\n'
    done 2>/dev/null < "$_TAVS_RECORD_FILE"
    return 0
}

# The same terminal, process and session as the record that stands
_tavs_record_same() {
    [[ "$_TAVS_RECORD_OLD_PID" == "$TAVS_AGENT_PID" && "$_TAVS_RECORD_OLD_SESSION" == "$_TAVS_RECORD_SESSION" ]]
}

# What the record waits for, else its state, where a finished turn, the fade and rest are one
_tavs_record_situation() {
    _TAVS_RECORD_SITUATION="$2"
    [[ -n "$2" ]] || case "$1" in complete|idle|reset) _TAVS_RECORD_SITUATION=rest ;; *) _TAVS_RECORD_SITUATION="state $1" ;; esac
}

# Both situations go on without a new start: they are the same, or one is the flash of a tool error in the other
_tavs_record_goes_on() {
    [[ "$1" != "$2" ]] || return 0
    case "$1|$2" in
        "state tool_error|state processing"|"state tool_error|state subagent"|\
        "state processing|state tool_error"|"state subagent|state tool_error") return 0 ;;
    esac
    return 1
}

# The new record beside the one that stands, into _TAVS_RECORD_TEXT; 1 when a newer hook wrote that one, 2 when it says
# the same already. Uses the parts tavs_record_write has put together.
_tavs_record_compose() {
    local since="$moment" shown="$usage" situation field body=""
    _tavs_record_read || true
    (( _TAVS_RECORD_OLD_AT <= TAVS_DELIVERED_MS )) || return 1
    if _tavs_record_same; then
        _tavs_record_situation "$state" "$_TAVS_WAITS"; situation="$_TAVS_RECORD_SITUATION"
        _tavs_record_situation "$_TAVS_RECORD_OLD_STATE" "$_TAVS_RECORD_OLD_WAITS"
        _tavs_record_goes_on "$_TAVS_RECORD_SITUATION" "$situation" && [[ "$_TAVS_RECORD_OLD_SINCE" =~ $_TAVS_RECORD_NUMBER_RE ]] \
            && since="$_TAVS_RECORD_OLD_SINCE"
        [[ -n "$shown" ]] || shown="$_TAVS_RECORD_OLD_USAGE"
    fi
    for field in "tty=$TTY_DEVICE" "agent=$TAVS_AGENT" "session=$_TAVS_RECORD_SESSION" "pid=$TAVS_AGENT_PID" \
        "started=$TAVS_AGENT_STARTED" "state=$state" "waits=$_TAVS_WAITS" "since=$since" "eyes=$_TAVS_EYE_LEFT $_TAVS_EYE_RIGHT" \
        "cache=$_TAVS_CACHE_TOKEN" "usage=$shown" "project=$_TAVS_FACT_PROJECT" "worktree=$_TAVS_FACT_WORKTREE" \
        "name=$_TAVS_FACT_NAME" "progress=$_TAVS_FACT_PROGRESS" "cwd=${TAVS_CWD:-$PWD}" "agents=$agents" \
        "prompted=$_TAVS_TURN_PROMPTED"; do
        body+="${field//[[:cntrl:]]/ }"$'\n'
    done
    _TAVS_RECORD_TEXT="v=1"$'\n'"at=$TAVS_DELIVERED_MS"$'\n'"${body}written=$now"$'\n'
    [[ "v=1"$'\n'"$body" != "$_TAVS_RECORD_OLD_BODY" ]] || return 2
}

# A writer needs milliseconds: a lock of more than two seconds was left by one that was ended
_tavs_record_lock_dead() {
    local made
    case "$OSTYPE" in
        darwin*) made=$(stat -f %m "$_TAVS_RECORD_FILE.new") ;;
        *) made=$(stat -c %Y "$_TAVS_RECORD_FILE.new") ;;
    esac
    [[ -n "$made" ]] && (( $(date +%s) - made > 2 ))
}

# Under the lock: does this hook still have something to write?
_tavs_record_wanted() {
    local result=0
    _tavs_record_compose || result=$?
    (( result == 0 || ( result == 2 && _TAVS_RECORD_OLD_AT < TAVS_DELIVERED_MS ) ))
}

# Takes the lock: the new file, made only where none is. 1 when a newer hook wrote meanwhile, or when the check $1 says
# under the lock that nothing is left to do: only there the record stands still. For a subshell with umask 077 that
# ignores the signals which end hooks and workers.
_tavs_record_lock() {
    local folder="${_TAVS_RECORD_FILE%/*}" tries=0 seen
    [[ -d "$folder" ]] || mkdir -p "$folder" || return 1
    [[ -O "$folder" && ! -L "$folder" && -w "$folder" ]] || return 1
    set -C
    until : > "$_TAVS_RECORD_FILE.new"; do
        seen="$_TAVS_RECORD_OLD_AT"
        _tavs_record_read || true
        (( _TAVS_RECORD_OLD_AT <= TAVS_DELIVERED_MS )) || return 1
        [[ "$_TAVS_RECORD_OLD_AT" == "$seen" ]] || tries=0
        (( ++tries < 60 )) || return 1
        if (( tries % 10 == 1 )) && _tavs_record_lock_dead; then rm -f "$_TAVS_RECORD_FILE.new"; else sleep 0.05; fi
    done
    set +C
    "$1" || exec rm -f "$_TAVS_RECORD_FILE.new"
}

tavs_record_write() {
    local state="$1" title="$1" now moment agents=0 usage="" result=0
    # The checks below set the cache's and the eyes' variables, which a worker goes on using: here they are local
    local _TAVS_CACHE_EXPIRES _TAVS_CACHE_TTL _TAVS_CACHE_TOKENS _TAVS_CACHE_KEEP _TAVS_CACHE_KEEP_TEXT _TAVS_CACHE_REST \
        _TAVS_CACHE_CHECKPOINT _TAVS_CACHE_SPEC _TAVS_CACHE_PROGRESS _TAVS_CACHE_WRITTEN _TAVS_CACHE_MARK_AT \
        _TAVS_CACHE_MARK_EXPIRES _TAVS_CACHE_NOW_EXPIRES _TAVS_CACHE_COLD _TAVS_CACHE_MIN _TAVS_CACHE_STAGE _TAVS_CACHE_WAIT \
        _TAVS_CACHE_TOKEN="" _TAVS_CHECKPOINT_WAIT _TAVS_CHECKPOINT_TOKEN _TAVS_CHECKPOINT_TINT _TAVS_CHECKPOINT_HOLDS \
        _TAVS_CHECKPOINT_ICON _TAVS_CHECKPOINT_SITUATION="" _TAVS_EYE_LEFT _TAVS_EYE_RIGHT _TAVS_WAITS _TAVS_DIALOG=0 \
        _TAVS_RESET_FINAL="" _TAVS_USAGE _TAVS_RECORD_SESSION="${TAVS_SESSION_ID:-}" _TAVS_RECORD_TEXT
    _tavs_record_begin || return 0
    # Bash 3.2 has no clock without a process: the delivery's time and the seconds this script runs since then
    now=$(( TAVS_DELIVERED_MS / 1000 + SECONDS )) moment=$(( TAVS_DELIVERED_MS / 1000 ))
    [[ "${TAVS_ORGANIZER_SYNTHETIC:-0}" != 1 ]] || moment="$now"
    if [[ "${2:-}" == count ]]; then
        # The record keeps its time: an older hook that comes last can still end its state
        _tavs_record_read && _tavs_record_same && [[ "$_TAVS_RECORD_OLD_STATE" == "$state" ]] || return 0
        local TAVS_DELIVERED_MS="$_TAVS_RECORD_OLD_AT"
    fi
    { read -r agents < "$SUBAGENT_COUNT_FILE"; } 2>/dev/null || true
    [[ "$agents" =~ $_TAVS_RECORD_NUMBER_RE ]] || agents=0
    tavs_facts_load
    tavs_spec_load

    # Only the eye mode "waits" paints work that goes on after the turn, and a turn that goes on after a compaction; here
    # they always count. Shells alone do not: without that mode no worker would ever end them.
    if tavs_turn_read; then
        case "$state" in
            complete|idle|reset)
                if [[ -n "$_TAVS_TURN_ENDED" ]]; then
                    [[ "$_TAVS_TURN_AFTER" != work ]] || state=background
                elif [[ "$state" == reset && "$_TAVS_TURN_PROMPTED" == 1 && "${TAVS_HOOK_SOURCE:-}" == compact ]] \
                    && (( _TAVS_TURN_BEGAN > 0 )); then
                    state=processing
                fi ;;
            processing|subagent|tool_error)
                # A background subagent works on after the turn
                [[ -z "$_TAVS_TURN_ENDED" || "$_TAVS_TURN_AFTER" != work || -z "${TAVS_HOOK_AGENT_ID:-}" ]] || state=background ;;
        esac
    fi
    title="$state"
    case "$state" in
        question) title=permission _TAVS_DIALOG=1 ;;
        idle) title=idle_1 ;;
        tool_error) title=processing; (( agents == 0 )) || title=subagent ;;
    esac
    if tavs_cache_load; then
        tavs_cache_eval "$now"
        (( _TAVS_CACHE_TOKENS == 0 )) || { _tavs_usage_text "$_TAVS_CACHE_TOKENS"; usage="$_TAVS_USAGE"; }
        _TAVS_CHECKPOINT_SITUATION="$_TAVS_CACHE_CHECKPOINT"
        _tavs_checkpoint_settled "$now" || _TAVS_CHECKPOINT_SITUATION=""
    else
        _TAVS_CACHE_TOKEN=""
    fi
    tavs_waits_eyes "$title"

    _tavs_record_compose || result=$?
    (( result != 1 )) || return 0
    if (( result == 2 )); then
        (( _TAVS_RECORD_OLD_AT < TAVS_DELIVERED_MS )) || return 0
        if (( ${#_TAVS_RECORD_OLD_AT} == ${#TAVS_DELIVERED_MS} )); then
            # Without the new time an older hook that comes last would write its older state. A writer who has the lock
            # may have read the old time before, or have renamed its record just now, so that the time stands in the
            # wrong one: then this record is written once more, after that one.
            printf 'v=1\nat=%s\n' "$TAVS_DELIVERED_MS" 2>/dev/null 1<> "$_TAVS_RECORD_FILE"
            [[ -e "$_TAVS_RECORD_FILE.new" ]] || _tavs_record_wanted || return 0
        fi
    fi
    (
        trap '' HUP INT TERM
        umask 077
        _tavs_record_lock _tavs_record_wanted || exit 0
        printf '%s' "$_TAVS_RECORD_TEXT" > "$_TAVS_RECORD_FILE.new" || exec rm -f "$_TAVS_RECORD_FILE.new"
        exec mv -f "$_TAVS_RECORD_FILE.new" "$_TAVS_RECORD_FILE"
    ) 2>/dev/null
    return 0
}

# The record is this session's, and no newer hook wrote it: a /clear or a resume can have started the next session here
_tavs_record_ours() {
    _tavs_record_read && _tavs_record_same && (( _TAVS_RECORD_OLD_AT <= TAVS_DELIVERED_MS ))
}

tavs_record_follow() {
    local _TAVS_RECORD_SESSION="${TAVS_SESSION_ID:-}"
    _tavs_record_begin && _tavs_record_ours || return 0
    tavs_record_write "$_TAVS_RECORD_OLD_STATE"
}

# At /exit the agent is often gone before its last hook looks for the terminal, and a hook has no other way to it. Then
# the session's id names the record, if the process in it has ended: a session can go on in another terminal.
_tavs_record_find() {
    [[ -n "$_TAVS_RECORD_SESSION" ]] || return 1
    for _TAVS_RECORD_FILE in "$HOME"/.cache/tavs/board/ttys*.env; do
        _tavs_record_read && [[ "$_TAVS_RECORD_OLD_SESSION" == "$_TAVS_RECORD_SESSION" ]] || continue
        kill -0 "$_TAVS_RECORD_OLD_PID" 2>/dev/null && continue
        TTY_DEVICE="${_TAVS_RECORD_FILE##*/}" TTY_DEVICE="/dev/${TTY_DEVICE%.env}"
        TAVS_AGENT_PID="$_TAVS_RECORD_OLD_PID" TAVS_AGENT_STARTED=0
        return 0
    done
    return 1
}

tavs_record_remove() {
    local _TAVS_RECORD_SESSION="${TAVS_SESSION_ID:-}"
    [[ -n "${TTY_DEVICE:-}" ]] || _tavs_record_find || return 0
    _tavs_record_begin && _tavs_record_ours || return 0
    (
        trap '' HUP INT TERM
        umask 077
        _tavs_record_lock _tavs_record_ours || exit 0
        exec rm -f "$_TAVS_RECORD_FILE" "$_TAVS_RECORD_FILE.new"
    ) 2>/dev/null
    return 0
}
