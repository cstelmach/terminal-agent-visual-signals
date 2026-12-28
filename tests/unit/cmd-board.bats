#!/usr/bin/env bats
# `tavs board check` (aligned titles, SPEC Phase 4): the records against Claude Code's own list. The stand-in `claude`
# prints the list of the account it is asked for, the stand-in `sleep` ends the wait between two looks at once.

setup() {
    [[ -n "${TAVS_TEST_ROOT:-}" ]] || return 1
    REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
    SAMPLES="$REPO_ROOT/tests/fixtures/board-records"
    TEST_DIR=$(mktemp -d "$TAVS_TEST_ROOT/board.XXXXXX")
    export HOME="$TEST_DIR/home" LISTS="$TEST_DIR/lists" PATH="$TEST_DIR/bin:/usr/bin:/bin"
    unset CLAUDE_CONFIG_DIR
    BOARD="$HOME/.cache/tavs/board"
    mkdir -p "$BOARD" "$LISTS/second" "$TEST_DIR/bin"
    _account .claude
    cat > "$TEST_DIR/bin/claude" <<'SH'
#!/bin/bash
[[ "$*" == "agents --json" ]] && cat "$LISTS/$(basename "${CLAUDE_CONFIG_DIR:-default}")"
SH
    cat > "$TEST_DIR/bin/sleep" <<'SH'
#!/bin/bash
printf '%s\n' "$1" >> "$LISTS/slept"
cp "$LISTS"/second/* "$LISTS/" 2>/dev/null
exit 0
SH
    chmod +x "$TEST_DIR/bin/claude" "$TEST_DIR/bin/sleep"
}

_account() { mkdir -p "$HOME/$1/plugins/cache/terminal-agent-visual-signals/tavs/3.0.0"; }
# _list <file in $LISTS> <"sample number:status">...: Claude Code's answer
_list() {
    local file="$1" entry entries="" session; shift
    for entry in "$@"; do
        session=$(sed -n 's/^session=//p' "$SAMPLES"/*/"ttys${entry%:*}.env")
        entries+=",{\"pid\":10${entry%:*},\"sessionId\":\"$session\",\"kind\":\"interactive\",\"cwd\":\"/x/web-shop\",\"status\":\"${entry#*:}\"}"
    done
    printf '[{"sessionId":"no-process","kind":"background","state":"done"}%s]\n' "$entries" > "$LISTS/$file"
}
_check() { run bash "$REPO_ROOT/tavs" board check; }
_slept() { cat "$LISTS/slept" 2>/dev/null | tr '\n' ' '; }

@test "every shared sample fits the status Claude Code gives it, and a refused one counts as no record" {
    cp "$SAMPLES"/valid/* "$SAMPLES"/refused/* "$BOARD/"
    _list default 101:waiting 102:waiting 103:idle 104:idle 105:idle 106:idle 107:busy 108:busy 109:busy 110:busy \
        111:idle 112:shell 113:idle 114:idle 116:busy 201:busy 205:idle 206:idle 207:busy
    _check
    echo "$output"
    [ "$status" -eq 0 ]
    [[ "$output" == *'agree about 15 of 15 sessions'* && "$output" == *'4 sessions have no record'* ]]
    [ -z "$(_slept)" ]
}

@test "a session that rests for Claude Code and works for TAVS is a difference once two looks show it" {
    cp "$SAMPLES"/valid/* "$BOARD/"
    _list default 107:idle 109:idle 102:waiting
    # At the second look 109 has gone on, and 102's prompt has just been answered
    _list second/default 107:idle 109:busy 102:busy
    _check
    echo "$output"
    [ "$status" -eq 1 ]
    [ "$(_slept)" = "30 " ]
    [[ "$output" == *'1 session differs'*ttys107*idle*processing* ]]
    [[ "$output" != *ttys109* && "$output" != *ttys102* ]]
}

@test "busy against a finished turn is listed apart and is no difference" {
    cp "$SAMPLES"/valid/* "$BOARD/"
    _list default 112:busy 107:busy
    _check
    echo "$output"
    [ "$status" -eq 0 ]
    [[ "$output" == *'perhaps a background command'*ttys112* ]]
    [ -z "$(_slept)" ]
}

@test "a record of another session in the same process is no record of this one" {
    cp "$SAMPLES"/valid/* "$BOARD/"
    sed -i '' 's/^session=.*/session=ffffffff-0000-4000-8000-000000000107/' "$BOARD/ttys107.env"
    _list default 107:idle 101:waiting
    _check
    echo "$output"
    [ "$status" -eq 0 ]
    [[ "$output" == *'1 session has no record'* ]]
}

@test "every account with TAVS is asked for itself, and one without an answer is named" {
    cp "$SAMPLES"/valid/* "$BOARD/"
    _account .claude-lab; _account .claude-mute; mkdir -p "$HOME/.claude-other"
    _list default 107:busy
    _list .claude-lab 101:waiting
    _list .claude-other 102:idle
    _check
    echo "$output"
    [ "$status" -eq 2 ]
    [[ "$output" == *'agree about 2 of 2 sessions'* && "$output" == *'.claude-mute'* && "$output" != *'.claude-other'* ]]
}

@test "without a record or without the claude command nothing was checked, and it says so" {
    _list default 107:busy
    _check
    [ "$status" -eq 2 ]
    [[ "$output" == *'Nothing could be compared'* ]]
    mv "$TEST_DIR/bin/claude" "$TEST_DIR/bin/not-claude"
    _check
    [ "$status" -eq 2 ]
    [[ "$output" == *'claude command'* ]]
}
