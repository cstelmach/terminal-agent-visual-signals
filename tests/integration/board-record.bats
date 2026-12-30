#!/usr/bin/env bats
# The record of a terminal (aligned titles, SPEC 4.3): what the real hooks write, against the samples in
# tests/fixtures/board-records that the menu bar app tests against too.

load hook_harness

OTHER=0a1b2c3d-0000-4000-8000-000000000002
SUB='"agent_type":"Explore","agent_id":"a1"'

setup() {
    harness_setup
    harness_terminal
    # The record does not depend on the title's settings: the ones here show neither the eyes nor a title
    _conf mirror 'TAVS_TITLE_MODE="off"'
    export GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.org GIT_COMMITTER_NAME=t \
        GIT_COMMITTER_EMAIL=t@example.org
    BOARD="$TEST_HOME/.cache/tavs/board" RECORD="$TEST_HOME/.cache/tavs/board/${TTY_FILE##*/}.env"
}
teardown() { harness_teardown; }

_value() { sed -n "s/^$2=//p" "$1"; }
_says() { [[ "$(_value "$RECORD" "$1")" == "$2" ]] || { echo "$1 is '$(_value "$RECORD" "$1")', wanted '$2'"; cat "$RECORD"; return 1; }; }

# _session <sample>: a session of its own with the folder, name, cache and usage of the sample, and its first prompt. A sample
# with a progress is one of a spec, which gives it the name
_session() {
    local file="$REPO_ROOT/tests/fixtures/board-records/valid/ttys$1.env" project name cache tokens left=0 keep=0 tree
    SESSION="0a1b2c3d-0000-4000-8000-000000000$1"
    project=$(_value "$file" project) name=$(_value "$file" name) cache=$(_value "$file" cache) tokens=$(_value "$file" usage)
    export FIXTURE_CWD="$TEST_HOME/$project"
    [[ -d "$FIXTURE_CWD/.git" ]] || { git init -q "$FIXTURE_CWD"; git -C "$FIXTURE_CWD" commit -q --allow-empty -m start; }
    tree=$(_value "$file" worktree) PROGRESS=$(_value "$file" progress) SPEC=""
    [[ -z "$PROGRESS" ]] || SPEC="$name"
    if [[ -n "$tree" ]]; then
        git -C "$FIXTURE_CWD" worktree add -q "$TEST_HOME/worktrees/$tree"
        FIXTURE_CWD="$TEST_HOME/worktrees/$tree"
    fi
    case "$cache" in
        *m) left="${cache//[!0-9]/}"; left=$(( left * 60 - 8 )) ;;
        🍵*) left=1200 keep=1 ;;
    esac
    SIGNAL="$left ${tokens//[!0-9]/}000 $keep $cache"
    [[ "${2:-}" == new ]] || _fire UserPromptSubmit "\"session_title\":\"${name:+$project · $name}\""
}
# _status [checkpoint]: the status line writes the session's signal file, after the last hook
_status() {
    local left tokens keep text
    read -r left tokens keep text <<< "$SIGNAL"
    _signal "$left" "${1:-}" "$(( ($(date +%s) + 2) * 1000 ))" "$SPEC" "${PROGRESS//[][]/}"
    sed -i '' "s/^tokens=.*/tokens=$tokens/; s/^keep=.*/keep=$keep/; s|^keep_text=.*|keep_text=$text|" "$TAVS_CACHE_SIGNAL_DIR/$SESSION.env"
}
# _equals <sample>: every key in the sample's order; those of this run (terminal, process, session, times) by their form. Only
# the sample of a spec has a progress: the others are as older records
_equals() {
    local file="$REPO_ROOT/tests/fixtures/board-records/valid/ttys$1.env" rest='s/^state=(complete|idle|reset)$/state=resting/'
    local same='s/^(at|written|since|pid|started)=[0-9]+$/\1=N/; s/^session=.+/session=S/; s|^tty=/dev/ttys[0-9]+$|tty=T|; s|^cwd=.*/|cwd=|'
    diff <(sed -E "$same; $rest" "$file") <(sed -E "$same; $rest; /^progress=\$/d" "$RECORD") || { echo "sample $1 differs (its line first)"; return 1; }
    [[ "$(_value "$RECORD" tty)" == "$TTY_FILE" && "$(_value "$RECORD" pid)" == 4242 ]]
}

@test "the records of a scripted day equal the shared samples" {
    _session 114 new
    _fire SessionStart '"source":"startup"'
    _equals 114; _says state reset; _says session "$SESSION"
    _session 107; _status; _fire PostToolUse '"tool_name":"Read"'
    _equals 107
    _session 117; _status; _fire PostToolUse '"tool_name":"Read"'
    _equals 117
    _session 108; _status; _fire PreCompact '"trigger":"auto"'
    _equals 108
    _session 109; _status; _fire PostToolUseFailure '"tool_name":"Bash"'
    _equals 109
    _session 110; _status; _fire SubagentStart '"agent_type":"Explore","agent_id":"a0"'; _fire SubagentStart "$SUB"
    _equals 110
    _session 102; _status; _fire PermissionRequest '"tool_name":"Bash"'
    _equals 102
    _session 101; _status; _fire PermissionRequest '"tool_name":"AskUserQuestion"'
    _equals 101
    _session 103; _status; _fire StopFailure
    _equals 103
    _session 116; _status; _fire Stop '"background_tasks":[{"type":"workflow"}]'
    _equals 116
    _session 112; _status; _fire Stop '"background_tasks":[]'
    _equals 112; _says state complete
    _session 113; _fire Stop '"background_tasks":[]'; _status; _fire Notification '"notification_type":"idle_prompt"'
    _equals 113
}

@test "a checkpoint's records equal the shared samples" {
    local pair
    for pair in 104:waiting 105:questions 106:auto 111:final; do
        _session "${pair%%:*}"
        _fire Stop '"background_tasks":[]'
        _status "${pair##*:}"
        _fire Notification '"notification_type":"idle_prompt"'
        _equals "${pair%%:*}"
    done
}

@test "an agent without a session id has a record too, and its end removes it" {
    mkdir -p "$TEST_HOME/notes"
    _gemini() {
        (cd "$TEST_HOME/notes" && HOME="$TEST_HOME" CFFIXED_USER_HOME="$TEST_HOME" ZDOTDIR="$TEST_HOME" TTY_DEVICE="$TTY_FILE" \
            /bin/bash "$REPO_ROOT/src/agents/gemini/trigger.sh" "$@" </dev/null 3>&- 2>> "$TEST_HOME/stderr")
    }
    _gemini processing new-prompt
    _gemini complete
    _equals 115
    _gemini reset session-end
    [ ! -e "$RECORD" ]
}

@test "the older of two hooks finishes last and leaves the newer state; a stale hook writes nothing" {
    local now=$(( $(date +%s) * 1000 ))
    FIXTURE_MS=$now _fire UserPromptSubmit
    FIXTURE_MS=$(( now + 900 )) _fire Stop '"background_tasks":[]'
    FIXTURE_MS=$(( now + 500 )) _fire PreCompact '"trigger":"auto"'
    _says state complete; _says at "$(( now + 900 ))"
    # Also when the newer one had nothing to change
    FIXTURE_MS=$(( now + 1300 )) _fire Stop '"background_tasks":[]'
    FIXTURE_MS=$(( now + 1200 )) _fire PreCompact '"trigger":"auto"'
    _says state complete; _says at "$(( now + 1300 ))"
    touch "$RUNTIME_DIR/fixture-stale"
    FIXTURE_MS=$(( now + 1500 )) _fire UserPromptSubmit
    _says state complete
}

@test "a subagent's start or stop during a dialog changes only the count: the answer before it still counts" {
    local now=$(( $(date +%s) * 1000 ))
    FIXTURE_MS=$now _fire UserPromptSubmit
    FIXTURE_MS=$(( now + 100 )) _fire PermissionRequest '"tool_name":"AskUserQuestion"'
    FIXTURE_MS=$(( now + 500 )) _fire SubagentStart "$SUB"
    _says state question; _says agents 1; _says at "$(( now + 100 ))"
    FIXTURE_MS=$(( now + 400 )) _fire PostToolUse '"tool_name":"AskUserQuestion"'
    _says state processing; _says agents 1
}

@test "a session that starts with a prompt had one, also when the prompt's hook is the older of the two" {
    local now=$(( $(date +%s) * 1000 ))
    FIXTURE_MS=$(( now + 100 )) _fire SessionStart '"source":"startup"'
    FIXTURE_MS=$(( now + 50 )) _fire UserPromptSubmit
    FIXTURE_MS=$(( now + 200 )) _fire SubagentStart "$SUB"
    _says prompted 1
}

@test "a turn that ends right after its last hook is finished: the grace period does not refuse it" {
    _fire UserPromptSubmit
    FIXTURE_FRESH=1 _fire Stop '"background_tasks":[]'
    _says state complete
}

@test "clear in both orders, a branch and a session in two terminals leave one right record per terminal" {
    local now=$(( $(date +%s) * 1000 )) first="$TTY_FILE"
    FIXTURE_MS=$now _fire SessionStart '"source":"startup"'
    # The end first
    FIXTURE_MS=$(( now + 100 )) _fire SessionEnd '"reason":"clear"'
    [ ! -e "$RECORD" ]
    FIXTURE_MS=$(( now + 200 )) FIXTURE_SESSION=$OTHER _fire SessionStart '"source":"clear"'
    _says session "$OTHER"
    # The end last: of /clear, and of a branch
    FIXTURE_MS=$(( now + 400 )) _fire SessionStart '"source":"clear"'
    FIXTURE_MS=$(( now + 300 )) FIXTURE_SESSION=$OTHER _fire SessionEnd '"reason":"clear"'
    _says session "$SESSION"
    FIXTURE_MS=$(( now + 500 )) FIXTURE_SESSION=$OTHER _fire SessionStart '"source":"fork"'
    FIXTURE_MS=$(( now + 500 )) _fire SessionEnd '"reason":"resume"'
    _says session "$OTHER"
    # The same session goes on in a second terminal, while the first one stays open
    local second
    second=$(python3 -I -c 'import os, pty; m, s = pty.openpty(); print(os.ttyname(s))')
    [ "$second" != "$first" ]
    TTY_FILE="$second" FIXTURE_SESSION=$OTHER _fire SessionStart '"source":"resume"'
    [ "$(ls "$BOARD" | wc -l | tr -d ' ')" = 2 ]
    [ "$(_value "$BOARD/${second##*/}.env" session)" = "$OTHER" ]
    _says session "$OTHER"
}

@test "an end that comes after the same session's new start, or for another process, removes nothing" {
    local now=$(( $(date +%s) * 1000 ))
    FIXTURE_MS=$(( now + 200 )) _fire SessionStart '"source":"resume"'
    FIXTURE_MS=$(( now + 100 )) _fire SessionEnd '"reason":"other"'
    _says session "$SESSION"
}

@test "at /exit the agent is often gone before its last hook finds the terminal: the session's id names the record" {
    _fire UserPromptSubmit
    _exit() { TTY_FILE="" _fire SessionEnd '"reason":"prompt_input_exit"'; }
    # A process that still runs: the same session goes on in another terminal
    sed -i '' "s/^pid=.*/pid=$$/" "$RECORD"; _exit; _says session "$SESSION"
    # No process has this number
    sed -i '' "s/^pid=.*/pid=99999999/" "$RECORD"
    FIXTURE_SESSION=$OTHER _exit; _says session "$SESSION"
    _exit
    [ ! -e "$RECORD" ]
}

@test "since is the begin of what is waited for, else of the state, and rest is one state" {
    local now=$(( $(date +%s) * 1000 - 600000 ))
    FIXTURE_MS=$now _fire UserPromptSubmit
    FIXTURE_MS=$(( now + 60000 )) _fire PostToolUse '"tool_name":"Read"'
    _says since "$(( now / 1000 ))"
    FIXTURE_MS=$(( now + 120000 )) _fire Stop '"background_tasks":[]'
    FIXTURE_MS=$(( now + 180000 )) _fire Notification '"notification_type":"idle_prompt"'
    _says state idle; _says since "$(( now / 1000 + 120 ))"
    FIXTURE_MS=$(( now + 240000 )) _fire UserPromptSubmit
    FIXTURE_MS=$(( now + 300000 )) _fire PermissionRequest '"tool_name":"AskUserQuestion"'
    FIXTURE_MS=$(( now + 360000 )) _fire Notification '"notification_type":"permission_prompt"'
    _says waits question; _says since "$(( now / 1000 + 300 ))"
}

@test "a hook that changes nothing writes nothing; a dead writer's lock does not stay" {
    local before
    _fire UserPromptSubmit
    [ "$(stat -f %Lp "$RECORD")" = 600 ]; [ "$(stat -f %Lp "$BOARD")" = 700 ]
    before=$(stat -f %i "$RECORD")
    _fire PostToolUse '"tool_name":"Read"'
    [ "$(stat -f %i "$RECORD")" = "$before" ]
    : > "$RECORD.new"; touch -t 202601010000 "$RECORD.new"
    _fire Stop '"background_tasks":[]'
    _says state complete
    [ "$(ls "$BOARD")" = "${RECORD##*/}" ]
}

@test "after a tool error's flash the record works again, with the start it had" {
    local now=$(( $(date +%s) * 1000 - 300000 ))
    _signal 700
    FIXTURE_MS=$now _fire UserPromptSubmit
    _fire PostToolUseFailure '"tool_name":"Bash"'
    _until 80 _says state processing
    _says since "$(( now / 1000 ))"
}

@test "without a prompt since the start of TAVS git is asked once, and the project stays" {
    mkdir -p "$TEST_HOME/bin" "$TEST_HOME/elsewhere"
    printf '#!/bin/bash\necho x >> "%s/git-calls"; exec "%s" "$@"\n' "$TEST_HOME" "$(command -v git)" > "$TEST_HOME/bin/git"
    chmod +x "$TEST_HOME/bin/git"
    PATH="$TEST_HOME/bin:$PATH" _fire PostToolUse '"tool_name":"Read"'
    [ "$(wc -l < "$TEST_HOME/git-calls" | tr -d ' ')" = 1 ]
    FIXTURE_CWD="$TEST_HOME/elsewhere" PATH="$TEST_HOME/bin:$PATH" _fire PostToolUse '"tool_name":"Read"'
    [ "$(wc -l < "$TEST_HOME/git-calls" | tr -d ' ')" = 1 ]
    _says project web-shop
}

@test "between hooks the worker keeps the record: the cache's minutes, and a checkpoint reported after the turn" {
    printf '%s\n' 'IDLE_CHECK_INTERVAL=1' 'TAVS_CACHE_TICK=1' >> "$TEST_HOME/.tavs/user.conf"
    _fire UserPromptSubmit
    _signal 700
    _fire Stop '"background_tasks":[]'
    _says cache 🪫12m
    _signal 400
    _until 100 _says cache 🪫7m
    _signal 400 waiting "$(( ($(date +%s) + 2) * 1000 ))"
    _until 60 _says waits checkpoint
    _says eyes '🟦 🔖'
}

@test "while the terminal takes nothing the record goes on: a checkpoint reported meanwhile is in it" {
    # The worker tries for a minute and a half before it waits for the terminal: here its seconds are short
    printf '%s\n' 'sleep() { command sleep 0.02; }' >> "$TEST_HOME/.tavs/user.conf"
    export FIXTURE_PID="$TERMINAL_PID"
    _fire UserPromptSubmit
    _signal 700
    touch "$RUNTIME_DIR/fixture-stuck"
    _fire Stop '"background_tasks":[]'
    _says state complete
    _signal 700 waiting "$(( ($(date +%s) + 2) * 1000 ))"
    _until 300 _says waits checkpoint
    _says eyes '🟦 🔖'
    _says state complete
}
