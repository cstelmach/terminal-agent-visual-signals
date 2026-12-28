#!/usr/bin/env bats
# ==============================================================================
# Integration test: the idle worker's cache phase (cache-keeper SPEC appendix L.6). Between hooks
# the worker paints the cache tint's stages and keeps {CACHE} in the title current until the cache
# is cold, then paints its state's own background with ❄️ in the title and ends. A workflow
# checkpoint's situation replaces the idle fade with its own tint and keeps it, with
# {CHECKPOINT} in the title, until the person acts; a question dialog is permission's question
# variant. A fixture helper records each managed render (background, title) instead of writing a
# terminal.
# ==============================================================================

REPO_ROOT=""
TEST_HOME=""
RUNTIME_DIR=""
SESSION="0a1b2c3d-0000-4000-8000-000000000001"

setup() {
    REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
    [[ -n "${TAVS_TEST_ROOT:-}" ]] || return 1
    TEST_HOME=$(mktemp -d "$TAVS_TEST_ROOT/cache-worker.XXXXXX")
    RUNTIME_DIR="$TEST_HOME/runtime"
    export TAVS_RUNTIME_DIR="$RUNTIME_DIR" TAVS_TMP_DIR="$TEST_HOME/state" XDG_RUNTIME_DIR="$TEST_HOME/xdg"
    export TAVS_CACHE_SIGNAL_DIR="$TEST_HOME/signal" TAVS_SESSION_ID="$SESSION"
    export TAVS_CHECKPOINT_ICON_FINAL="🏁" TAVS_CHECKPOINT_ICON_DIALOG="💬"
    mkdir -p "$TEST_HOME/.tavs" "$TAVS_TMP_DIR" "$XDG_RUNTIME_DIR" "$RUNTIME_DIR" "$TAVS_CACHE_SIGNAL_DIR"
    export TAVS_TEST_HELPER_BIN="$TEST_HOME/helper"
    cat > "$TAVS_TEST_HELPER_BIN" <<'HELPER'
#!/bin/bash
case "$1" in
    --validate-config)
        if [[ "$2" == --managed-output-capabilities ]]; then printf 'tavs-managed-output-schema=1\n'
        else printf 'tavs-organizer-schema=1\n'; fi ;;
    --organizer-context) printf 'fixture-context\n' ;;
    # As the app does: the hook's session id from its JSON, so a hook run through the adapter
    # reads this session's signal file
    --organizer-intake)
        payload=$(cat) sid="" re='"session_id":"([^"]*)"'
        [[ "$payload" =~ $re ]] && sid="${BASH_REMATCH[1]}"
        printf 'TAVS_SESSION_ID\0%s\0TAVS_ORGANIZER_CONTEXT\0%s\0TAVS_ORGANIZER_INTAKE\0%s\0' "$sid" fixture-context 1 ;;
    --organizer-observe) exit 0 ;;
    # A newer delivery owns the terminal (fixture-stale): the context check refuses, as renders do
    --managed-check-context) [[ -f "$TAVS_RUNTIME_DIR/fixture-stale" ]] && exit 3; exit 0 ;;
    --managed-render)
        fields=()
        while IFS= read -r -d '' value; do fields+=("$value"); done
        [[ "${#fields[@]}" == 23 ]] || exit 1
        [[ -f "$TAVS_RUNTIME_DIR/fixture-stale" ]] && exit 3
        # register: another hook lists its timer while this render is checked
        if [[ -f "$TAVS_RUNTIME_DIR/fixture-register" ]]; then
            cat "$TAVS_RUNTIME_DIR/fixture-register" >> "$TAVS_TMP_DIR/timers.${4//\//_}"
            rm -f "$TAVS_RUNTIME_DIR/fixture-register"
        fi
        printf '%s|%s\n' "${fields[0]}" "${fields[19]}" >> "$TAVS_RUNTIME_DIR/attempts"
        [[ -f "$TAVS_RUNTIME_DIR/fixture-fail" ]] && exit 1
        # fail-once: this render fails, and the file it names (if any) becomes the signal file
        if [[ -f "$TAVS_RUNTIME_DIR/fixture-fail-once" ]]; then
            next=$(cat "$TAVS_RUNTIME_DIR/fixture-fail-once")
            rm -f "$TAVS_RUNTIME_DIR/fixture-fail-once"
            [[ -n "$next" ]] && mv "$next" "$TAVS_CACHE_SIGNAL_DIR/$TAVS_SESSION_ID.env"
            exit 1
        fi
        printf '%s|%s\n' "${fields[0]}" "${fields[19]}" >> "$TAVS_RUNTIME_DIR/renders"
        printf 'rendered\n' ;;
    --managed-forced-reset) printf 'forced-reset\n' >> "$TAVS_RUNTIME_DIR/renders" ;;
    *) exit 1 ;;
esac
HELPER
    chmod +x "$TAVS_TEST_HELPER_BIN"
}

teardown() {
    [[ -n "${_WORKER_PID:-}" ]] && kill "$_WORKER_PID" 2>/dev/null || true
    [[ -n "${_WORKER_PID:-}" ]] && wait "$_WORKER_PID" 2>/dev/null || true
    local pid
    pid=$(_timer_pid)
    [[ -n "$pid" ]] && kill "$pid" 2>/dev/null || true
    # A timer the state table lost (the orphan action) and every timer the TTY's list names: a
    # background process left running holds Bats's fd 3 and keeps the run waiting
    for pid in $(cat "$RUNTIME_DIR/orphan" "$TAVS_TMP_DIR"/timers.* 2>/dev/null | awk '{ print $1 }'); do
        kill "$pid" 2>/dev/null || true
    done
}

# _signal <seconds left> [tokens] [keep] [keep_text] [rest] [checkpoint]
_signal() {
    printf 'v=1\nsession=%s\nexpires=%s\nttl=1h\ntokens=%s\nkeep=%s\nkeep_text=%s\nrest=%s\ncheckpoint=%s\nwritten=1\n' \
        "$SESSION" "$(( $(date +%s) + $1 ))" "${2:-200000}" "${3:-0}" "${4:-}" "${5:-0}" "${6:-}" \
        > "$TAVS_CACHE_SIGNAL_DIR/$SESSION.env"
}

# The colours a hook resolved (each _run writes them): the cache's, permission's, the checkpoint
# situations' and the question dialog's.
_colors() {
    IFS='|' read -r yellow red permission waiting questions auto question < "$RUNTIME_DIR/colors"
}
# The checkpoint situations' colours exist and differ (an empty one would make a pattern match any
# title-only render).
_checkpoint_colors() {
    _colors
    [[ -n "$waiting" && -n "$questions" && -n "$auto" && "$waiting" != "$questions" && "$waiting" != "$auto" ]]
}

# The worker's pid from the session state table (the 5th field of this TTY's row), if any.
_timer_pid() {
    local tty_safe="${TTY_FILE//\//_}"
    [[ -f "$TAVS_TMP_DIR/state" ]] || return 0
    awk -v t="$tty_safe" '$1 == t { print $5 }' "$TAVS_TMP_DIR/state" | tail -1
}

# A script that loads TAVS as a hook does and runs one action: idle (the idle worker), permission
# or reset (the hook's cache start), permission-pending (the hook's own render still queued when the
# cache starts), lock (lock_tavs_title), or kill (a later hook that starts no timer: it ends the ones
# it supersedes). FIXTURE_STAGE sets the one idle stage's seconds, FIXTURE_PERMISSION overrides
# ENABLE_PERMISSION.
_write_script() {
    cat > "$1" <<'SCRIPT'
#!/bin/bash
export HOME="$1" CFFIXED_USER_HOME="$1" ZDOTDIR="$1" TTY_DEVICE="$2"
CORE_DIR="$3"
source "$CORE_DIR/mute-gate.sh"
source "$CORE_DIR/theme-config-loader.sh"
source "$CORE_DIR/session-state.sh"
source "$CORE_DIR/turn-state.sh"
source "$CORE_DIR/terminal-osc-sequences.sh"
source "$CORE_DIR/spinner.sh"
source "$CORE_DIR/palette-mode-helpers.sh"
source "$CORE_DIR/cache-signal.sh"
source "$CORE_DIR/idle-worker-background.sh"
source "$CORE_DIR/terminal-detection.sh"
source "$CORE_DIR/backgrounds.sh"
source "$CORE_DIR/title-management.sh"
source "$CORE_DIR/subagent-counter.sh"
source "$CORE_DIR/session-icon.sh"
source "$CORE_DIR/dir-icon.sh"
source "$CORE_DIR/context-data.sh"
_tavs_mute_gate_init
TAVS_TITLE_MODE=full ENABLE_TITLE_PREFIX=true TAVS_IDENTITY_MODE=off
TAVS_TITLE_FORMAT='{FACE} {CACHE} {CHECKPOINT} {BASE}'
UNIFIED_CHECK_INTERVAL=0.2 UNIFIED_STAGE_DURATIONS=(${FIXTURE_STAGE:-1}) UNIFIED_STAGE_COLORS=(reset) TAVS_CACHE_TICK=1
[[ -n "${FIXTURE_PERMISSION:-}" ]] && ENABLE_PERMISSION="$FIXTURE_PERMISSION"
case "$4" in
    # As trigger.sh lists every timer it starts (this script's process is the worker)
    idle) _tavs_organizer_begin complete; _tavs_timer_register $$; unified_timer_worker "$TTY_DEVICE" ;;
    permission|reset) _tavs_organizer_begin "$4"; record_state "$4"; _tavs_cache_start "$4" ;;
    permission-pending)
        _tavs_organizer_begin permission; record_state permission
        _tavs_render_begin; _tavs_render_queue title "hook"; _tavs_cache_start permission ;;
    lock) lock_tavs_title ;;
    kill) _tavs_organizer_begin processing; _tavs_cache_restart "" ;;
    # orphan: a timer started and then lost from the state table, as a race of two hooks leaves one
    orphan)
        _tavs_organizer_begin processing; record_state processing; _tavs_cache_start processing
        read_session_state; printf '%s\n' "$SESSION_TIMER_PID" > "$TAVS_RUNTIME_DIR/orphan"; record_state processing ;;
esac
printf '%s|%s|%s|%s|%s|%s|%s\n' "$COLOR_CACHE_YELLOW" "$COLOR_CACHE_RED" "$COLOR_PERMISSION" "$COLOR_CHECKPOINT_WAITING" \
    "$COLOR_CHECKPOINT_QUESTIONS" "$COLOR_CHECKPOINT_AUTO" "$COLOR_PERMISSION_QUESTION" > "$TAVS_RUNTIME_DIR/colors"
SCRIPT
    chmod +x "$1"
}

# Runs an action under /bin/bash (3.2 on macOS, as Claude Code's hooks run TAVS); for idle, in the
# background as $_WORKER_PID.
_run() {
    TTY_FILE="${TTY_FILE:-$(mktemp "$TEST_HOME/tty.XXXXXX")}"
    local script="$TEST_HOME/hook.sh"
    _write_script "$script"
    if [[ "$1" == idle ]]; then
        /bin/bash "$script" "$TEST_HOME" "$TTY_FILE" "$REPO_ROOT/src/core" idle 2>/dev/null &
        _WORKER_PID=$!
    else
        /bin/bash "$script" "$TEST_HOME" "$TTY_FILE" "$REPO_ROOT/src/core" "$1" 2>/dev/null
    fi
}

# Waits (bounded, in tenths of a second) until a command succeeds.
_until() {
    local tenths="$1" i=0
    shift
    until "$@"; do
        (( i++ >= tenths )) && return 1
        sleep 0.1
    done
}
_gone() { ! kill -0 "$1" 2>/dev/null; }
# A pattern absent from a file or text. A function, because Bats does not fail a test on a negated
# command (`! grep`) that is not its last line.
_absent() { ! grep -q -- "$1" "${2:-/dev/stdin}"; }
_rendered() { [[ -f "$RUNTIME_DIR/renders" ]] && grep -q -- "$1" "$RUNTIME_DIR/renders"; }
# The TTY's timers list, its state row ("state time pid"), and a row time set by hand.
_list() { printf '%s' "$TAVS_TMP_DIR/timers.${TTY_FILE//\//_}"; }
_row() { awk -v t="${TTY_FILE//\//_}" '$1 == t { print $2, $4, $5 }' "$TAVS_TMP_DIR/state" | tail -1; }
_row_time() {
    awk -v t="${TTY_FILE//\//_}" -v ms="$1" '$1 == t { $4 = ms } { print }' "$TAVS_TMP_DIR/state" > "$TEST_HOME/state.new"
    mv "$TEST_HOME/state.new" "$TAVS_TMP_DIR/state"
}
# A list line for a running process: its pid and its start time, as _tavs_timer_register writes it.
_entry() { printf '%s %s\n' "$1" "$(ps -o lstart= -p "$1" | sed 's/^ *//; s/ *$//')"; }

# Runs a hook as Claude Code does: the Claude adapter (its argument filter, then core trigger.sh)
# with the hook's JSON on stdin.
_trigger() {
    TTY_FILE="${TTY_FILE:-$(mktemp "$TEST_HOME/tty.XXXXXX")}"
    printf '{"session_id":"%s","hook_event_name":"PermissionRequest"}' "$SESSION" | \
        HOME="$TEST_HOME" CFFIXED_USER_HOME="$TEST_HOME" ZDOTDIR="$TEST_HOME" TTY_DEVICE="$TTY_FILE" \
        /bin/bash "$REPO_ROOT/src/agents/claude/trigger.sh" "$@" 2>/dev/null
}

# A user.conf with a title format that shows {CHECKPOINT}.
_checkpoint_title_conf() {
    printf '%s\n' 'TAVS_TITLE_MODE="full"' 'TAVS_TITLE_PRESET="none"' \
        'TAVS_TITLE_FORMAT="{FACE} {CACHE} {CHECKPOINT} {BASE}"' 'TAVS_IDENTITY_MODE="off"' > "$TEST_HOME/.tavs/user.conf"
}

@test "after the idle stages a warm cache keeps the worker on: red, then cold with ❄️, then it ends" {
    _signal 3
    _run idle
    _until 150 _gone "$_WORKER_PID"
    _colors
    local renders
    renders=$(cat "$RUNTIME_DIR/renders")
    echo "$renders"
    grep -q "^$red|.*🪫1m" <<< "$renders"
    grep -q '^reset|.*❄️' <<< "$renders"
    _absent 'forced-reset' <<< "$renders"
    [[ "$(grep -n '🪫1m' <<< "$renders" | head -1 | cut -d: -f1)" -lt "$(grep -n '❄️' <<< "$renders" | head -1 | cut -d: -f1)" ]]
}

@test "the red stage paints the cache's red; under a permission prompt only red paints and cold returns its colour" {
    _signal 900
    _run permission
    local pid
    pid=$(_timer_pid)
    [[ -n "$pid" ]] && kill -0 "$pid"
    _until 50 _rendered '🪫15m'
    _colors
    grep '🪫15m' "$RUNTIME_DIR/renders" | grep -q '^|'
    _run kill
    _until 30 _gone "$pid"

    rm -f "$RUNTIME_DIR/renders"
    _signal 2
    _run permission
    pid=$(_timer_pid)
    _until 100 _gone "$pid"
    cat "$RUNTIME_DIR/renders"
    grep -q "^$red|.*🪫1m" "$RUNTIME_DIR/renders"
    grep -q "^$permission|.*❄️" "$RUNTIME_DIR/renders"
}

@test "a later hook ends the worker, and a render refused as stale ends it too" {
    _signal 1200
    _run reset
    local pid
    pid=$(_timer_pid)
    [[ -n "$pid" ]] && kill -0 "$pid"
    _run kill
    _until 30 _gone "$pid"

    touch "$RUNTIME_DIR/fixture-stale"
    _signal 1200
    _run reset
    pid=$(_timer_pid)
    [[ -n "$pid" ]]
    _until 30 _gone "$pid"
}

@test "no worker starts for a cold cache or without a signal file" {
    _signal 0
    _run permission
    [ -z "$(_timer_pid)" ]
    rm -f "$TAVS_CACHE_SIGNAL_DIR/$SESSION.env"
    _run reset
    [ -z "$(_timer_pid)" ]
    # A turn's timer needs the file too: a session without claude-statusband gets none (P.11)
    _checkpoint_title_conf
    _trigger processing
    [ -z "$(_timer_pid)" ]
}

@test "the worker ends at cold even while every render fails (review 10b)" {
    touch "$RUNTIME_DIR/fixture-fail"
    _signal 2
    _run reset
    local pid
    pid=$(_timer_pid)
    [[ -n "$pid" ]] && kill -0 "$pid"
    _until 120 _gone "$pid"
}

@test "a failed render is followed by the base background once the tint no longer applies (review 10b)" {
    # The red render fails and, at that moment, rest=1 arrives: the tint no longer applies.
    _signal 120 200000 0 "" 1
    mv "$TAVS_CACHE_SIGNAL_DIR/$SESSION.env" "$TEST_HOME/rest.env"
    printf '%s' "$TEST_HOME/rest.env" > "$RUNTIME_DIR/fixture-fail-once"
    _signal 120
    _run reset
    local pid
    pid=$(_timer_pid)
    _colors
    _until 50 grep -q "^$red|" "$RUNTIME_DIR/attempts"
    _until 50 _rendered '^reset|'
    _run kill
    _until 30 _gone "$pid"
}

@test "during the idle fade {CACHE} follows the minutes, and a cache cold at the fade's end shows ❄️ (review 10b)" {
    _signal 62
    FIXTURE_STAGE=5 _run idle
    _until 60 _rendered '^|.*🪫1m'
    _run kill

    rm -f "$RUNTIME_DIR/renders"
    _signal 0
    FIXTURE_STAGE=1 _run idle
    _until 150 _gone "$_WORKER_PID"
    cat "$RUNTIME_DIR/renders"
    grep -q '❄️' "$RUNTIME_DIR/renders"
    _absent 'forced-reset' "$RUNTIME_DIR/renders"
}

@test "with ENABLE_PERMISSION=false the permission prompt gets no tint (review 10b)" {
    _signal 120
    FIXTURE_PERMISSION=false _run permission
    local pid
    pid=$(_timer_pid)
    _until 50 _rendered '🪫2m'
    _colors
    _absent "^$red|" "$RUNTIME_DIR/renders"
    _run kill
    _until 30 _gone "$pid"
}

@test "a locked title is left alone by the worker (review 10b)" {
    _run lock
    _signal 120
    _run reset
    local pid
    pid=$(_timer_pid)
    _colors
    _until 50 _rendered "^$red|"
    sleep 1.5
    _absent '🪫' "$RUNTIME_DIR/renders"
    _run kill
    _until 30 _gone "$pid"
}

@test "a hook already stale when the cache would start starts no worker (review 10b)" {
    touch "$RUNTIME_DIR/fixture-stale"
    _signal 1200
    _run permission-pending
    [ -z "$(_timer_pid)" ]
}

@test "a waiting checkpoint replaces the idle fade with its tint and 🔖, and stays after the cache is cold" {
    _run kill
    _checkpoint_colors
    _signal 3 200000 0 "" 1 waiting
    FIXTURE_STAGE=30 _run idle
    _until 80 _rendered "^$waiting|.*🔖"
    _until 80 _rendered '❄️ 🔖'
    sleep 1.5
    kill -0 "$_WORKER_PID"
    cat "$RUNTIME_DIR/renders"
    _absent '^reset|' "$RUNTIME_DIR/renders"
    _absent 'forced-reset' "$RUNTIME_DIR/renders"
    _run kill
    _until 30 _gone "$_WORKER_PID"
}

@test "when the situation ends the base background returns, and a cold cache then ends the worker" {
    _signal 0 200000 0 "" 1 waiting
    _run reset
    local pid
    pid=$(_timer_pid)
    [[ -n "$pid" ]] && kill -0 "$pid"
    _checkpoint_colors
    _until 50 _rendered "^$waiting|"
    _signal 0 200000 0 "" 0 ""
    _until 50 _rendered '^reset|'
    _until 50 _gone "$pid"
}

@test "questions and auto paint their own colours and icons; final paints none and titles its icon" {
    local pid
    _signal 1200 200000 0 "" 1 questions
    _run reset
    pid=$(_timer_pid)
    _checkpoint_colors
    _until 50 _rendered "^$questions|.*❔"
    _run kill
    _until 30 _gone "$pid"

    rm -f "$RUNTIME_DIR/renders"
    _signal 1200 200000 0 "" 0 auto
    _run reset
    pid=$(_timer_pid)
    _until 50 _rendered "^$auto|.*⏩"
    _run kill
    _until 30 _gone "$pid"

    rm -f "$RUNTIME_DIR/renders"
    _signal 1200 200000 0 "" 1 final
    FIXTURE_STAGE=1 _run idle
    _until 80 _rendered '🏁'
    sleep 2.5
    cat "$RUNTIME_DIR/renders"
    _absent "^$waiting|" "$RUNTIME_DIR/renders"
    _absent "^$questions|" "$RUNTIME_DIR/renders"
    _absent "^$auto|" "$RUNTIME_DIR/renders"
    _run kill
    _until 30 _gone "$_WORKER_PID"
}

@test "under a permission prompt no checkpoint tint and no cache stage paint" {
    _signal 120 200000 0 "" 1 waiting
    _run permission
    local pid
    pid=$(_timer_pid)
    _checkpoint_colors
    _until 50 _rendered '🪫2m'
    sleep 1.2
    _absent "^$waiting|" "$RUNTIME_DIR/renders"
    _absent "^$red|" "$RUNTIME_DIR/renders"
    _run kill
    _until 30 _gone "$pid"
}

@test "at the runtime cap a painted situation stays painted until the person acts" {
    _signal 1200 200000 0 "" 1 waiting
    TAVS_CACHE_MAX_RUNTIME=2 _run reset
    local pid
    pid=$(_timer_pid)
    _checkpoint_colors
    _until 50 _rendered "^$waiting|"
    _until 60 _gone "$pid"
    cat "$RUNTIME_DIR/renders"
    _absent '^reset|' "$RUNTIME_DIR/renders"
}

@test "a question dialog paints its own colour with the dialog's icon; the notification after it keeps them" {
    _checkpoint_title_conf
    _run kill
    _checkpoint_colors
    [[ -n "$question" && "$question" != "$permission" ]]
    _trigger permission question
    _until 20 _rendered "^$question|.*💬"
    rm -f "$RUNTIME_DIR/renders"
    _trigger permission notify
    _until 20 _rendered "^$question|.*💬"
    rm -f "$RUNTIME_DIR/renders"
    _trigger permission
    _until 20 _rendered "^$permission|"
    _absent '💬' "$RUNTIME_DIR/renders"
    rm -f "$RUNTIME_DIR/renders"
    _trigger permission notify
    _until 20 _rendered "^$permission|"
}

@test "the hooks send a question dialog to permission's question variant and every other prompt to permission" {
    local file
    for file in hooks/hooks.json src/agents/claude/hooks.json; do
        python3 - "$REPO_ROOT/$file" <<'PY'
import json, re, sys
hooks = json.load(open(sys.argv[1]))["hooks"]
# Claude Code's rule: only letters, digits, _, -, spaces, "," and "|" match names exactly; any other
# character makes the matcher an unanchored JavaScript regular expression ("*" or empty: everything).
def routes(event, name):
    out = []
    for entry in hooks[event]:
        m = entry.get("matcher", "")
        if m in ("", "*"):
            hit = True
        elif re.fullmatch(r"[A-Za-z0-9_\- ,|]+", m):
            hit = name in [part.strip() for part in re.split(r"[|,]", m)]
        else:
            hit = re.search(m, name) is not None
        if hit:
            out += [h["command"].split("trigger.sh ", 1)[1] for h in entry["hooks"]]
    return out
for name, want in (("AskUserQuestion", ["permission question batch"]), ("Bash", ["permission batch"]), ("Edit", ["permission batch"])):
    got = routes("PermissionRequest", name)
    assert got == want, (sys.argv[1], name, got)
assert routes("Notification", "permission_prompt") == ["permission notify"], routes("Notification", "permission_prompt")
# Claude Code's own internal agents stop with an empty agent type; only real subagents may count
assert routes("SubagentStop", "Explore") == ["subagent-stop"] and routes("SubagentStop", "") == []
assert routes("Stop", "") == ["complete"]
PY
    done
}

@test "a running turn's titles show no checkpoint icon; the question dialog shows its own" {
    _checkpoint_title_conf
    _run kill
    _checkpoint_colors
    _signal 1200 200000 0 "" 1 waiting
    _trigger processing new-prompt
    _until 20 _rendered '^.*|'
    _absent '🔖' "$RUNTIME_DIR/renders"
    _trigger permission
    _absent '🔖' "$RUNTIME_DIR/renders"
    rm -f "$RUNTIME_DIR/renders"
    _trigger permission question
    _until 20 _rendered "^$question|.*💬"
    _absent '🔖' "$RUNTIME_DIR/renders"
    _run kill
}

@test "an open dialog with a warm cache keeps its colour and 💬: red near cold, its colour again at cold" {
    _checkpoint_title_conf
    _run kill
    _checkpoint_colors
    _signal 3
    _trigger permission question
    local pid
    pid=$(_timer_pid)
    [[ -n "$pid" ]] && kill -0 "$pid"
    _until 50 _rendered "^$red|.*💬"
    _until 80 _rendered "^$question|.*❄️ 💬"
    _until 50 _gone "$pid"
    cat "$RUNTIME_DIR/renders"
}

@test "the idle notification at a waiting checkpoint keeps the checkpoint's tint, with no idle colour between" {
    _checkpoint_title_conf
    _run kill
    _checkpoint_colors
    _signal 1200 200000 0 "" 1 waiting
    _trigger idle
    local pid
    pid=$(_timer_pid)
    _until 50 _rendered "^$waiting|"
    cat "$RUNTIME_DIR/renders"
    [ -z "$(grep -v "^$waiting|" "$RUNTIME_DIR/renders" | grep -v '^|')" ]
    _run kill
    [[ -z "$pid" ]] || _until 30 _gone "$pid"
}

@test "with the checkpoint tint off the worker still follows the situation's icon past cold, with no tint" {
    _signal 0 200000 0 "" 1 questions
    ENABLE_CHECKPOINT_TINT=false _run reset
    local pid
    pid=$(_timer_pid)
    [[ -n "$pid" ]] && kill -0 "$pid"
    _checkpoint_colors
    _until 50 _rendered '❔'
    _signal 0 200000 0 "" 1 waiting
    _until 50 _rendered '🔖'
    _absent "^$questions|" "$RUNTIME_DIR/renders"
    _absent "^$waiting|" "$RUNTIME_DIR/renders"
    _run kill
    _until 30 _gone "$pid"
}

@test "a processing hook keeps {CACHE} current through a long turn: the title follows the minutes, the background stays (P.11)" {
    _checkpoint_title_conf
    _signal 62
    TAVS_CACHE_TICK=1 _trigger processing
    local pid
    pid=$(_timer_pid)
    [[ -n "$pid" ]]
    kill -0 "$pid"
    _until 60 _rendered '🪫1m'
    cat "$RUNTIME_DIR/renders"
    grep '🪫1m' "$RUNTIME_DIR/renders" | grep -q '^|'
    _run kill
    _until 30 _gone "$pid"
}

@test "every hook of a turn restarts the timer rather than ending it: processing, subagents, compacting, a tool error (P.11)" {
    _checkpoint_title_conf
    _signal 1200
    local state pid last=""
    for state in processing subagent-start subagent-stop compacting tool_error; do
        _trigger "$state"
        pid=$(_timer_pid)
        [[ -n "$pid" ]] || { echo "no timer after $state"; return 1; }
        kill -0 "$pid" || { echo "the timer after $state is not running"; return 1; }
        [[ "$pid" != "$last" ]] || { echo "$state kept the old timer"; return 1; }
        [[ -z "$last" ]] || _until 30 _gone "$last" || { echo "$state left the timer before it running"; return 1; }
        last="$pid"
    done
    _run kill
    _until 30 _gone "$last"
}

@test "a hook the grace period refuses restarts the timer for the state that holds, with its time; a stale one ends nothing (P.11, review 12b)" {
    _checkpoint_title_conf
    _signal 1200
    _trigger processing
    local pid next future
    pid=$(_timer_pid)
    [[ -n "$pid" ]]
    # A row time ahead of now: every lower state is refused for certain
    future=$(( $(date +%s) * 1000 + 600000 ))
    _row_time "$future"
    # A refused hook that a newer one superseded already ends nothing and writes nothing
    touch "$RUNTIME_DIR/fixture-stale"
    _trigger subagent-start
    sleep 0.5
    kill -0 "$pid"
    [ "$(_row)" = "processing $future $pid" ]
    rm -f "$RUNTIME_DIR/fixture-stale"
    _trigger subagent-start
    next=$(_timer_pid)
    [[ -n "$next" && "$next" != "$pid" ]]
    kill -0 "$next"
    [ "$(_row)" = "processing $future $next" ]
    _until 30 _gone "$pid"
    _run kill
    _until 30 _gone "$next"
}

@test "a hook that is stale already ends no timer and starts none; the next current hook ends it (review 12b)" {
    _checkpoint_title_conf
    _signal 1200
    _trigger processing
    local pid next
    pid=$(_timer_pid)
    [[ -n "$pid" ]]
    touch "$RUNTIME_DIR/fixture-stale"
    _trigger processing
    sleep 0.5
    kill -0 "$pid"
    [ "$(wc -l < "$(_list)" | tr -d ' ')" = 1 ]
    rm -f "$RUNTIME_DIR/fixture-stale"
    _trigger processing
    next=$(_timer_pid)
    [[ -n "$next" && "$next" != "$pid" ]]
    _until 30 _gone "$pid"
    _run kill
    _until 30 _gone "$next"
}

@test "a timer listed while a hook's render is checked stays running and listed (review 12b)" {
    _checkpoint_title_conf
    _signal 1200
    TTY_FILE=$(mktemp "$TEST_HOME/tty.XXXXXX")
    sleep 60 3>&- &
    local other=$! pid
    _entry "$other" > "$RUNTIME_DIR/fixture-register"
    _trigger processing
    pid=$(_timer_pid)
    sleep 0.5
    kill -0 "$other"
    grep -q "^$other " "$(_list)"
    kill "$other"
    _run kill
    _until 30 _gone "$pid"
}

@test "a listed process is ended only when its start time matches and the list is private (review 12b)" {
    _checkpoint_title_conf
    _signal 1200
    TTY_FILE=$(mktemp "$TEST_HOME/tty.XXXXXX")
    local other pid
    # The system gave a listed timer's pid to another process (the row names it too)
    sleep 60 3>&- &
    other=$!
    printf '%s %s\n' "$other" "Thu Jan  1 00:00:00 2026" > "$(_list)"
    printf '%s processing 30 0 %s\n' "${TTY_FILE//\//_}" "$other" > "$TAVS_TMP_DIR/state"
    _trigger processing
    sleep 0.5
    kill -0 "$other"
    # A list another user could write names a process to end, with its start time
    { _entry "$other"; grep -v "^$other " "$(_list)"; } > "$TEST_HOME/list.new"
    mv "$TEST_HOME/list.new" "$(_list)"
    chmod 666 "$(_list)"
    _trigger processing
    sleep 0.5
    kill -0 "$other"
    # The same list made private: every timer it names is one this hook supersedes
    chmod 600 "$(_list)"
    _trigger processing
    _until 30 _gone "$other"
    pid=$(_timer_pid)
    [ "$(awk '{ print $1 }' "$(_list)")" = "$pid" ]
    _run kill
    _until 30 _gone "$pid"
}

@test "a turn's timer whose render failed still never paints a background (review 12b)" {
    _checkpoint_title_conf
    _signal 1200
    TAVS_CACHE_TICK=1 _trigger processing
    local pid
    pid=$(_timer_pid)
    [[ -n "$pid" ]]
    rm -f "$RUNTIME_DIR/renders"
    touch "$RUNTIME_DIR/fixture-fail-once"
    _signal 900
    _until 40 _rendered '🪫15m'
    sleep 1.5
    cat "$RUNTIME_DIR/renders"
    _absent '^reset|' "$RUNTIME_DIR/renders"
    _run kill
    _until 30 _gone "$pid"
}

@test "a turn's timer repaints its title at its first tick when the hook's own render failed (review 12b)" {
    _checkpoint_title_conf
    _signal 1200
    touch "$RUNTIME_DIR/fixture-fail-once"
    TAVS_CACHE_TICK=1 _trigger processing
    local pid
    pid=$(_timer_pid)
    [[ -n "$pid" ]]
    _until 30 _rendered '🪫20m'
    _run kill
    _until 30 _gone "$pid"
}

@test "in skip-processing mode a tool error starts no timer, as processing starts none (review 12b)" {
    printf '%s\n' 'TAVS_TITLE_MODE="skip-processing"' 'TAVS_TITLE_PRESET="none"' \
        'TAVS_TITLE_FORMAT="{FACE} {CACHE} {BASE}"' 'TAVS_IDENTITY_MODE="off"' > "$TEST_HOME/.tavs/user.conf"
    _signal 1200
    _trigger tool_error
    [ -z "$(_timer_pid)" ]
}

@test "a subagent's stop while others run keeps the row's state and time: an open dialog's clock goes on (review 12b)" {
    _checkpoint_title_conf
    _signal 1200
    _trigger subagent-start
    _trigger subagent-start
    _trigger permission
    local pid row next
    pid=$(_timer_pid)
    row=$(_row)
    [[ -n "$pid" && "$row" == "permission "* ]]
    _trigger subagent-stop
    next=$(_timer_pid)
    [[ -n "$next" && "$next" != "$pid" ]]
    [ "$(_row)" = "${row% *} $next" ]
    _until 30 _gone "$pid"
    # Under a turn's row the timer follows the subagent title the hook painted, with the row's time
    # (the row's time set back first: no grace period refuses the lower subagent state)
    _row_time 1
    _trigger subagent-start
    _trigger processing
    row=$(_row)
    pid=$(_timer_pid)
    [[ "$row" == "processing "* ]]
    _trigger subagent-stop
    next=$(_timer_pid)
    [[ -n "$next" && "$next" != "$pid" ]]
    row=${row#processing }
    [ "$(_row)" = "subagent ${row% *} $next" ]
    _run kill
    _until 30 _gone "$next"
}

@test "a SubagentStop while no turn runs (the session recap, a mod's fork) leaves the state, its time and its timer" {
    _checkpoint_title_conf
    _signal 1200 200000 0 '' 1 waiting
    _trigger reset
    local pid row
    pid=$(_timer_pid)
    row=$(_row)
    [[ -n "$pid" && "$row" == "reset "* ]]
    _until 30 _rendered '🔖'
    _trigger subagent-stop
    [ "$(_row)" = "$row" ]
    kill -0 "$pid"
    # An open question dialog keeps its state too
    _trigger permission question
    row=$(_row)
    [[ "$row" == "question "* ]]
    _trigger subagent-stop
    [ "$(_row)" = "$row" ]
    _run kill
}

@test "a turn that ends without a Stop (Esc, an API error) leaves the working state, also right after a tool" {
    local file event command
    for file in hooks/hooks.json src/agents/claude/hooks.json; do
        for event in "Interrupt interrupted" "StopFailure failed"; do
            command=$(jq -r --arg e "${event% *}" '.hooks[$e][0].hooks[0].command // empty' "$REPO_ROOT/$file")
            [[ "${command##*trigger.sh }" == "complete ${event#* }" ]] || { echo "$file: $event runs '$command'"; return 1; }
        done
    done
    _checkpoint_title_conf
    _trigger processing
    # The grace period protects a working state for 0.4 s; a time ahead of now keeps it inside
    _row_time "$(( ($(date +%s) + 60) * 1000 ))"
    _trigger complete interrupted
    _until 30 _rendered '🟩 🟩'
    _until 30 eval '[[ "$(_row)" == "complete "* ]]'
    _run kill
}
@test "a folder right below the home folder shows as ~/name, without a backslash (bash 3.2)" {
    _checkpoint_title_conf
    # The home folder without the double slash mktemp leaves, as $PWD spells it
    TEST_HOME=$(cd "$TEST_HOME" && pwd)
    mkdir -p "$TEST_HOME/.dotfolder"
    cd "$TEST_HOME/.dotfolder"
    _trigger processing new-prompt
    _until 20 _rendered ' ~/.dotfolder$'
    _run kill
}

@test "a timer listed before a hook whose render failed keeps running: an unchecked hook ends nothing (review 12b, delta I1)" {
    _checkpoint_title_conf
    _signal 1200
    _trigger processing
    local pid next
    pid=$(_timer_pid)
    [[ -n "$pid" ]]
    touch "$RUNTIME_DIR/fixture-fail"
    _trigger processing
    sleep 0.5
    kill -0 "$pid"
    next=$(_timer_pid)
    [[ -n "$next" && "$next" != "$pid" ]]
    rm -f "$RUNTIME_DIR/fixture-fail"
    _run kill
    _until 30 _gone "$pid"
    _until 30 _gone "$next"
}

@test "a timer started under umask 002 is still ended by the next hook: the list is written private (review 12b, delta I2)" {
    _checkpoint_title_conf
    _signal 1200
    local pid next
    umask 002
    _trigger processing
    pid=$(_timer_pid)
    [[ -n "$pid" ]]
    _trigger processing
    next=$(_timer_pid)
    umask 022
    _until 30 _gone "$pid"
    _run kill
    _until 30 _gone "$next"
}

@test "an idle fade past its stages writes the state row once, not over a newer hook's row (review 12b, delta M2)" {
    FIXTURE_STAGE=1 _run idle
    _until 50 eval '[[ "$(_row)" == "reset "* ]]'
    local tty_safe="${TTY_FILE//\//_}"
    printf '%s processing 30 1 \n' "$tty_safe" > "$TAVS_TMP_DIR/state"
    sleep 1
    [[ "$(_row)" == "processing "* ]]
    _run kill
    _until 30 _gone "$_WORKER_PID"
}

@test "after a jump of the clock, as at a wake from sleep, the next tick repaints the minutes (P.11)" {
    _checkpoint_title_conf
    mkdir -p "$TEST_HOME/bin"
    printf '%s\n' '#!/bin/bash' 'if [[ "$1" == "+%s" && -f "$FAKE_NOW_FILE" ]]; then cat "$FAKE_NOW_FILE"; else exec /bin/date "$@"; fi' \
        > "$TEST_HOME/bin/date"
    chmod +x "$TEST_HOME/bin/date"
    local now pid
    now=$(date +%s)
    printf '%s\n' "$now" > "$TEST_HOME/now"
    _signal 1500
    PATH="$TEST_HOME/bin:$PATH" FAKE_NOW_FILE="$TEST_HOME/now" TAVS_CACHE_TICK=1 _trigger processing
    pid=$(_timer_pid)
    [[ -n "$pid" ]]
    _until 30 _rendered '🔋25m'
    printf '%s\n' "$(( now + 900 ))" > "$TEST_HOME/now"
    _until 40 _rendered '🪫10m'
    _run kill
    _until 30 _gone "$pid"
}

@test "from a prompt on the title never shows the minutes from before it, and takes the next signal file within a tick (P.11)" {
    _checkpoint_title_conf
    _signal 600
    TAVS_CACHE_TICK=1 _trigger processing new-prompt
    local pid
    pid=$(_timer_pid)
    [[ -n "$pid" ]]
    _until 30 _rendered '🔋60m'
    # Rewritten before the request's reply (another field changed), still with the old expiry
    awk '{ sub(/^rest=0$/, "rest=1"); print }' "$TAVS_CACHE_SIGNAL_DIR/$SESSION.env" > "$TEST_HOME/rest.env"
    mv "$TEST_HOME/rest.env" "$TAVS_CACHE_SIGNAL_DIR/$SESSION.env"
    sleep 2.5
    _signal 3700
    _until 40 _rendered '🔋62m'
    cat "$RUNTIME_DIR/renders"
    _absent '🪫10m' "$RUNTIME_DIR/renders"
    _run kill
    _until 30 _gone "$pid"
}

@test "the session's end ends its timer and every orphan, and its title shows no {CACHE} (P.11, R13, R26)" {
    _checkpoint_title_conf
    _signal 1200
    _trigger processing
    local pid orphan
    pid=$(_timer_pid)
    _run orphan
    orphan=$(cat "$RUNTIME_DIR/orphan")
    [[ -n "$pid" ]]
    [[ -n "$orphan" ]]
    [[ "$orphan" != "$pid" ]]
    kill -0 "$pid"
    kill -0 "$orphan"
    rm -f "$RUNTIME_DIR/renders"
    _trigger reset session-end
    _until 30 _gone "$pid"
    _until 30 _gone "$orphan"
    cat "$RUNTIME_DIR/renders"
    _rendered '^reset|'
    _absent '🔋' "$RUNTIME_DIR/renders"
    _absent '🪫' "$RUNTIME_DIR/renders"
}

@test "a vanished signal clears its tokens from the title as well as the tint, trying again after a failure (R26, review 12b)" {
    _signal 120
    _run reset
    local pid
    pid=$(_timer_pid)
    [[ -n "$pid" ]]
    _colors
    _until 50 _rendered "^$red|.*🪫2m"
    # Its first clearing render fails: the worker tries again (review 12b)
    touch "$RUNTIME_DIR/fixture-fail-once"
    rm -f "$TAVS_CACHE_SIGNAL_DIR/$SESSION.env"
    _until 50 _gone "$pid"
    cat "$RUNTIME_DIR/renders"
    tail -1 "$RUNTIME_DIR/renders" | grep -q '^reset|.'
    tail -1 "$RUNTIME_DIR/renders" | _absent '🪫'
}

@test "an idle worker whose TTY stops being writable ends rather than looping past its timeout (P.11)" {
    FIXTURE_STAGE=30 _run idle
    sleep 0.5
    kill -0 "$_WORKER_PID"
    rm -f "$TTY_FILE"
    _until 30 _gone "$_WORKER_PID"
}
