#!/bin/bash
# ==============================================================================
# TAVS - Terminal Agent Visual Signals — Turn State
# ==============================================================================
# What a terminal's session is in the middle of, which the state table's one word cannot say: does a
# turn run, did the session have a prompt, what still runs after the turn, and which dialogs are open.
# From it every hook decides, before its observation, whether it may touch the terminal: while a dialog
# waits for the person, no other hook takes its colour, its title or its timer away.
#
# The file: $_TAVS_TMP_DIR/turn.<tty>, one line, changed under a lock of its own (as the state table's, but with
# only two process starts, because the end and the start of every turn change it) and only when something changes:
#   <tty> <session> <prompted> <began> <ended> <after> [<dialog> ...]
#   prompted  1 once the session had a prompt since its start or resume
#   began     when the newest turn (or the session) began, milliseconds
#   ended     when the turn ended, milliseconds; - while one runs
#   after     what is left after the turn: none, shell (only background shells), work (a background subagent or
#             workflow) or failed (an API error ended it)
#   dialog    <opened, ms>:<permission|question>:<agent id, or main>:<tool>[:<mark of the call>], the newest last
# and a second line with the session's facts (session-facts.sh), taken by the hook that began the turn or the session.
# Without a file (macOS cleans /tmp) a session counts as prompted, with no turn's end and no dialog.
#
# Times are the hooks' delivery times: hooks run side by side, so an older one can come last.
#
# Public functions (Bash 3.2; no process unless something changes):
#   tavs_turn_read            the terminal's line, into _TAVS_TURN_*; 1 when this session has none
#   tavs_turn_gate <state> [argument]  a hook's part: records it, then sets _TAVS_HOOK_STATE and _TAVS_HOOK_ARG to
#                             what the terminal shall show; 1 when the hook leaves the terminal alone
#   tavs_turn_background      true while background work keeps the finished turn's session "at work"
#   tavs_turn_end_state       how the ended turn stands on the screen, into _TAVS_END_STATE: complete, error or background
#   tavs_turn_any_dialog [session]  true when any terminal, or this session, has an open dialog (needs no other module)
# ==============================================================================

_TAVS_TURN_NUMBER_RE='^[0-9]{1,16}$'
_TAVS_TURN_LETTERS=ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789

_tavs_turn_file() {
    _TAVS_TURN_FILE="${_TAVS_TMP_DIR:-${TAVS_TMP_DIR:-/tmp/tavs}}/turn.${TTY_SAFE:-unknown}"
}

tavs_turn_read() {
    local tty="" session="" prompted="" began="" ended="" after="" dialogs="" facts=""
    _TAVS_TURN_OWNER="" _TAVS_TURN_OWNER_BEGAN=0 _TAVS_TURN_SESSION="${TAVS_SESSION_ID:-}" _TAVS_TURN_PROMPTED=1 _TAVS_TURN_BEGAN=0
    _TAVS_TURN_ENDED="" _TAVS_TURN_AFTER=none _TAVS_TURN_DIALOGS="" _TAVS_TURN_FACTS=""
    # No regular expression: one with {0,127} costs as much as a subshell, and every hook reads this several times. The
    # letters spelled out, because in a range bash 3.2 finds an "é" too
    [[ "$_TAVS_TURN_SESSION" == [$_TAVS_TURN_LETTERS]* && "$_TAVS_TURN_SESSION" != *[!${_TAVS_TURN_LETTERS}_-]* \
        && ${#_TAVS_TURN_SESSION} -le 128 ]] \
        || _TAVS_TURN_SESSION=-
    _tavs_turn_file
    [[ -f "$_TAVS_TURN_FILE" && ! -L "$_TAVS_TURN_FILE" && -O "$_TAVS_TURN_FILE" ]] || return 1
    { read -r tty session prompted began ended after dialogs; IFS= read -r facts; } 2>/dev/null < "$_TAVS_TURN_FILE" || true
    [[ "$tty" == "${TTY_SAFE:-}" && "$prompted" == [01] && "$began" =~ $_TAVS_TURN_NUMBER_RE ]] || return 1
    _TAVS_TURN_OWNER="$session" _TAVS_TURN_OWNER_BEGAN="$began"
    # Another session on this terminal starts afresh; a call without a session (by hand) acts on the line there is
    [[ "$_TAVS_TURN_SESSION" == - || "$_TAVS_TURN_SESSION" == "$session" ]] || return 1
    _TAVS_TURN_SESSION="$session" _TAVS_TURN_PROMPTED="$prompted" _TAVS_TURN_BEGAN="$began" _TAVS_TURN_DIALOGS="$dialogs"
    _TAVS_TURN_FACTS="$facts"
    [[ "$ended" =~ $_TAVS_TURN_NUMBER_RE ]] && _TAVS_TURN_ENDED="$ended"
    case "$after" in shell|work|failed) _TAVS_TURN_AFTER="$after" ;; esac
    return 0
}

# A hook of time $1 is a late one of a session that another one has replaced on this terminal (/clear, /branch)
_tavs_turn_overtaken() {
    [[ -n "$_TAVS_TURN_OWNER" && "$_TAVS_TURN_OWNER" != "$_TAVS_TURN_SESSION" ]] && (( $1 < _TAVS_TURN_OWNER_BEGAN ))
}

_tavs_turn_row() {
    _TAVS_TURN_ROW="${TTY_SAFE:-unknown} $_TAVS_TURN_SESSION $_TAVS_TURN_PROMPTED $_TAVS_TURN_BEGAN"
    _TAVS_TURN_ROW+=" ${_TAVS_TURN_ENDED:--} $_TAVS_TURN_AFTER${_TAVS_TURN_DIALOGS:+ $_TAVS_TURN_DIALOGS}"
}

# Applies one event to the line read: <event> <time, ms> <agent> <tool> [what is left after the turn, a prompt's source,
# or the call's mark]
_tavs_turn_next() {
    local event="$1" ms="$2" agent="$3" tool="$4" entry rest kept="" closed=0 kind=permission
    case "$event" in
        start)
            # A session's start that a prompt has overtaken changes nothing
            (( ms < _TAVS_TURN_BEGAN )) && return 0
            _TAVS_TURN_PROMPTED=0 _TAVS_TURN_BEGAN="$ms" _TAVS_TURN_ENDED="" _TAVS_TURN_AFTER=none
            _TAVS_TURN_FACTS="${_TAVS_FACTS_TAKEN:-}" ;;
        prompt)
            _TAVS_TURN_PROMPTED=1
            (( ms < _TAVS_TURN_BEGAN )) && return 0
            [[ -n "$_TAVS_TURN_ENDED" ]] && (( ms < _TAVS_TURN_ENDED )) && return 0
            _TAVS_TURN_BEGAN="$ms" _TAVS_TURN_ENDED="" _TAVS_TURN_AFTER=none
            _TAVS_TURN_FACTS="${_TAVS_FACTS_TAKEN:-}" ;;
        facts)
            # Without a start and a prompt seen: 0 as the turn's begin says that nothing is known of it
            [[ -n "$_TAVS_TURN_FACTS" ]] || _TAVS_TURN_FACTS="${_TAVS_FACTS_TAKEN:-}"
            return 0 ;;
        end)
            (( ms < _TAVS_TURN_BEGAN )) && return 0
            _TAVS_TURN_PROMPTED=1 _TAVS_TURN_ENDED="$ms" _TAVS_TURN_AFTER="${5:-none}" ;;
        open|result)
            if [[ "$agent" == main ]]; then
                # Older than the turn's end: a late hook. Newer: the turn goes on without a prompt (a Stop hook blocked it)
                [[ -n "$_TAVS_TURN_ENDED" ]] && (( ms <= _TAVS_TURN_ENDED )) && return 0
                _TAVS_TURN_PROMPTED=1 _TAVS_TURN_ENDED="" _TAVS_TURN_AFTER=none
            fi ;;
    esac
    if [[ "$event" == open ]]; then
        [[ "$tool" == AskUserQuestion ]] && kind=question
        _TAVS_TURN_DIALOGS+="${_TAVS_TURN_DIALOGS:+ }$ms:$kind:$agent:$tool${5:+:$5}"
        return 0
    fi
    for entry in $_TAVS_TURN_DIALOGS; do
        [[ "${entry%%:*}" =~ $_TAVS_TURN_NUMBER_RE ]] || continue
        rest="${entry#*:}" rest="${rest#*:}"
        case "$event" in
            # One result closes one dialog of its call, the oldest, unless that opened later. Where one of the two has no mark,
            # the agent and the tool say whose it is
            result) [[ "$closed" == 0 && ( "$rest" == "$agent:$tool" || "$rest:" == "$agent:$tool:${5:+$5:}"* ) ]] \
                && (( ${entry%%:*} <= ms )) && { closed=1; continue; } ;;
            batch) [[ "${rest%%:*}" == "$agent" ]] && (( ${entry%%:*} <= ms )) && continue ;;
            agent-end|end) [[ "$agent" == all || "${rest%%:*}" == "$agent" ]] && continue ;;
            # Both hooks ask git first, so a dialog can have opened since
            start) (( ${entry%%:*} <= ms )) && continue ;;
            # A prompt can be typed while a subagent's dialog is on the screen. The one that reports a subagent's end closes
            # that agent's: stopped while it asked, it sends no hook of its own
            prompt) (( ${entry%%:*} <= ms )) && [[ "${rest%%:*}" == main || "task:${rest%%:*}" == "${5:-}" ]] && continue ;;
        esac
        kept+="${kept:+ }$entry"
    done
    _TAVS_TURN_DIALOGS="$kept"
    return 0
}

# The event applied to the line as it is under the lock, written whole by a rename; "over" empties the file of a session
# that has ended. The folder must be the user's own.
_tavs_turn_write() (
    umask 077
    [[ -n "${TTY_SAFE:-}" && -O "${_TAVS_TURN_FILE%/*}" && ! -L "${_TAVS_TURN_FILE%/*}" ]] || exit 1
    exec 9>> "$_TAVS_TURN_FILE.lock" && _tavs_lock_fd9 || exit 1
    tavs_turn_read || true
    ! _tavs_turn_overtaken "$2" || exit 0
    if [[ "$1" == over ]]; then
        [[ "$_TAVS_TURN_OWNER" != "$_TAVS_TURN_SESSION" ]] || (( $2 < _TAVS_TURN_BEGAN )) || : > "$_TAVS_TURN_FILE"
        exit 0
    fi
    _tavs_turn_next "$@"
    _tavs_turn_row
    printf '%s\n%s\n' "$_TAVS_TURN_ROW" "$_TAVS_TURN_FACTS" > "$_TAVS_TURN_FILE.$$" && mv -f "$_TAVS_TURN_FILE.$$" "$_TAVS_TURN_FILE"
) 2>/dev/null

# Records an event of the hook that runs: <event> <agent> <tool> [_tavs_turn_next's last]
_tavs_turn_apply() {
    local before ms="${TAVS_DELIVERED_MS:-}"
    if [[ ! "$ms" =~ $_TAVS_TURN_NUMBER_RE ]]; then
        # Agents without an intake: a tool's result during a turn changes nothing and needs no clock
        [[ "$1" == result && "$_TAVS_TURN_PROMPTED" == 1 && -z "$_TAVS_TURN_ENDED$_TAVS_TURN_DIALOGS" ]] && return 0
        ms=$(get_time_ms)
    fi
    _tavs_turn_row; before="$_TAVS_TURN_ROW"
    _tavs_turn_next "$1" "$ms" "$2" "$3" "${4:-}"
    _tavs_turn_row
    [[ "$_TAVS_TURN_ROW" == "$before" ]] && return 0
    # What was applied here holds for this hook also when the lock cannot be had
    _tavs_turn_write "$1" "$ms" "$2" "$3" "${4:-}" || return 0
    tavs_turn_read || true
    return 0
}

tavs_turn_background() {
    local limit="${TAVS_BACKGROUND_LIMIT:-1800}"
    case "$_TAVS_TURN_AFTER" in
        work) return 0 ;;
        # A development server never ends: after 30 minutes a session with only shells counts as finished
        shell) [[ -n "$_TAVS_TURN_ENDED" ]] && (( $(date +%s) < _TAVS_TURN_ENDED / 1000 + limit )) ;;
        *) return 1 ;;
    esac
}

tavs_turn_end_state() {
    _TAVS_END_STATE=complete
    if [[ "${_TAVS_TURN_AFTER:-none}" == failed ]]; then _TAVS_END_STATE=error
    elif [[ "${_TAVS_TURN_AFTER:-none}" != none ]] && tavs_waits_mode && tavs_turn_background; then _TAVS_END_STATE=background; fi
}

tavs_turn_any_dialog() {
    local file tty session prompted began ended after dialogs
    for file in "${_TAVS_TMP_DIR:-${TAVS_TMP_DIR:-/tmp/tavs}}"/turn.*; do
        [[ "$file" == *.lock ]] && continue
        dialogs=""
        { read -r tty session prompted began ended after dialogs; } 2>/dev/null < "$file" || continue
        [[ -n "$dialogs" && ( -z "${1:-}" || "$session" == "$1" ) ]] && return 0
    done
    return 1
}

_tavs_turn_show() {
    _TAVS_HOOK_STATE="$1" _TAVS_HOOK_ARG="${2:-}"
    return 0
}

tavs_turn_gate() {
    local state="$1" arg="${2:-}" agent="${TAVS_HOOK_AGENT_ID:-}" tool="${TAVS_HOOK_TOOL:-}" before top known=1 closed=0
    local whose=main count=0 call="${TAVS_HOOK_CALL//[!0-9a-f]/}"
    agent="${agent//[!A-Za-z0-9_-]/_}" tool="${tool//[!A-Za-z0-9_.-]/_}"
    agent="${agent:-main}"
    _TAVS_DIALOG_CLOSED=0
    _tavs_turn_show "$state" "$arg"
    # A hook of Claude Code whose payload could not be read (over 1 MB) says nothing about the turn
    [[ "${TAVS_AGENT:-}" == claude && -z "${TAVS_SESSION_ID:-}" ]] && known=0
    tavs_turn_read || true
    before="$_TAVS_TURN_DIALOGS"
    if [[ "$known" == 1 && "$state:$arg" != reset:session-end && "${TAVS_DELIVERED_MS:-}" =~ $_TAVS_TURN_NUMBER_RE ]] \
        && _tavs_turn_overtaken "$TAVS_DELIVERED_MS"; then
        return 1
    fi
    # A subagent's API error is its end (no SubagentStop follows it), its Esc closes its dialogs
    if [[ "$agent" != main && "$state" == complete ]]; then
        if [[ "$arg" == failed ]]; then state=subagent-stop arg=""; else state=processing arg=batch; fi
        _tavs_turn_apply agent-end "$agent" ""
        _tavs_turn_show "$state" "$arg"
    elif [[ "$known" == 1 ]]; then
        case "$state:$arg" in
            reset:session-end)
                # The end of a session that another one has replaced here (/clear, /branch)
                if [[ -n "$_TAVS_TURN_OWNER" && "$_TAVS_TURN_SESSION" != "$_TAVS_TURN_OWNER" ]]; then
                    tavs_cache_clear_prompt
                    return 1
                fi
                [[ -z "$_TAVS_TURN_OWNER" ]] || _tavs_turn_write over "${TAVS_DELIVERED_MS:-$(get_time_ms)}" || true
                return 0 ;;
            reset:*) [[ "${TAVS_HOOK_SOURCE:-}" == compact ]] || { tavs_facts_take start; _tavs_turn_apply start main ""; return 0; } ;;
            processing:new-prompt) tavs_facts_take prompt; _tavs_turn_apply prompt main "" "${TAVS_HOOK_SOURCE:-}"
                [[ -n "$_TAVS_TURN_DIALOGS" ]] || return 0 ;;
            permission:notify) ;;
            permission:*)
                # Only Claude Code names the tool, and only a session with the PostToolBatch route tells every answer:
                # without both nothing is tracked
                [[ -n "$tool" && "${TAVS_HOOK_BATCH:-}" == 1 ]] || return 0
                _tavs_turn_apply open "$agent" "$tool" "$call"
                [[ " $_TAVS_TURN_DIALOGS " == *":$agent:$tool${call:+:$call} "* ]]; return ;;
            processing:batch) _tavs_turn_apply batch "$agent" "" ;;
            processing:*|tool_error:*) _tavs_turn_apply result "$agent" "$tool" "$call" ;;
            subagent-stop:*) _tavs_turn_apply agent-end "$agent" "" ;;
            complete:failed) _tavs_turn_apply end main "" failed ;;
            complete:interrupted) _tavs_turn_apply end main "" none ;;
            complete:*)
                # A list without a subagent or a workflow: nobody is left who could wait for an answer
                case "${TAVS_HOOK_BACKGROUND:-}" in none|shell) whose=all ;; esac
                _tavs_turn_apply end "$whose" "" "${TAVS_HOOK_BACKGROUND:-none}" ;;
        esac
    elif [[ "$state:$arg" == processing:batch ]]; then
        # A payload over 1 MB, a large result for example. It answers what the main agent asked before, unless it can be a
        # subagent's: then the dialog waits for the next hook that says whose it is
        { read -r count < "$SUBAGENT_COUNT_FILE"; } 2>/dev/null || true
        [[ "$count" == [1-9]* ]] || _tavs_turn_apply batch main ""
    fi

    # A dialog is open: the hook's counters change, the terminal keeps showing the newest dialog
    if [[ -n "$_TAVS_TURN_DIALOGS" ]]; then
        case "$state" in
            subagent-start) increment_subagent_count ;;
            subagent-stop) decrement_subagent_count >/dev/null ;;
            complete) reset_subagent_count ;;
        esac
        top="${_TAVS_TURN_DIALOGS##* }" top="${top#*:}" top="${top%%:*}"
        read_session_state || true
        if [[ "$SESSION_STATE" == "$top" && "$state" != permission ]]; then
            # The record counts the subagents also while the dialog holds the terminal
            case "$state" in subagent-*) ! type _tavs_record &>/dev/null || _tavs_record "$top" count ;; esac
            return 1
        fi
        [[ "$top" == question ]] || top=""
        _tavs_turn_show permission "$top"
        return 0
    fi

    # This hook closed the last dialog, and the terminal still shows it
    if [[ -n "$before" ]] && read_session_state; then
        case "$SESSION_STATE" in permission|question) closed=1 _TAVS_DIALOG_CLOSED=1 ;; esac
    fi
    case "$state:$arg" in
        idle:*)
            # An API error waits for the person, and background work goes on: neither fades
            read_session_state || true
            case "$SESSION_STATE" in error|background) return 1 ;; esac ;;
        reset:*)
            # After a compaction the session is where it was before
            if [[ "$_TAVS_TURN_PROMPTED" == 1 && -z "$_TAVS_TURN_ENDED" ]] && (( _TAVS_TURN_BEGAN > 0 )); then
                ! tavs_waits_mode || _tavs_turn_show processing
            elif [[ "$_TAVS_TURN_AFTER" == failed ]] || { tavs_waits_mode && tavs_turn_background; }; then
                _tavs_turn_show complete resume
            fi ;;
        processing:batch)
            # Also when the prompt's own hook, still on its way, has not painted it yet
            [[ -n "$before" ]] || return 1
            if [[ -n "$_TAVS_TURN_ENDED" ]]; then _tavs_turn_show complete resume; else _tavs_turn_show processing; fi ;;
        processing:*|tool_error:*)
            if [[ "$known" == 1 && -n "$_TAVS_TURN_ENDED" ]]; then
                # The main agent's result is older than its turn's end; a subagent's belongs to background work
                [[ "$agent" == main ]] && return 1
                if tavs_waits_mode; then
                    # Also when the prompt's own hook, still on its way, has not painted it yet: this one overtakes it
                    [[ -n "$before" ]] || return 1
                    _tavs_turn_show complete resume
                fi
            fi ;;
        subagent-start:*)
            [[ "$agent" != main && -n "$_TAVS_TURN_ENDED" ]] && tavs_waits_mode && return 1 ;;
        subagent-stop:*)
            if [[ "$closed" == 1 && -n "$_TAVS_TURN_ENDED" ]]; then
                decrement_subagent_count >/dev/null
                _tavs_turn_show complete resume
            fi ;;
    esac
    return 0
}
