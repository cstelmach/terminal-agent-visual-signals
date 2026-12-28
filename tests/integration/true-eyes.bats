#!/usr/bin/env bats
# Eye mode "waits" (aligned titles, SPEC 4.1): the left eye is the state, the right eye what the session waits for.

load hook_harness

setup() { harness_setup; _conf waits; }
teardown() { harness_teardown; }

SUB='"agent_type":"Explore","agent_id":"a1"'

@test "a session from its start to its end" {
    _fire SessionStart '"source":"startup"'
    _shows '🟫 🟫' new
    _fire UserPromptSubmit
    _shows '🟧 🟧' working
    _fire SubagentStart "$SUB"
    _shows '🟨 🟨' subagents
    _fire PreCompact '"trigger":"auto"'
    _shows '🟧 🔄' compacting
    _fire SessionStart '"source":"compact"'
    _shows '🟧 🟧' "compacted during the turn"
    _fire Stop '"background_tasks":[]'
    _shows '🟩 🟩' finished
    _fire Notification '"notification_type":"idle_prompt"'
    _shows '🟪 🟪' resting
    _fire PreCompact '"trigger":"manual"'
    _fire SessionStart '"source":"compact"'
    _shows '🟪 🟪' "compacted at rest"
    _fire SessionEnd '"reason":"other"'
    _shows '🟫 —' ended
    _fire SessionStart '"source":"resume"'
    _shows '🟫 🟫' resumed
}

@test "a tool error flashes the window and leaves the title" {
    _fire UserPromptSubmit
    local title bg
    title=$(_title) bg=$(_bg)
    _fire PostToolUseFailure '"tool_name":"Bash"'
    [ "$(tail -1 "$RUNTIME_DIR/renders" | cut -d'|' -f2)" = "" ]
    [[ "$(_bg)" != "$bg" && "$(_title)" == "$title" ]]
}

@test "an API error stays red until the next prompt, through the idle notification and a compaction" {
    _colours
    _fire UserPromptSubmit
    _fire StopFailure '"error":"rate_limit"'
    _shows '🟥 ⚠️' error; [ "$(_bg)" = "$QUESTION" ]
    _leaves Notification '"notification_type":"idle_prompt"'
    _fire PreCompact '"trigger":"manual"'
    _fire SessionStart '"source":"compact"'
    _shows '🟥 ⚠️' "after a compaction"
    _fire UserPromptSubmit
    _shows '🟧 🟧' "next prompt"
}

@test "in the other eye modes an API error has the finished face and the calm red" {
    _conf mirror
    _colours
    _fire UserPromptSubmit
    _fire StopFailure '"error":"rate_limit"'
    _shows '🟩 🟩' error; [ "$(_bg)" = "$QUESTION" ]
}

@test "a subagent's API error during a turn is only that subagent's end" {
    _fire UserPromptSubmit
    _fire SubagentStart '"agent_type":"Explore","agent_id":"a0"'
    _fire SubagentStart "$SUB"
    _fire StopFailure "\"error\":\"model_not_found\",$SUB"
    _shows '🟨 🟨' "the turn goes on"
    [[ "$(_title)" == *' +1 '* && "$(_state)" == subagent ]]
}

@test "background work keeps a finished turn yellow until the wake-up; its own hooks and the idle notification leave it" {
    _colours
    _fire UserPromptSubmit
    _fire Stop '"background_tasks":[{"type":"workflow"},{"type":"shell"}]'
    _shows '🟨 ⏳' "a workflow runs"; [ "$(_bg)" = "$SUBAGENT" ]
    _leaves SubagentStart "$SUB"
    _leaves PostToolUse "\"tool_name\":\"Bash\",$SUB"
    _leaves SubagentStop "$SUB"
    _leaves Notification '"notification_type":"idle_prompt"'
    _fire UserPromptSubmit
    _shows '🟧 🟧' "woken up"
    _fire Stop '"background_tasks":[]'
    _shows '🟩 🟩' "nothing left"
}

@test "with only shells left the session counts as finished after the limit, also without a signal file" {
    _conf waits 'IDLE_CHECK_INTERVAL=0.3'
    _fire UserPromptSubmit
    TAVS_BACKGROUND_LIMIT=10 _fire Stop '"background_tasks":[{"type":"shell"}]'
    _shows '🟨 ⏳' "a shell runs"
    _until 300 eval '[[ "$(_eyes)" == "🟩 🟩" ]]'
    [ "$(_state)" = complete ]
}

@test "a turn that a Stop hook sent on works again at its next tool; a late result of the ended turn does nothing" {
    _fire UserPromptSubmit
    local now=$(( $(date +%s) * 1000 + 5000 ))
    FIXTURE_MS=$now _fire Stop '"background_tasks":[]'
    FIXTURE_MS=$(( now - 100 )) _leaves PostToolUse '"tool_name":"Read"'
    FIXTURE_MS=$(( now + 100 )) _fire PostToolUse '"tool_name":"Read"'
    _shows '🟧 🟧' "goes on"
}

@test "a checkpoint counts only at rest, and after a turn only once the file is newer than its end" {
    _conf waits 'IDLE_CHECK_INTERVAL=0.3'
    local now=$(( $(date +%s) * 1000 ))
    _signal 3000 waiting "$(( now - 60000 ))"
    _fire UserPromptSubmit
    _shows '🟧 🟧' "a turn runs"
    _fire Stop '"background_tasks":[]'
    _shows '🟩 🟩' "the file is from before the turn"
    [[ "$(_title)" != *🔖* ]]
    _signal 3000 questions "$(( now + 60000 ))"
    _until 100 eval '[[ "$(_eyes)" == "🟦 ❔" ]]'
    [[ "$(_title)" == *'🔋'[0-9]*'m 0a1b2c3d'* ]]   # the eye shows the checkpoint, {CHECKPOINT} stays empty
}

@test "15 seconds after the turn an unchanged file counts too; every situation has its eyes" {
    local then=$(( ($(date +%s) - 20) * 1000 )) situation eyes
    FIXTURE_MS=$(( then - 1000 )) _fire UserPromptSubmit
    while read -r situation eyes; do
        _signal 3000 "$situation" "$(( then - 60000 ))"
        FIXTURE_MS=$then _fire Stop '"background_tasks":[{"type":"workflow"}]'
        _shows "$eyes" "$situation"
    done <<'ROWS'
waiting 🟦 🔖
questions 🟦 ❔
auto 🟧 ⏩
final 🟩 🌟
ROWS
    _fire Notification '"notification_type":"idle_prompt"'
    _shows '🟩 🌟' "final at rest"
}

@test "an API error whose render passes its time limit is painted again: no fade would do it" {
    _conf mirror
    _colours
    _fire UserPromptSubmit
    : > "$RUNTIME_DIR/fixture-late"
    _fire StopFailure
    _until 80 eval '[[ "$(_bg)" == "$QUESTION" ]]' || { cat "$RUNTIME_DIR/renders"; return 1; }
    _shows '🟩 🟩' error
}

@test "a tool error's flash that passes its time limit is not painted late, over the working state" {
    _conf mirror
    _fire UserPromptSubmit
    : > "$RUNTIME_DIR/fixture-late"
    _fire PostToolUseFailure '"tool_name":"Bash"'
    local flash working
    IFS='|' read -r flash working < <(HOME="$TEST_HOME" TAVS_AGENT=claude TTY_DEVICE="$TTY_FILE" /bin/bash -c \
        'source "$1/theme-config-loader.sh"; printf "%s|%s\n" "$COLOR_TOOL_ERROR" "$COLOR_PROCESSING"' _ "$REPO_ROOT/src/core" 2>/dev/null)
    [[ "$flash" == '#'* && "$flash" != "$working" ]]
    sleep 4
    ! grep -q "^$flash" "$RUNTIME_DIR/renders" && [[ "$(_bg)" == "$working" ]] || { cat "$RUNTIME_DIR/renders"; return 1; }
}

@test "a lost render is painted again although the state table is busy and its timer cannot start" {
    _conf mirror
    _colours
    _signal 3000
    _fire UserPromptSubmit
    python3 -I -c 'import fcntl, os, sys, time; f = open(sys.argv[1], "a"); fcntl.flock(f, fcntl.LOCK_EX); open(sys.argv[2], "w"); time.sleep(60)' \
        "$TAVS_TMP_DIR/state.lock" "$TEST_HOME/busy" 3>&- &
    local busy=$! late
    _until 100 test -e "$TEST_HOME/busy"
    # No render arrives while the hook runs
    : > "$RUNTIME_DIR/fixture-late"
    while [[ ! -e "$TEST_HOME/returned" ]]; do : > "$RUNTIME_DIR/fixture-late"; sleep 0.05; done 3>&- &
    late=$!
    _fire StopFailure
    : > "$TEST_HOME/returned"
    wait "$late"
    _until 80 eval '[[ "$(_bg)" == "$QUESTION" ]]' || { kill "$busy"; cat "$RUNTIME_DIR/renders"; return 1; }
    kill "$busy"
}

@test "a render that a lock or a pause refused is not tried again" {
    _conf mirror
    _colours
    _fire UserPromptSubmit
    printf 4 > "$RUNTIME_DIR/fixture-late"
    _fire PermissionRequest '"tool_name":"Bash"'
    sleep 3
    [[ "$(_bg)" != "$PERMISSION" ]] || { cat "$RUNTIME_DIR/renders"; return 1; }
}

@test "a subagent that ends after the turn does not bring working back, however late the last tool wrote its state" {
    _conf waits
    local now=$(( $(date +%s) * 1000 ))
    FIXTURE_MS=$(( now - 9000 )) _fire UserPromptSubmit
    FIXTURE_MS=$(( now - 8000 )) _fire SubagentStart '"agent_type":"Explore","agent_id":"a1"'
    FIXTURE_MS=$(( now - 7000 )) _fire SubagentStart '"agent_type":"Explore","agent_id":"a2"'
    FIXTURE_MS=$(( now - 5000 )) _fire Stop '"background_tasks":[]'
    # The turn's timer writes the state once more when it starts
    _until 100 grep -Eq ' complete [0-9]+ [0-9]+ [0-9]+$' "$TAVS_TMP_DIR/state"
    # The last tool's hook was on its way when the turn ended: it wrote its state later, longer ago than the grace period
    awk -v t="${TTY_FILE//\//_}" -v ms="$(( now - 2000 ))" '$1 == t { $2 = "processing"; $4 = ms } { print }' \
        "$TAVS_TMP_DIR/state" > "$TEST_HOME/row"
    cp "$TEST_HOME/row" "$TAVS_TMP_DIR/state"
    _age_state() { :; }
    [ "$(_state)" = processing ]
    _leaves SubagentStop '"agent_type":"Explore","agent_id":"a1"'
}

@test "the cache clock of a resting session goes on after a pause or a lock" {
    _conf waits 'sleep() { command sleep 0.02; }' 'TAVS_CACHE_TICK=1'
    harness_terminal
    export FIXTURE_PID="$TERMINAL_PID"
    _signal 700
    _fire SessionStart '"source":"startup"'
    [[ "$(_title)" == *🪫12m* ]]
    # The helper refuses every render then, which is no loss (its code 4)
    echo 4 > "$RUNTIME_DIR/fixture-refused"
    _signal 400
    _until 300 eval '(( $(wc -l < "$RUNTIME_DIR/fixture-refused") > 24 ))'
    rm "$RUNTIME_DIR/fixture-refused"
    _until 100 eval '[[ "$(_title)" == *🪫7m* ]]'
}

@test "the cache clock of a resting session goes on after a terminal took nothing for long, but not for a session that is gone" {
    _conf waits 'sleep() { command sleep 0.02; }' 'TAVS_CACHE_TICK=1'
    harness_terminal
    local gone; /usr/bin/true & gone=$!; wait "$gone"
    export FIXTURE_PID="$TERMINAL_PID"
    _signal 700
    _fire SessionStart '"source":"startup"'
    [[ "$(_title)" == *🪫12m* ]]
    : > "$RUNTIME_DIR/fixture-stuck"
    _signal 400
    # Twenty lost renders used to end it
    _until 300 eval '(( $(wc -c < "$RUNTIME_DIR/fixture-stuck") > 24 ))'
    rm "$RUNTIME_DIR/fixture-stuck"
    _until 100 eval '[[ "$(_title)" == *🪫7m* ]]'

    FIXTURE_PID="$gone" _fire SessionStart '"source":"resume"'
    : > "$RUNTIME_DIR/fixture-stuck"
    _signal 200
    _until 300 eval '(( $(wc -c < "$RUNTIME_DIR/fixture-stuck") >= 20 ))'
    sleep 3
    (( $(wc -c < "$RUNTIME_DIR/fixture-stuck") <= 21 ))
}
