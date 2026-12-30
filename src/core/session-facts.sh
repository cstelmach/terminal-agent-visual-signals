#!/bin/bash
# ==============================================================================
# TAVS - Terminal Agent Visual Signals — Session Facts
# ==============================================================================
# The texts that say what a terminal's session works on, for its title and for the board:
#   project   the repository's folder name; in a linked worktree the main repository's, of a bare repository without
#             ".git"; outside a repository the folder's own name; ~ for the home folder
#   worktree  the folder name of a linked worktree, else empty
#   name      in a worktree its folder name; else the session's own name, of "web-shop · phase 4b" only "phase 4b"
#
# These are taken when a session starts and at each prompt, and stand in the terminal's turn file (turn-state.sh) until
# the next one: a cd during a turn changes none of them. The turn file and not the record of the board, because a prompt
# that a newer hook has overtaken writes no record, and its facts would be lost for the whole turn.
#
# Public functions (Bash 3.2):
#   tavs_facts_take <start|prompt>  takes them from the hook's folder and session name, into _TAVS_FACTS_TAKEN. Starts one
#                                   git, and no process at a prompt from the same folder
#   tavs_facts_load                 the terminal's facts, into _TAVS_FACT_PROJECT, _TAVS_FACT_WORKTREE, _TAVS_FACT_NAME
#   tavs_spec_load                  after tavs_facts_load: the name of the spec the session works on into _TAVS_FACT_NAME, in
#                                   place of the one there, and its phases into _TAVS_FACT_PROGRESS: [3/6]. Without a spec
#                                   the name stays and the progress is empty, also with a finished spec once the session goes
#                                   on, and in a worktree with one that has no phases
#   tavs_usage_load                 the size of the session's context, into _TAVS_USAGE: 🍫381k, or empty without data
# ==============================================================================

# Between the parts of the one line in the turn file: folder, repository (1 or empty), project, worktree, name
_TAVS_FACTS_SEP=$'\037'

# The last part of a path, into _TAVS_FACT_PROJECT; ~ for the home folder
_tavs_facts_project() {
    _TAVS_FACT_PROJECT="${1##*/}"
    [[ -n "$_TAVS_FACT_PROJECT" ]] || _TAVS_FACT_PROJECT=/
    [[ "$1" -ef "$HOME" ]] && _TAVS_FACT_PROJECT="~"
    return 0
}

# Project and worktree as git sees a folder; 1 outside a repository (or with a git before 2.31, without --path-format)
_tavs_facts_repository() {
    local own="" common="" top=""
    { IFS= read -r own; IFS= read -r common; IFS= read -r top; } < <(
        git -C "$1" rev-parse --path-format=absolute --git-dir --git-common-dir --show-toplevel 2>/dev/null)
    [[ "$own" == /* && "$common" == /* ]] || return 1
    _TAVS_FACT_WORKTREE=""
    if [[ "$own" != "$common" ]]; then
        _TAVS_FACT_WORKTREE="${top##*/}"
    elif [[ -n "$top" ]]; then
        _tavs_facts_project "$top"
        return 0
    fi
    # A linked worktree or a bare repository: the folder with git's data names it, a hidden one (.git, .bare) its parent
    case "${common##*/}" in
        .*) _tavs_facts_project "${common%/*}" ;;
        *)  _tavs_facts_project "${common%.git}" ;;
    esac
    return 0
}

_tavs_facts_split() {
    local s="$_TAVS_FACTS_SEP" rest
    rest="${_TAVS_TURN_FACTS:-}$s$s$s$s"
    _TAVS_FACT_FOLDER="${rest%%"$s"*}" rest="${rest#*"$s"}"
    _TAVS_FACT_REPOSITORY="${rest%%"$s"*}" rest="${rest#*"$s"}"
    _TAVS_FACT_PROJECT="${rest%%"$s"*}" rest="${rest#*"$s"}"
    _TAVS_FACT_WORKTREE="${rest%%"$s"*}" rest="${rest#*"$s"}"
    _TAVS_FACT_NAME="${rest%%"$s"*}"
}

tavs_facts_take() {
    local s="$_TAVS_FACTS_SEP" folder="${TAVS_CWD:-$PWD}" name="${TAVS_SESSION_TITLE:-}" field text=""
    _tavs_facts_split
    if [[ "$1" == start || -z "$_TAVS_FACT_PROJECT" || "$_TAVS_FACT_FOLDER" != "$folder" ]]; then
        [[ "$1" != start ]] || _TAVS_FACT_REPOSITORY=""
        if _tavs_facts_repository "$folder"; then
            _TAVS_FACT_REPOSITORY=1
        elif [[ -z "$_TAVS_FACT_REPOSITORY" ]]; then
            # Agents step into temporary folders: outside of any repository the last one stays
            _TAVS_FACT_WORKTREE=""
            _tavs_facts_project "$folder"
        fi
    fi
    name="${name##* · }"
    [[ -z "$_TAVS_FACT_WORKTREE" ]] || name="$_TAVS_FACT_WORKTREE"
    for field in "$folder" "$_TAVS_FACT_REPOSITORY" "$_TAVS_FACT_PROJECT" "$_TAVS_FACT_WORKTREE" "$name"; do
        text+="${field//[[:cntrl:]]/ }$s"
    done
    _TAVS_FACTS_TAKEN="$text"
}

tavs_facts_load() {
    [[ -n "${_TAVS_TURN_FACTS:-}" ]] || tavs_turn_read || true
    if [[ -z "$_TAVS_TURN_FACTS" ]]; then
        # No start and no prompt seen (an agent without such hooks, a cleaned /tmp, a session older than this file): this
        # hook's folder has to do. It is kept, so that the next hooks need no git
        tavs_facts_take prompt
        _tavs_turn_write facts "${TAVS_DELIVERED_MS:-0}" main "" || true
        _TAVS_TURN_FACTS="$_TAVS_FACTS_TAKEN"
    fi
    _tavs_facts_split
}

# From claude-statusband's file, so it is as new as the status line
tavs_spec_load() {
    _TAVS_FACT_PROGRESS=""
    [[ "${_TAVS_CACHE_PINNED:-0}" == 1 ]] || tavs_cache_load || return 0
    # The status line keeps the last spec: a finished one counts only while its final checkpoint stands, because after that the
    # session works on something else. And in a worktree a spec without phases says less than the folder
    [[ "$_TAVS_CACHE_PROGRESS" != fin || "$_TAVS_CACHE_CHECKPOINT" == final ]] || return 0
    [[ -n "$_TAVS_CACHE_PROGRESS" || -z "$_TAVS_FACT_WORKTREE" ]] || return 0
    _TAVS_FACT_NAME="${_TAVS_CACHE_SPEC:-$_TAVS_FACT_NAME}"
    _TAVS_FACT_PROGRESS="${_TAVS_CACHE_PROGRESS:+[$_TAVS_CACHE_PROGRESS]}"
}

# The usage's text for a number of tokens and, when known, the share of the window they fill in percent
_tavs_usage_text() {
    local tokens="$1" percent="${2:-}" window="${CONTEXT_WINDOW_SIZE:-${TAVS_CONTEXT_WINDOW_SIZE:-200000}}" last
    [[ -n "$percent" ]] || percent=$(( window > 0 ? tokens * 100 / window : 0 ))
    last=$(( ${#TAVS_CONTEXT_FOOD_21[@]} - 1 )) percent=$(( percent / 5 ))
    (( percent <= last )) || percent="$last"
    _TAVS_USAGE="${TAVS_CONTEXT_FOOD_21[$percent]}$(( (tokens + 500) / 1000 ))k"
}

tavs_usage_load() {
    _TAVS_USAGE=""
    # claude-statusband's file first: it costs no process
    if [[ "${_TAVS_CACHE_PINNED:-0}" == 1 ]] || tavs_cache_load; then
        if (( _TAVS_CACHE_TOKENS > 0 )); then _tavs_usage_text "$_TAVS_CACHE_TOKENS"; return 0; fi
    fi
    load_context_data
    [[ "${TAVS_CONTEXT_TOKENS:-}" =~ ^[1-9][0-9]{0,11}$ && "${TAVS_CONTEXT_PCT:-}" =~ ^[0-9]{1,3}$ ]] || return 0
    _tavs_usage_text "$TAVS_CONTEXT_TOKENS" "$TAVS_CONTEXT_PCT"
}
