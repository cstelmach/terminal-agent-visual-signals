#!/usr/bin/env bats

setup() {
    [[ -n "${TAVS_TEST_ROOT:-}" && -x "${TAVS_TEST_HELPER_BIN:-}" ]] || return 1
    REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
    TEST_DIR=$(mktemp -d "$TAVS_TEST_ROOT/sync.XXXXXX")
    TEST_DIR=$(cd "$TEST_DIR" && pwd)
    export HOME="$TEST_DIR/home" CFFIXED_USER_HOME="$TEST_DIR/home" ZDOTDIR="$TEST_DIR/home"
    export TAVS_RUNTIME_DIR="$TEST_DIR/runtime" TAVS_TMP_DIR="$TEST_DIR/state" _TAVS_TMP_DIR="$TEST_DIR/state"
    export XDG_RUNTIME_DIR="$TEST_DIR/xdg" XDG_CONFIG_HOME="$TEST_DIR/config"
    # Sync honours CLAUDE_CONFIG_DIR; never let it point at a real account during tests.
    unset CLAUDE_CONFIG_DIR
    CACHE="$HOME/.claude/plugins/cache/terminal-agent-visual-signals/tavs/3.0.0"
    MARKET="$HOME/.claude/plugins/marketplaces/terminal-agent-visual-signals"
    FILES=(tavs src/agents/claude/trigger.sh src/agents/codex/trigger.sh
        src/agents/gemini/trigger.sh src/agents/gemini/hooks.json src/agents/codex/hooks.json
        src/agents/claude/hooks.json hooks/hooks.json src/shell/tavs-shellrc.sh
        src/install/install-codex.sh src/install/install-gemini.sh src/install/install.sh)
    local target file
    for target in "$CACHE" "$MARKET"; do
        mkdir -p "$target/src/core" "$target/src/cli" "$target/src/themes"
        for file in "${FILES[@]}" src/core/trigger.sh; do
            mkdir -p "$(dirname "$target/$file")"
            printf 'stale\n' > "$target/$file"
            chmod 644 "$target/$file"
        done
    done
    mkdir -p "$HOME/.tavs" "$HOME/.codex" "$TAVS_RUNTIME_DIR" "$TAVS_TMP_DIR"
    printf 'user preferences 43\n' > "$HOME/.tavs/user.conf"
    printf 'saved schedule 43\n' > "$HOME/.tavs/schedule.json"
    printf 'saved lock 43\n' > "$TAVS_RUNTIME_DIR/lock.state"
    printf 'old installed shellrc\n' > "$HOME/.tavs/shellrc"
}

sync_fixture() {
    run bash "$REPO_ROOT/tavs" sync
    [ "$status" -eq 0 ]
}

@test "sync copies connected entry points into both existing installations" {
    sync_fixture
    local target file
    for target in "$CACHE" "$MARKET"; do
        for file in "${FILES[@]}" src/core/organizer-state.sh src/core/visual-restrictions-state.sh \
            src/core/helper-selection.sh src/core/portable_metadata.py src/cli/cmd-recover.sh \
            src/agents/claude/statusline-bridge.sh; do
            cmp "$REPO_ROOT/$file" "$target/$file"
        done
        # Nothing of these folders may be forgotten
        while IFS= read -r file; do
            cmp "$REPO_ROOT/$file" "$target/$file"
        done < <(cd "$REPO_ROOT" && find src/core src/cli src/config src/wizard src/shell src/install \
            -type f ! -name '*.pyc' ! -name '*.md')
        for file in tavs src/agents/claude/trigger.sh src/agents/codex/trigger.sh \
            src/agents/gemini/trigger.sh src/core/trigger.sh src/install/install-gemini.sh src/install/install.sh; do
            [ -x "$target/$file" ]
        done
        run "$target/tavs" recover --help
        [ "$status" -eq 0 ]
        [[ "$output" == *'tavs recover --resume'* ]]
    done
    cmp "$REPO_ROOT/src/shell/tavs-shellrc.sh" "$HOME/.tavs/shellrc"
    cmp "$REPO_ROOT/src/core/helper-selection.sh" "$HOME/.tavs/shell-helper/helper-selection.sh"
    cmp "$REPO_ROOT/src/core/portable_helper.py" "$HOME/.tavs/shell-helper/portable_helper.py"
    [ "$(cat "$HOME/.tavs/user.conf")" = 'user preferences 43' ]
    [ "$(cat "$HOME/.tavs/schedule.json")" = 'saved schedule 43' ]
    [ "$(cat "$TAVS_RUNTIME_DIR/lock.state")" = 'saved lock 43' ]
}

@test "a hook that is reading a script during the sync keeps the file it opened" {
    printf 'stale\n' > "$CACHE/src/core/portable_helper.py"
    exec 8< "$CACHE/src/core/trigger.sh" 7< "$MARKET/src/agents/claude/trigger.sh" \
        6< "$CACHE/src/core/portable_helper.py" 5< "$HOME/.tavs/shellrc"
    sync_fixture
    [ "$(cat <&8)" = stale ]
    [ "$(cat <&7)" = stale ]
    [ "$(cat <&6)" = stale ]
    [ "$(cat <&5)" = 'old installed shellrc' ]
    exec 8<&- 7<&- 6<&- 5<&-
    [ -z "$(find "$CACHE" "$MARKET" "$HOME/.tavs" -name '*.tavs-new.*')" ]
}

@test "sync publishes modules before the scripts that need them and the hook routes last" {
    mkdir -p "$TEST_DIR/bin"
    cat > "$TEST_DIR/bin/mv" <<MOVE
#!/bin/bash
printf '%s\\n' "\${@: -1}" >> "$TEST_DIR/order"
exec /bin/mv "\$@"
MOVE
    chmod +x "$TEST_DIR/bin/mv"
    PATH="$TEST_DIR/bin:$PATH" sync_fixture
    python3 - "$TEST_DIR/order" "$CACHE" "$MARKET" <<'PY'
import sys
from pathlib import Path
lines = Path(sys.argv[1]).read_text().splitlines()
for target in (str(Path(p).resolve()) for p in sys.argv[2:]):
    order = [line[len(target) + 1:] for line in lines if line.startswith(target + "/")]
    trigger = order.index("src/core/trigger.sh")
    modules = [i for i, f in enumerate(order) if f.startswith(("src/core/", "src/config/")) and i != trigger]
    adapters = [i for i, f in enumerate(order) if f.startswith("src/agents/") and f.endswith("/trigger.sh")]
    assert max(modules) < trigger < min(adapters), order
    helper = order.index("src/core/portable_helper.py")
    assert all(order.index(f) <= helper for f in order if f.startswith("src/core/portable_")), order
    assert max(adapters) < order.index("src/agents/claude/hooks.json"), order
    assert order[-1] == "hooks/hooks.json", order[-3:]
PY
}

@test "a sync started from a plugin copy is refused and changes no other copy" {
    sync_fixture
    printf 'newer\n' > "$MARKET/src/core/trigger.sh"
    run bash "$CACHE/tavs" sync
    [ "$status" -ne 0 ]
    [[ "$output" == *"plugin copy"* ]]
    [ "$(cat "$MARKET/src/core/trigger.sh")" = newer ]
}

# Create stale cache + marketplace installations under another Claude config dir.
stale_account() {
    local config_dir="$1" target file
    for target in "$config_dir/plugins/cache/terminal-agent-visual-signals/tavs/3.0.0" \
        "$config_dir/plugins/marketplaces/terminal-agent-visual-signals"; do
        mkdir -p "$target/src/core" "$target/src/cli"
        for file in "${FILES[@]}" src/core/trigger.sh; do
            mkdir -p "$(dirname "$target/$file")"
            printf 'stale\n' > "$target/$file"
            chmod 644 "$target/$file"
        done
    done
}

@test "sync updates every Claude account that has TAVS installed" {
    stale_account "$HOME/.claude-team"
    sync_fixture
    local target file
    for target in "$CACHE" "$MARKET" \
        "$HOME/.claude-team/plugins/cache/terminal-agent-visual-signals/tavs/3.0.0" \
        "$HOME/.claude-team/plugins/marketplaces/terminal-agent-visual-signals"; do
        for file in "${FILES[@]}" src/core/trigger.sh src/core/terminal-osc-sequences.sh; do
            cmp "$REPO_ROOT/$file" "$target/$file"
        done
        [ -x "$target/src/agents/claude/trigger.sh" ]
        [ -x "$target/src/core/trigger.sh" ]
    done
}

@test "sync leaves Claude config dirs without TAVS untouched" {
    mkdir -p "$HOME/.claude-other/plugins/cache"
    sync_fixture
    [ ! -e "$HOME/.claude-other/plugins/cache/terminal-agent-visual-signals" ]
    [ ! -e "$HOME/.claude-other/plugins/marketplaces" ]
}

@test "sync counts an account reached through CLAUDE_CONFIG_DIR or a symlink once" {
    stale_account "$HOME/.claude-team"
    ln -s "$HOME/.claude-team" "$HOME/.claude-alias"
    CLAUDE_CONFIG_DIR="$HOME/.claude-team" sync_fixture
    [ "$(grep -c 'To:.*claude-team/plugins/cache' <<< "$output")" -eq 1 ]
    [ "$(grep -c 'To:.*claude-team/plugins/marketplaces' <<< "$output")" -eq 1 ]
    [ "$(grep -c 'To:' <<< "$output")" -eq 4 ]
}

@test "copied CLI recovery uses the explicit native helper and private fixture scope" {
    sync_fixture
    export TAVS_SESSIONS_TEST_ROOT="$TEST_DIR"
    export TAVS_SESSIONS_TEST_FIXTURE="$TEST_DIR/catalogue.json" TAVS_SESSIONS_TEST_TARGETS='[]'
    printf '{}\n' > "$TAVS_SESSIONS_TEST_FIXTURE"
    run "$CACHE/tavs" recover
    [ "$status" -eq 1 ]
    [[ "$output" == *'"stateSaved":true'* && "$output" == *'"status":"failed"'* ]]
    grep -q '^SUSPENDED="true"$' "$HOME/.tavs/visual-restrictions.state"
    run "$CACHE/tavs" recover --resume
    [ "$status" -eq 1 ]
    grep -q '^SUSPENDED="false"$' "$HOME/.tavs/visual-restrictions.state"
}

@test "copied portable lock CLI keeps its transaction dependency and preserves longer locks" {
    sync_fixture
    local target
    for target in "$CACHE" "$MARKET"; do
        run env TAVS_RUNTIME_DIR="$TEST_DIR/portable-runtime" /bin/bash -p -c '
export TAVS_ROOT="$1" CLI_DIR="$1/src/cli"
source "$CLI_DIR/cmd-lock.sh"
uname(){ printf "Linux\n"; }
pgrep(){ return 1; }
_tavs_challenge_verify(){ return 0; }
cmd_lock now --for 4h || exit 1
_tavs_lock_read || exit 1
first="$_LS_LOCK_UNTIL"
cmd_lock now --for 1h || exit 1
_lock_unlock --for 15m || exit 1
_tavs_lock_read || exit 1
[[ "$_LS_LOCK_UNTIL" == "$first" && "$_LS_UNLOCK_UNTIL" -gt 0 ]]
' _ "$target"
        [ "$status" -eq 0 ]
    done
}

@test "copied metadata helper works without an installed native companion" {
    sync_fixture
    local target
    for target in "$CACHE" "$MARKET"; do
        run env TAVS_TEST_HELPER_BIN="$TEST_DIR/missing-helper" bash -c '
source "$1/src/core/organizer-state.sh"
_tavs_organizer_intake claude "$$" || result=$?
[[ "${result:-0}" == 0 && "$TAVS_PERMISSION_MODE" == plan ]]
[[ "$TAVS_SESSION_ID" == copied-43 && "$TAVS_CWD" == /fixture/copied ]]
[[ -n "$TAVS_ORGANIZER_CONTEXT" && "$TAVS_ORGANIZER_INTAKE" == 1 && "$_TAVS_HELPER_BACKEND" == portable ]]
' _ "$target" <<< '{"session_id":"copied-43","cwd":"/fixture/copied","permission_mode":"plan","prompt":"BODY_SENTINEL"}'
        [ "$status" -eq 0 ]
        [ "$output" = '' ]
    done
}

@test "sync delivers every ordinary helper module and copied capability runs independently" {
    sync_fixture
    local target file
    for target in "$CACHE" "$MARKET"; do
        for file in portable_helper.py portable_context.py portable_metadata.py portable_observation.py \
            portable_intent.py portable_records.py portable_record_io.py portable_render.py \
            portable_renderer.py portable_ownership.py portable_policy.py portable_device_writer.py \
            portable_process_identity.py; do
            cmp "$REPO_ROOT/src/core/$file" "$target/src/core/$file"
        done
        [ -x "$target/src/core/portable_helper.py" ]
        run "$target/src/core/portable_helper.py" --validate-config --portable-ordinary-capabilities
        [ "$status" -eq 0 ]
        [ "$output" = 'tavs-portable-ordinary-schema=1' ]
    done
    [ "$(cat "$HOME/.tavs/user.conf")" = 'user preferences 43' ]
    [ "$(cat "$HOME/.tavs/schedule.json")" = 'saved schedule 43' ]
    [ "$(cat "$TAVS_RUNTIME_DIR/lock.state")" = 'saved lock 43' ]
}

@test "copied shell installer keeps a standalone current shellrc and idempotent fences" {
    sync_fixture
    run "$CACHE/tavs" install shell-integration
    [ "$status" -eq 0 ]
    run "$CACHE/tavs" install shell-integration
    [ "$status" -eq 0 ]
    cmp "$REPO_ROOT/src/shell/tavs-shellrc.sh" "$HOME/.tavs/shellrc"
    [ "$(grep -cF '# >>> tavs shell integration >>>' "$HOME/.zshrc")" -eq 1 ]
    run bash --norc -c 'source "$1/src/core/visual-restrictions-state.sh"; _tavs_visual_restrictions_write true' _ "$CACHE"
    [ "$status" -eq 0 ]
    local shell
    for shell in bash zsh; do
        run "$shell" -fc 'source "$HOME/.tavs/shellrc"; _tavs_visual_restrictions_read; printf "%s" "$_TAVS_VISUAL_RESTRICTIONS_STATUS"'
        [ "$status" -eq 0 ]
        [ "$output" = suspended ]
    done
}

@test "copied Codex installer generates direct argv for the copied adapter" {
    sync_fixture
    printf 'model = "fixture"\n' > "$HOME/.codex/config.toml"
    run bash -c 'printf "y\n" | "$1/tavs" install codex' _ "$CACHE"
    [ "$status" -eq 0 ]
    grep -F "notify = [\"bash\", \"$CACHE/src/agents/codex/trigger.sh\", \"complete\"]" "$HOME/.codex/config.toml"
    grep -q '^model = "fixture"$' "$HOME/.codex/config.toml"
}

@test "copied Gemini and unified installers reject failed previews without false success" {
    sync_fixture
    mkdir -p "$HOME/.gemini"
    printf '{invalid\n' > "$HOME/.gemini/settings.json"
    local target
    for target in "$CACHE" "$MARKET"; do
        run /bin/bash -c 'printf "y\n" | /bin/bash "$1/tavs" install gemini' _ "$target"
        [ "$status" -ne 0 ]
        [[ "$output" == *'configuration preview failed.'* && "$output" != *'visual signals installed!'* ]]
        run /bin/bash -c 'printf "y\ny\ny\n" | /bin/bash "$1/src/install/install.sh"' _ "$target"
        [ "$status" -ne 0 ]
        [[ "$output" == *'Some installations failed.'* && "$output" != *'Done.'* ]]
    done
    [ "$(cat "$HOME/.gemini/settings.json")" = '{invalid' ]
    [ ! -e "$HOME/.gemini/settings.json.bak" ]
}

@test "copied adapters forward allowlisted intake with the visual kill switch" {
    sync_fixture
    export TAVS_STATUS=false TAVS_TEST_HELPER_BIN="$TEST_DIR/helper" INTAKE_LOG="$TEST_DIR/intake"
    cat > "$TAVS_TEST_HELPER_BIN" <<'HELPER'
#!/bin/bash
if [[ "$1" == --validate-config ]]; then
    case "$2" in
        --organizer-capabilities) printf 'tavs-organizer-schema=1\n' ;;
        --managed-output-capabilities) printf 'tavs-managed-output-schema=1\n' ;;
        *) exit 1 ;;
    esac
    exit 0
fi
[[ "$1" == --organizer-intake ]] || exit 1
session=$(jq -r '.session_id // .["thread-id"]' < /dev/stdin) || exit 1
[[ "$session" == fixture-43 ]] || exit 1
printf '%s:%s\n' "$2" "$session" >> "$INTAKE_LOG"
printf 'TAVS_ORGANIZER_INTAKE\0%s\0TAVS_ORGANIZER_CONTEXT\0%s\0' 1 fixture-context
HELPER
    chmod +x "$TAVS_TEST_HELPER_BIN"
    run bash -c 'printf "%s" "{\"session_id\":\"fixture-43\"}" | "$1/src/agents/claude/trigger.sh" processing new-prompt' _ "$CACHE"
    [ "$status" -eq 0 ]
    run "$CACHE/src/agents/codex/trigger.sh" complete '{"type":"agent-turn-complete","thread-id":"fixture-43"}'
    [ "$status" -eq 0 ]
    [ "$(cat "$INTAKE_LOG")" = $'claude:fixture-43\ncodex:fixture-43' ]
}

@test "sync propagates a required copy failure instead of reporting success" {
    mkdir -p "$TEST_DIR/bin"
    cat > "$TEST_DIR/bin/cp" <<'COPY'
#!/bin/bash
case "$1" in */src/agents/codex/trigger.sh) printf 'half a scr' > "$2"; exit 43 ;; esac
exec /bin/cp "$@"
COPY
    chmod +x "$TEST_DIR/bin/cp"
    run env PATH="$TEST_DIR/bin:$PATH" bash "$REPO_ROOT/tavs" sync
    [ "$status" -ne 0 ]
    [[ "$output" != *'Plugin cache synced'* ]]
    [[ "$output" == *"$CACHE/src/agents/codex/trigger.sh"* ]]
    [ "$(cat "$CACHE/src/agents/codex/trigger.sh")" = stale ]
    [ -z "$(find "$CACHE" "$MARKET" -name '*.tavs-new.*')" ]
}

@test "sync refuses a folder in the place of a file and names it" {
    mkdir -p "$CACHE/src/config/defaults.conf"
    run bash "$REPO_ROOT/tavs" sync
    [ "$status" -ne 0 ]
    [[ "$output" == *"$CACHE/src/config/defaults.conf"* && "$output" != *'Plugin cache synced'* ]]
    [ -z "$(ls -A "$CACHE/src/config/defaults.conf")" ]
}

@test "sync reports portable ordinary support separately from native controls" {
    export TAVS_TEST_HELPER_BIN="$TEST_DIR/missing-helper"
    sync_fixture
    [[ "$output" == *'Portable ordinary helper selected'* ]]
    [[ "$output" != *'Submit a prompt to test'* ]]
    cmp "$REPO_ROOT/src/core/organizer-state.sh" "$CACHE/src/core/organizer-state.sh"
    [ "$(cat "$HOME/.tavs/user.conf")" = 'user preferences 43' ]
}

@test "sync reports unsupported helper output without echoing its contents" {
    export TAVS_TEST_HELPER_BIN="$TEST_DIR/old-helper"
    cat > "$TAVS_TEST_HELPER_BIN" <<'HELPER'
#!/bin/bash
printf 'PROBE_OUTPUT_SENTINEL\n'
HELPER
    chmod +x "$TAVS_TEST_HELPER_BIN"
    sync_fixture
    [[ "$output" == *'Portable ordinary helper selected'* ]]
    [[ "$output" != *PROBE_OUTPUT_SENTINEL* && "$output" != *'Submit a prompt to test'* ]]
}

@test "sync also checks organizer metadata capability and excludes fixture launch keys" {
    export TAVS_TEST_HELPER_BIN="$TEST_DIR/render-only-helper" PROBE_LOG="$TEST_DIR/probes"
    export TAVS_SESSIONS_TEST_ROOT="$TEST_DIR" TAVS_SESSIONS_TEST_FIXTURE="$TEST_DIR/catalogue.json"
    export TAVS_SESSIONS_TEST_TARGETS='[]'
    cat > "$TAVS_TEST_HELPER_BIN" <<'HELPER'
#!/bin/bash
[[ -z "${TAVS_SESSIONS_TEST_ROOT+x}${TAVS_SESSIONS_TEST_FIXTURE+x}${TAVS_SESSIONS_TEST_TARGETS+x}" ]] || exit 43
printf '%s\n' "$2" >> "$PROBE_LOG"
[[ "$1:$2" == --validate-config:--managed-output-capabilities ]] || exit 1
printf 'tavs-managed-output-schema=1\n'
HELPER
    chmod +x "$TAVS_TEST_HELPER_BIN"
    sync_fixture
    [[ "$output" == *'native render/metadata helper unavailable or unsupported'* ]]
    [[ "$(cat "$PROBE_LOG")" == *--organizer-capabilities* ]]
}

@test "copied readers refuse an explicitly missing helper after saving suspension" {
    sync_fixture
    export TAVS_TEST_HELPER_BIN="$TEST_DIR/missing-helper"
    run "$CACHE/tavs" recover
    [ "$status" -eq 1 ]
    [[ "$output" == *'State saved; native recovery helper unavailable'* ]]
    grep -q '^SUSPENDED="true"$' "$HOME/.tavs/visual-restrictions.state"
    run bash -c 'source "$1/src/core/organizer-state.sh"; _tavs_managed_helper' _ "$CACHE"
    [ "$status" -eq 0 ]
    run bash -c 'source "$HOME/.tavs/shellrc"; _tavs_shellrc_managed_helper'
    [ "$status" -eq 0 ]
}

@test "installed helper resources remain usable when both copied plugin roots move offline" {
    sync_fixture
    local file shell
    for file in helper-selection.sh portable_helper.py portable_context.py portable_metadata.py \
        portable_observation.py portable_intent.py portable_records.py portable_record_io.py \
        portable_render.py portable_renderer.py portable_ownership.py portable_policy.py \
        portable_device_writer.py portable_process_identity.py; do
        cmp "$REPO_ROOT/src/core/$file" "$HOME/.tavs/shell-helper/$file"
    done
    mv "$CACHE" "$TEST_DIR/offline-cache"
    mv "$MARKET" "$TEST_DIR/offline-marketplace"
    export TAVS_ROOT="$TEST_DIR/missing-checkout" TAVS_TEST_HELPER_BIN="$TEST_DIR/missing-native"
    for shell in bash zsh; do
        run "$shell" -fc 'source "$HOME/.tavs/shellrc"; _tavs_shellrc_managed_helper; printf "%s" "$_TAVS_HELPER_BACKEND"'
        [ "$status" -eq 0 ]
        [ "$output" = portable ]
    done
}

@test "sync propagates installed helper delivery failure without reporting success" {
    printf 'blocking file\n' > "$HOME/.tavs/shell-helper"
    run bash "$REPO_ROOT/tavs" sync
    [ "$status" -eq 1 ]
    [[ "$output" != *'Plugin cache synced'* ]]
    [ "$(cat "$HOME/.tavs/shellrc")" = 'old installed shellrc' ]
}

@test "sync refuses a linked helper before generic core copying can overwrite its target" {
    ln -s "$HOME/.tavs/user.conf" "$CACHE/src/core/helper-selection.sh"
    run bash "$REPO_ROOT/tavs" sync
    [ "$status" -eq 1 ]
    [ "$(cat "$HOME/.tavs/user.conf")" = 'user preferences 43' ]
    [[ "$output" != *'Plugin cache synced'* ]]
    [[ "$output" == *"$CACHE/src/core/helper-selection.sh"* ]]
}
