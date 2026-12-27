#!/usr/bin/env bats
# The eye modes other than "waits" keep their titles byte for byte (aligned titles, G5). The samples in
# tests/fixtures/eye-modes/ were taken from the code before "waits" existed; only the dialog repair may change them.

load hook_harness

setup() { harness_setup; }
teardown() { harness_teardown; }

# Every title state in every older eye mode, composed directly
_compose_all() {
    cat > "$TEST_HOME/compose.sh" <<'SCRIPT'
#!/bin/bash
export HOME="$1" TTY_DEVICE="$2" TAVS_AGENT=claude TAVS_SESSION_ID="$4"; core="$3"
for module in mute-gate theme-config-loader session-state terminal-osc-sequences spinner palette-mode-helpers cache-signal \
    idle-worker-background terminal-detection backgrounds title-management subagent-counter session-icon dir-icon context-data; do
    source "$core/$module.sh"
done
[[ ! -f "$core/turn-state.sh" ]] || source "$core/turn-state.sh"
TAVS_IDENTITY_MODE=off ENABLE_SESSION_ICONS=false
for TAVS_FACE_MODE in compact standard; do
    # The standard face is drawn at random: only its icon and tokens are compared
    [[ "$TAVS_FACE_MODE" == compact ]] && show='{FACE} ' || show=''
    TAVS_TITLE_FORMAT="$show{STATUS_ICON} {CACHE} {CHECKPOINT} {AGENTS} {CONTEXT_PCT} {SESSION_ID} {BASE}"
    for TAVS_COMPACT_CONTEXT_EYE in mirror true false; do
        COMPACT_CONTEXT_EYE=""
        for state in processing permission dialog complete compacting reset final idle_1 idle_5 subagent tool_error; do
            title="$state" _TAVS_DIALOG=0 _TAVS_RESET_FINAL=""
            [[ "$state" == dialog ]] && title=permission _TAVS_DIALOG=1
            [[ "$state" == final ]] && title=reset _TAVS_RESET_FINAL=true
            printf '%s %s %s: %s\n' "$TAVS_FACE_MODE" "$TAVS_COMPACT_CONTEXT_EYE" "$state" "$(compose_title "$title" base)"
        done
    done
done
SCRIPT
    /bin/bash "$TEST_HOME/compose.sh" "$TEST_HOME" "$TTY_FILE" "$REPO_ROOT/src/core" "$SESSION" 2> "$TEST_HOME/stderr"
}

# The hooks of an ordinary turn in mode mirror, with their backgrounds
_ordinary_turn() {
    _fire SessionStart '"source":"startup"'
    _fire UserPromptSubmit
    _fire PostToolUse '"tool_name":"Read"'
    _fire PermissionRequest '"tool_name":"Bash"'
    _fire Notification '"notification_type":"permission_prompt"'
    _fire PostToolUse '"tool_name":"Bash"'
    _fire PermissionRequest '"tool_name":"AskUserQuestion"'
    _fire PostToolUse '"tool_name":"AskUserQuestion"'
    sleep 0.5   # past the grace period that protects the working state from the lower subagent state
    _fire SubagentStart '"agent_type":"Explore","agent_id":"a1"'
    _fire SubagentStop '"agent_type":"Explore","agent_id":"a1"'
    _fire PreCompact '"trigger":"auto"'
    sleep 0.5
    _fire Stop '"background_tasks":[]'
    _fire Notification '"notification_type":"idle_prompt"'
    _fire SessionEnd '"reason":"other"'
    sed 's|…/hooks\.[^/]*/|…/|' "$RUNTIME_DIR/renders"   # the test's own folder has a random name
}

@test "every title state in the modes mirror, true and false is what it was" {
    _conf mirror
    _signal 0 waiting
    _compose_all > "$TEST_HOME/titles.txt"
    [[ -z "${TAVS_TAKE_SAMPLES:-}" ]] || cp "$TEST_HOME/titles.txt" "$TAVS_TAKE_SAMPLES/titles.txt"
    diff "$REPO_ROOT/tests/fixtures/eye-modes/titles.txt" "$TEST_HOME/titles.txt"
}

@test "the hooks of an ordinary turn paint in mode mirror what they painted" {
    _conf mirror
    _ordinary_turn > "$TEST_HOME/turn.txt"
    [[ -z "${TAVS_TAKE_SAMPLES:-}" ]] || cp "$TEST_HOME/turn.txt" "$TAVS_TAKE_SAMPLES/turn.txt"
    diff "$REPO_ROOT/tests/fixtures/eye-modes/turn.txt" "$TEST_HOME/turn.txt"
}
