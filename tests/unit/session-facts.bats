#!/usr/bin/env bats
# The project, worktree and name of a terminal's session (aligned titles, SPEC 4.2): taken at the session's start and at
# each prompt, steady in between. The hooks run through the real adapter; the facts are read as later hooks read them.

load ../integration/hook_harness

setup() {
    harness_setup
    _conf waits
    export GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.org GIT_COMMITTER_NAME=t \
        GIT_COMMITTER_EMAIL=t@example.org
}
teardown() { harness_teardown; }

_repository() { git init -q "$TEST_HOME/$1" && git -C "$TEST_HOME/$1" commit -q --allow-empty -m start; }
_core() {
    HOME="$TEST_HOME" TTY_SAFE="${TTY_FILE//\//_}" _TAVS_TMP_DIR="$TAVS_TMP_DIR" TAVS_SESSION_ID="$SESSION" TAVS_CWD="$TEST_HOME" \
        /bin/bash -c 'for f in theme-config-loader turn-state cache-signal context-data session-facts; do source "$0/$f.sh"; done; eval "$1"' \
        "$REPO_ROOT/src/core" "$1"
}
# _is <project> <worktree> <name>, as any later hook of the session finds them, here from the home folder
_is() {
    local found
    found=$(_core 'tavs_facts_load; printf "%s|%s|%s" "$_TAVS_FACT_PROJECT" "$_TAVS_FACT_WORKTREE" "$_TAVS_FACT_NAME"')
    [[ "$found" == "$1|$2|$3" ]] || { echo "found '$found', wanted '$1|$2|$3'"; tail -3 "$TEST_HOME/stderr"; return 1; }
}
# _at <folder under the test's home> <event> [JSON]
_at() { FIXTURE_CWD="$TEST_HOME/$1" _fire "${@:2}"; }

@test "a cd during a turn changes nothing; a prompt from outside any repository keeps the last one" {
    _repository web-shop; _repository api-server; mkdir -p "$TEST_HOME/web-shop/src" "$TEST_HOME/scratch"
    _at web-shop/src SessionStart '"source":"startup"'
    _is web-shop '' ''
    _at web-shop UserPromptSubmit '"session_title":"checkout"'
    _at scratch PostToolUse '"tool_name":"Bash"'
    _is web-shop '' checkout
    _at scratch Stop '"background_tasks":[]'
    _at scratch UserPromptSubmit '"session_title":"checkout"'
    _is web-shop '' checkout
    _at api-server UserPromptSubmit '"session_title":"checkout"'
    _is api-server '' checkout
}

@test "worktrees of one repository share the project and differ in the name" {
    _repository web-shop
    git -C "$TEST_HOME/web-shop" worktree add -q "$TEST_HOME/trees/checkout-fix"
    git -C "$TEST_HOME/web-shop" worktree add -q -b size "$TEST_HOME/trees/größe = 2"
    _at trees/checkout-fix SessionStart '"source":"startup","session_title":"web-shop · phase 4b"'
    _is web-shop checkout-fix checkout-fix
    _at 'trees/größe = 2' UserPromptSubmit
    _is web-shop 'größe = 2' 'größe = 2'
    _at web-shop UserPromptSubmit
    _is web-shop '' ''
}

@test "a submodule is a project of its own, a bare repository loses its .git, a hidden one takes its folder's name" {
    _repository web-shop; _repository lib
    git -C "$TEST_HOME/web-shop" -c protocol.file.allow=always submodule add -q "$TEST_HOME/lib" vendor/icons
    git clone -q --bare "$TEST_HOME/web-shop" "$TEST_HOME/api-server.git"
    git -C "$TEST_HOME/api-server.git" worktree add -q "$TEST_HOME/trees/hotfix"
    git clone -q --bare "$TEST_HOME/web-shop" "$TEST_HOME/notes/.bare"
    git -C "$TEST_HOME/notes/.bare" worktree add -q "$TEST_HOME/notes/draft"
    _at web-shop/vendor/icons SessionStart '"source":"startup"'
    _is icons '' ''
    _at api-server.git UserPromptSubmit
    _is api-server '' ''
    _at trees/hotfix UserPromptSubmit
    _is api-server hotfix hotfix
    _at notes/draft UserPromptSubmit
    _is notes draft draft
}

@test "without a repository: the folder's own name, and ~ at home" {
    mkdir -p "$TEST_HOME/recipes"
    _at . SessionStart '"source":"startup"'
    _is '~' '' ''
    _at recipes UserPromptSubmit
    _is recipes '' ''
    # A home folder that is a repository itself (dotfiles) is still home
    git init -q "$TEST_HOME"
    _at . UserPromptSubmit
    _is '~' '' ''
}

@test "a rename shows at the next prompt, of a name with a dot in the middle only its last part" {
    _repository web-shop
    _at web-shop SessionStart '"source":"startup","session_title":"first name"'
    _is web-shop '' 'first name'
    _at web-shop UserPromptSubmit '"session_title":"web-shop · checkout · phase 4b"'
    _at web-shop PostToolUse '"tool_name":"Bash"'
    _is web-shop '' 'phase 4b'
    _at web-shop UserPromptSubmit
    _is web-shop '' ''
}

@test "a new session starts afresh, an overtaken start changes nothing, a compaction keeps all" {
    _repository web-shop; _repository api-server; mkdir "$TEST_HOME/scratch"
    local now=$(( $(date +%s) * 1000 ))
    FIXTURE_MS=$(( now + 200 )) _at web-shop UserPromptSubmit '"session_title":"checkout"'
    FIXTURE_MS=$(( now + 100 )) _at api-server SessionStart '"source":"startup"'
    _is web-shop '' checkout
    FIXTURE_MS=$(( now + 300 )) _at scratch SessionStart '"source":"compact"'
    _is web-shop '' checkout
    FIXTURE_MS=$(( now + 400 )) _at scratch SessionStart '"source":"resume"'
    _is scratch '' ''
}

@test "a prompt that a newer hook has overtaken still hands on its facts" {
    _repository web-shop; _repository api-server
    _at web-shop SessionStart '"source":"startup"'
    touch "$RUNTIME_DIR/fixture-stale"
    _at api-server UserPromptSubmit '"session_title":"checkout"'
    rm "$RUNTIME_DIR/fixture-stale"
    _is api-server '' checkout
}

@test "a spec takes the name's place, also in a worktree, with its progress; without one the name stays" {
    _repository web-shop
    git -C "$TEST_HOME/web-shop" worktree add -q "$TEST_HOME/trees/checkout-fix"
    _spec() {
        _core 'tavs_facts_load; tavs_spec_load; printf "%s|%s|%s|%s" "$_TAVS_FACT_PROJECT" "$_TAVS_FACT_WORKTREE" "$_TAVS_FACT_NAME" "$_TAVS_FACT_PROGRESS"'
    }
    _at web-shop UserPromptSubmit '"session_title":"web-shop · phase 4b"'
    [ "$(_spec)" = "web-shop||phase 4b|" ]
    # A file from before claude-statusband knew the spec, then one without a spec
    _signal 600
    [ "$(_spec)" = "web-shop||phase 4b|" ]
    _signal 600 "" "" "" ""
    [ "$(_spec)" = "web-shop||phase 4b|" ]
    _signal 600 "" "" nightly-import 5b.M/11
    [ "$(_spec)" = "web-shop||nightly-import|[5b.M/11]" ]
    # A spec without a status table, and one whose folder and file only say "spec"
    _signal 600 "" "" nightly-import ""
    [ "$(_spec)" = "web-shop||nightly-import|" ]
    _signal 600 "" "" "" 3/6
    [ "$(_spec)" = "web-shop||phase 4b|[3/6]" ]
    # A finished one only while its final checkpoint stands: afterwards the session works on something else
    _signal 600 final "" nightly-import fin
    [ "$(_spec)" = "web-shop||nightly-import|[fin]" ]
    _signal 600 "" "" nightly-import fin
    [ "$(_spec)" = "web-shop||phase 4b|" ]
    # A control character ends up in no title
    _signal 600 "" "" $'nightly\033]0;x' $'3\0076'
    [ "$(_spec)" = "web-shop||phase 4b|" ]
    _at trees/checkout-fix UserPromptSubmit
    _signal 600 "" "" nightly-import 3/6
    [ "$(_spec)" = "web-shop|checkout-fix|nightly-import|[3/6]" ]
    # Without phases the worktree's folder says more
    _signal 600 "" "" nightly-import ""
    [ "$(_spec)" = "web-shop|checkout-fix|checkout-fix|" ]
}

@test "the usage: tokens in thousands behind the food icon, from the signal file or the transcript, empty without data" {
    local text='tavs_usage_load; printf "%s" "$_TAVS_USAGE"'
    [ "$(_core "$text")" = "" ]
    printf '{"type":"assistant","message":{"model":"m","usage":{"input_tokens":2,"cache_creation_input_tokens":98,"cache_read_input_tokens":49900}}}\n' \
        > "$TEST_HOME/talk.jsonl"
    [ "$(TAVS_TRANSCRIPT_PATH="$TEST_HOME/talk.jsonl" _core "$text")" = "$(_core 'printf "%s" "${TAVS_CONTEXT_FOOD_21[5]}"')50k" ]
    _signal 600
    sed -i '' 's/^tokens=.*/tokens=186702/' "$TAVS_CACHE_SIGNAL_DIR/$SESSION.env"
    [ "$(_core "$text")" = "$(_core 'printf "%s" "${TAVS_CONTEXT_FOOD_21[18]}"')187k" ]
    sed -i '' 's/^tokens=.*/tokens=381422/' "$TAVS_CACHE_SIGNAL_DIR/$SESSION.env"
    [ "$(_core "$text")" = "$(_core 'printf "%s" "${TAVS_CONTEXT_FOOD_21[20]}"')381k" ]
}
