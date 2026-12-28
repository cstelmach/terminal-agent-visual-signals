#!/usr/bin/env bats
# While a question or a permission prompt waits for the person, no other hook may take its colour, its title or its
# timer (aligned titles, SPEC 4.5). What each answer sends was measured with Claude Code 2.1.358.

load hook_harness

setup() { harness_setup; _conf waits; }
teardown() { harness_teardown; }

SUB='"agent_type":"Explore","agent_id":"a1"'

@test "a background subagent's hooks leave an open question alone; the answer removes it" {
    _colours
    _fire UserPromptSubmit
    _fire SubagentStart '"agent_type":"Explore","agent_id":"a0"'
    _fire PermissionRequest '"tool_name":"AskUserQuestion"'
    _shows '🟥 💬' question; [ "$(_bg)" = "$QUESTION" ]
    _leaves SubagentStart "$SUB"
    [ "$(_subagents)" = 2 ]
    _leaves PostToolUse "\"tool_name\":\"Read\",$SUB"
    _leaves PostToolUseFailure "\"tool_name\":\"Bash\",$SUB"
    _leaves SubagentStop "$SUB"
    [ "$(_subagents)" = 1 ]
    _leaves Notification '"notification_type":"idle_prompt"'
    [ "$(_state)" = question ]
    _fire Notification '"notification_type":"permission_prompt"'
    _shows '🟥 💬' "after its notification"
    _fire PostToolUse '"tool_name":"AskUserQuestion"'
    _shows '🟧 🟧' answered
}

@test "the newest dialog is shown, and the one below it returns" {
    _colours
    _fire UserPromptSubmit
    _fire PermissionRequest '"tool_name":"AskUserQuestion"'
    _fire PermissionRequest "\"tool_name\":\"Bash\",$SUB"
    _shows '🟥 🟥' "the subagent's prompt"; [ "$(_bg)" = "$PERMISSION" ]
    _fire PostToolUse "\"tool_name\":\"Bash\",$SUB"
    _shows '🟥 💬' "the question below"; [ "$(_bg)" = "$QUESTION" ]
    _fire PostToolUse '"tool_name":"AskUserQuestion"'
    _shows '🟧 🟧' "none left"
}

@test "a refusal with a comment ends the prompt: PostToolBatch closes its own agent's dialogs only" {
    cmp "$REPO_ROOT/hooks/hooks.json" "$REPO_ROOT/src/agents/claude/hooks.json"
    _fire UserPromptSubmit
    _leaves PostToolBatch '"tool_calls":[]'
    _fire PermissionRequest '"tool_name":"Bash"'
    _leaves PostToolBatch "\"tool_calls\":[],$SUB"
    # At once, too: the grace period protects a dialog from late hooks, not from its own answer
    FIXTURE_FRESH=1 _fire PostToolBatch '"tool_calls":[]'
    _shows '🟧 🟧' refused
}

@test "a session that started before the PostToolBatch route tracks no dialog: nothing would end a refused one" {
    FIXTURE_ROUTES="$TEST_HOME/old-routes.json"
    jq 'del(.hooks.PostToolBatch) | (.hooks.PermissionRequest[].hooks[].command) |= sub(" batch$"; "")' \
        "$REPO_ROOT/hooks/hooks.json" > "$FIXTURE_ROUTES"
    _fire UserPromptSubmit
    _fire PermissionRequest '"tool_name":"Bash"'
    _shows '🟥 🟥' prompt
    _fire PostToolBatch '"tool_calls":[]'
    _fire PostToolUse '"tool_name":"Read"'
    _shows '🟧 🟧' "the turn went on"
}

@test "a subagent's end leaves an open prompt's title, also in a session that tracks no dialog" {
    FIXTURE_ROUTES="$TEST_HOME/old-routes.json"
    jq 'del(.hooks.PostToolBatch) | (.hooks.PermissionRequest[].hooks[].command) |= sub(" batch$"; "")' \
        "$REPO_ROOT/hooks/hooks.json" > "$FIXTURE_ROUTES"
    _colours
    _fire UserPromptSubmit
    _fire PermissionRequest '"tool_name":"Bash"'
    # Within the grace period: counted, not painted
    FIXTURE_FRESH=1 _fire SubagentStart '"agent_type":"Explore","agent_id":"a0"'
    FIXTURE_FRESH=1 _fire SubagentStart "$SUB"
    [ "$(_subagents)" = 2 ]
    _fire SubagentStop "$SUB"
    _shows '🟥 🟥' "one still runs"; [[ "$(_bg)" = "$PERMISSION" && "$(_state)" = permission ]]
}

@test "prompts whose colour was refused, because a parallel result overtook them, are shown and rung by the next hook" {
    local now=$(( $(date +%s) * 1000 ))
    FIXTURE_MS=$(( now - 9000 )) _fire UserPromptSubmit
    FIXTURE_MS=$(( now - 3000 )) _fire PostToolUse '"tool_name":"Read"'
    touch "$RUNTIME_DIR/fixture-stale"
    FIXTURE_MS=$(( now - 4000 )) _fire PermissionRequest "\"tool_name\":\"Bash\",$SUB"
    # The other prompt is newer than this one, but the result is what stands on the screen
    FIXTURE_MS=$(( now - 5000 )) _fire PermissionRequest '"tool_name":"Bash"'
    rm "$RUNTIME_DIR/fixture-stale"
    _shows '🟧 🟧' refused; [ "$(_count bells)" = 0 ]
    _fire PostToolUse '"tool_name":"Read"'
    _shows '🟥 🟥' "the next hook"; [ "$(_count bells)" = 1 ]
    _leaves PostToolUse '"tool_name":"Read"'
}

@test "a prompt whose colour was lost, while a parallel result overtook it, is shown and rung by the next hook" {
    local now=$(( $(date +%s) * 1000 ))
    FIXTURE_MS=$(( now - 9000 )) _fire UserPromptSubmit
    FIXTURE_MS=$(( now - 3000 )) _fire PostToolUse '"tool_name":"Read"'
    touch "$RUNTIME_DIR/fixture-late"
    FIXTURE_MS=$(( now - 4000 )) _fire PermissionRequest '"tool_name":"Bash"'
    _shows '🟧 🟧' lost; [ "$(_count bells)" = 0 ]
    _fire PostToolUse '"tool_name":"Read"'
    _shows '🟥 🟥' "the next hook"; [ "$(_count bells)" = 1 ]
}

@test "after the turn's end, an answer that comes before its prompt was shown leaves the background work on the screen" {
    local now=$(( $(date +%s) * 1000 )) other='"agent_type":"Explore","agent_id":"a0"' observed
    FIXTURE_MS=$(( now - 9000 )) _fire UserPromptSubmit
    FIXTURE_MS=$(( now - 8000 )) _fire Stop '"background_tasks":[{"type":"subagent"}]'
    FIXTURE_MS=$(( now - 7000 )) _fire PermissionRequest "\"tool_name\":\"Bash\",$other"
    FIXTURE_MS=$(( now - 3000 )) _fire PostToolUse "\"tool_name\":\"Bash\",$other"
    touch "$RUNTIME_DIR/fixture-stale"
    FIXTURE_MS=$(( now - 4000 )) _fire PermissionRequest "\"tool_name\":\"Bash\",$SUB"
    rm "$RUNTIME_DIR/fixture-stale"
    [ "$(_state)" = background ]
    # Published, so that the prompt's hook is outdated when it is still on its way
    observed=$(_count observed)
    _fire PostToolUse "\"tool_name\":\"Bash\",$SUB"
    [ "$(_count observed)" -gt "$observed" ]
    _shows '🟨 ⏳' answered; [ "$(_state)" = background ]
    _leaves Notification '"notification_type":"idle_prompt"'
}

@test "a late prompt that another prompt's hook overtook leaves the window alone: nothing is painted or rung twice" {
    local now=$(( $(date +%s) * 1000 ))
    FIXTURE_MS=$(( now - 9000 )) _fire UserPromptSubmit
    FIXTURE_MS=$(( now - 4000 )) _fire PermissionRequest "\"tool_name\":\"Bash\",$SUB"
    _shows '🟥 🟥' "the newer prompt"; [ "$(_count bells)" = 1 ]
    touch "$RUNTIME_DIR/fixture-stale"
    FIXTURE_MS=$(( now - 5000 )) _fire PermissionRequest '"tool_name":"Bash"'
    rm "$RUNTIME_DIR/fixture-stale"
    _leaves PostToolUse '"tool_name":"Read"'
    [ "$(_count bells)" = 1 ]
}

@test "a subagent stopped while it asks sends no hook: the prompt that names it, or an end with no agent left, closes its dialog" {
    # Measured, for TaskStop and for the person's keys. A person can also type while the subagent's prompt is on the screen
    _fire UserPromptSubmit
    _fire SubagentStart "$SUB"
    _fire PermissionRequest "\"tool_name\":\"Bash\",$SUB"
    _leaves UserPromptSubmit '"prompt":"and then the tests"'
    _leaves Stop '"background_tasks":[{"type":"subagent"},{"type":"shell"}]'
    _leaves UserPromptSubmit '"prompt":"<task-notification>\n<task-id>b7</task-id>"'
    _fire UserPromptSubmit '"prompt":"<task-notification>\n<task-id>a1</task-id>\n<status>killed</status>"'
    _shows '🟧 🟧' "the prompt that names it"
    _fire PermissionRequest "\"tool_name\":\"Bash\",$SUB"
    _fire Stop '"background_tasks":[{"type":"shell"}]'
    _shows '🟨 ⏳' "only a shell is left"
    _fire UserPromptSubmit
    _fire PermissionRequest "\"tool_name\":\"Bash\",$SUB"
    # A list that is missing proves nothing
    _leaves Stop
    _fire Stop '"background_tasks":[]'
    _shows '🟩 🟩' "nothing is left"
}

@test "a payload too large to read closes the main agent's dialog, but not while a subagent runs that it can be from" {
    local large
    large=$(printf '%1100000s' x)
    _fire UserPromptSubmit
    _fire SubagentStart "$SUB"
    _fire PermissionRequest '"tool_name":"AskUserQuestion"'
    _leaves PostToolBatch "\"tool_calls\":[\"$large\"],$SUB"
    _leaves SubagentStop "$SUB"
    _fire PostToolBatch "\"tool_calls\":[\"$large\"]"
    _shows '🟧 🟧' "its own"
}

@test "a prompt that nobody typed, and one that comes late, leave the dialogs that still wait" {
    _fire UserPromptSubmit
    _fire PermissionRequest "\"tool_name\":\"Bash\",$SUB"
    _fire PermissionRequest '"tool_name":"Bash"'
    _fire Stop '"background_tasks":[{"type":"subagent"},{"type":"shell"}]'
    # A background command ended (measured: it comes while the subagent's prompt is on the screen)
    _leaves UserPromptSubmit '"prompt":"<task-notification>\n<task-id>x</task-id>"'
    _leaves Stop '"background_tasks":[{"type":"subagent"}]'
    _shows '🟥 🟥' "the subagent's prompt"
    _fire PostToolUse "\"tool_name\":\"Bash\",$SUB"
    _shows '🟨 ⏳' answered
    # The prompt's hook asks git first and can be overtaken
    local now=$(( $(date +%s) * 1000 ))
    FIXTURE_MS=$(( now + 900 )) _fire PermissionRequest '"tool_name":"AskUserQuestion"'
    FIXTURE_MS=$(( now + 100 )) _fire UserPromptSubmit
    FIXTURE_MS=$(( now + 1000 )) _leaves PostToolUse "\"tool_name\":\"Read\",$SUB"
    _shows '🟥 💬' question
}

@test "a late hook of a session that /clear has replaced changes nothing" {
    local now=$(( $(date +%s) * 1000 )) other=0a1b2c3d-0000-4000-8000-000000000002
    FIXTURE_MS=$now _fire UserPromptSubmit
    FIXTURE_MS=$(( now + 200 )) FIXTURE_SESSION=$other _fire SessionStart '"source":"clear"'
    FIXTURE_MS=$(( now + 300 )) FIXTURE_SESSION=$other _fire UserPromptSubmit
    FIXTURE_MS=$(( now + 400 )) FIXTURE_SESSION=$other _fire PermissionRequest '"tool_name":"AskUserQuestion"'
    FIXTURE_MS=$(( now + 100 )) _leaves Stop '"background_tasks":[]'
    FIXTURE_MS=$(( now + 150 )) _leaves PermissionRequest '"tool_name":"Bash"'
    FIXTURE_MS=$(( now + 500 )) FIXTURE_SESSION=$other _fire PostToolUse '"tool_name":"AskUserQuestion"'
    _shows '🟧 🟧' answered
}

@test "a session inside another one's tool call leaves its terminal and its record alone" {
    _fire UserPromptSubmit
    FIXTURE_NESTED=1 FIXTURE_SESSION=0a1b2c3d-0000-4000-8000-000000000002 _leaves SessionStart '"source":"startup"'
    FIXTURE_NESTED=1 FIXTURE_SESSION=0a1b2c3d-0000-4000-8000-000000000002 _leaves SessionEnd '"reason":"other"'
    _fire PostToolUse '"tool_name":"Bash"'
    _shows '🟧 🟧' "the outer session"
}

@test "two prompts of one tool need two answers; a result from before a prompt does not answer it" {
    local now=$(( $(date +%s) * 1000 ))
    FIXTURE_MS=$now _fire UserPromptSubmit
    FIXTURE_MS=$(( now + 100 )) _fire PermissionRequest '"tool_name":"Bash"'
    FIXTURE_MS=$(( now + 200 )) _fire PermissionRequest '"tool_name":"Bash"'
    FIXTURE_MS=$(( now + 50 )) _leaves PostToolUse '"tool_name":"Bash"'
    FIXTURE_MS=$(( now + 300 )) _leaves PostToolUse '"tool_name":"Bash"'
    FIXTURE_MS=$(( now + 400 )) _fire PostToolUse '"tool_name":"Bash"'
    _shows '🟧 🟧' "both answered"
}

@test "a parallel call's result leaves another call's prompt of the same tool open" {
    local asked='"tool_name":"Edit","tool_input":{"file_path":"/b","old_string":"ä"}'
    _fire UserPromptSubmit
    _fire PermissionRequest "$asked,$SUB"
    _leaves PostToolUse "\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"/a\",\"old_string\":\"ä\"},$SUB"
    _leaves PostToolUseFailure "\"tool_name\":\"Edit\",\"tool_input\":{\"file_path\":\"/c\"},$SUB"
    _fire PostToolUse "\"tool_name\":\"Edit\",\"tool_input\":{\"old_string\":\"ä\",\"file_path\":\"/b\"},$SUB"
    _shows '🟧 🟧' "its own result"
    # Measured: these two come back with another input than they asked with
    _fire PermissionRequest '"tool_name":"ExitPlanMode","tool_input":{"plan":"x"}'
    _fire PostToolUse '"tool_name":"ExitPlanMode","tool_input":{}'
    _shows '🟧 🟧' "the plan"
    _fire PermissionRequest '"tool_name":"AskUserQuestion","tool_input":{"questions":[]}'
    _fire PostToolUse '"tool_name":"AskUserQuestion","tool_input":{"questions":[],"answers":{}}'
    _shows '🟧 🟧' "the question"
}

@test "PostToolBatch of a session without a dialog reads nothing, also while another session has one open" {
    _fire UserPromptSubmit
    _fire PermissionRequest '"tool_name":"Bash"'
    local other=0a1b2c3d-0000-4000-8000-000000000002
    printf '#!/bin/bash\necho used >> "%s/helper-used"; exit 1\n' "$TEST_HOME" > "$TEST_HOME/noisy" && chmod +x "$TEST_HOME/noisy"
    TAVS_TEST_HELPER_BIN="$TEST_HOME/noisy" CLAUDE_CODE_SESSION_ID=$other FIXTURE_SESSION=$other _leaves PostToolBatch '"tool_calls":[]'
    [ ! -e "$TEST_HOME/helper-used" ]
    CLAUDE_CODE_SESSION_ID=$SESSION _fire PostToolBatch '"tool_calls":[]'
    _shows '🟧 🟧' "the session that has it"
}

@test "an approved command that fails gives way to the working title at once" {
    _fire UserPromptSubmit
    _fire PermissionRequest '"tool_name":"Bash"'
    _fire PostToolUseFailure '"tool_name":"Bash"'
    grep -v '^#.*|$' "$RUNTIME_DIR/renders" | sed -n 3p | grep -q '🟧 🟧'
}

@test "a subagent's prompt: approved it works again, denied it does not stay red after its stop, also with others running" {
    _colours
    _fire UserPromptSubmit
    _fire SubagentStart '"agent_type":"Explore","agent_id":"a0"'
    _fire SubagentStart "$SUB"
    _fire PermissionRequest "\"tool_name\":\"Bash\",$SUB"
    _shows '🟥 🟥' prompt
    _fire PostToolUse "\"tool_name\":\"Bash\",$SUB"
    _shows '🟧 🟧' approved
    _fire PermissionRequest "\"tool_name\":\"Write\",$SUB"
    _fire SubagentStop "$SUB"
    _shows '🟨 🟨' "one still runs"; [ "$(_bg)" = "$SUBAGENT" ]
    _fire PermissionRequest '"tool_name":"Bash","agent_type":"Explore","agent_id":"a0"'
    _fire SubagentStop '"agent_type":"Explore","agent_id":"a0"'
    _shows '🟧 🟧' "none runs"
}

@test "the turn's end closes the main agent's dialogs, not a background subagent's" {
    _fire UserPromptSubmit
    _fire PermissionRequest '"tool_name":"Bash"'
    _fire Interrupt '"reason":"permission_denied"'
    _shows '🟩 🟩' "refused without a comment"
    _fire UserPromptSubmit
    _fire PermissionRequest "\"tool_name\":\"Bash\",$SUB"
    _leaves Stop '"background_tasks":[{"type":"subagent"}]'
    _fire PostToolUse "\"tool_name\":\"Bash\",$SUB"
    _shows '🟨 ⏳' "back to the background work"
}

@test "the end of a session that /clear has replaced leaves the new one alone" {
    _fire SessionStart '"source":"startup"'
    FIXTURE_SESSION=0a1b2c3d-0000-4000-8000-000000000002 _fire SessionStart '"source":"clear"'
    _leaves SessionEnd '"reason":"clear"'
    FIXTURE_SESSION=0a1b2c3d-0000-4000-8000-000000000002 _fire SessionEnd '"reason":"other"'
    _shows '🟫 —' ended
}
