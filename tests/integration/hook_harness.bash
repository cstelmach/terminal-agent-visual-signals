# Shared by the hook tests: fires a Claude Code hook as Claude Code does (the routes of hooks/hooks.json, the
# Claude adapter, core trigger.sh) and records what TAVS renders. The stand-in helper reads the hook's JSON with
# the real intake (portable_metadata.decode_intake); it writes no terminal.
#
#   _fire <event> [extra JSON fields]  every command routed for the event, e.g. _fire Stop '"background_tasks":[]'
#   _title, _bg                        the last title and the last background rendered
#   FIXTURE_MS                         the hook's delivery time in milliseconds (default: now)
#   FIXTURE_CWD                        the session's folder at this hook (default: $TEST_HOME/web-shop)
#   FIXTURE_ROUTES                     the hooks.json whose routes the session loaded (default: hooks/hooks.json)
#   FIXTURE_NESTED=1                   the hook's own agent has no terminal and runs inside another session's
#   FIXTURE_PID                        the agent's process (default: 4242, which nobody has to have)
#   FIXTURE_FRESH=1                    the state before this hook is younger than the grace period of 0.4 s; without it
#                                      it is older, however fast the hooks follow each other here
# With the file $RUNTIME_DIR/fixture-late the next render passes its time limit, or ends with the code the file holds; each
# such render removes the file. While $RUNTIME_DIR/fixture-stuck exists, every render passes its time limit and
# leaves a letter in it. While $RUNTIME_DIR/fixture-refused exists, every render is refused as under a lock or a pause and leaves
# a line in it.
# Files in $RUNTIME_DIR: renders ("background|title" per render), observed (one state per observation), bells.

SESSION="0a1b2c3d-0000-4000-8000-000000000001"

harness_setup() {
    REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
    [[ -n "${TAVS_TEST_ROOT:-}" ]] || return 1
    TEST_HOME=$(mktemp -d "$TAVS_TEST_ROOT/hooks.XXXXXX")
    RUNTIME_DIR="$TEST_HOME/runtime"
    export TAVS_RUNTIME_DIR="$RUNTIME_DIR" TAVS_TMP_DIR="$TEST_HOME/state" XDG_RUNTIME_DIR="$TEST_HOME/xdg"
    unset _TAVS_TMP_DIR
    export TAVS_CACHE_SIGNAL_DIR="$TEST_HOME/signal" FIXTURE_REPO="$REPO_ROOT" FORCE_MODE=dark
    mkdir -p "$TEST_HOME/.tavs" "$TAVS_TMP_DIR" "$XDG_RUNTIME_DIR" "$RUNTIME_DIR" "$TAVS_CACHE_SIGNAL_DIR" "$TEST_HOME/web-shop"
    chmod 700 "$TAVS_TMP_DIR"
    TTY_FILE=$(mktemp "$TEST_HOME/tty.XXXXXX")
    export TAVS_TEST_HELPER_BIN="$TEST_HOME/helper"
    cat > "$TAVS_TEST_HELPER_BIN" <<'HELPER'
#!/bin/bash
case "$1" in
    --validate-config)
        if [[ "$2" == --managed-output-capabilities ]]; then printf 'tavs-managed-output-schema=1\n'
        else printf 'tavs-organizer-schema=1\n'; fi ;;
    --organizer-context) printf '{"observedAt":%s.5,"producer":{"pid":4242,"startSeconds":1798390000}}' "$(date +%s)" | base64 ;;
    --organizer-intake)
        python3 -I -c '
import os, sys, time
sys.path.insert(0, os.environ["FIXTURE_REPO"] + "/src/core")
from portable_metadata import decode_intake
fields = decode_intake(sys.stdin.buffer.read(), "claude")[0]
fields.update(TAVS_HOOK_NESTED=os.environ.get("FIXTURE_NESTED", ""), TAVS_AGENT_PID=os.environ.get("FIXTURE_PID", "4242"), TAVS_AGENT_STARTED="1798390000",
              TAVS_DELIVERED_MS=os.environ.get("FIXTURE_MS") or str(int(time.time() * 1000)),
              TAVS_ORGANIZER_CONTEXT="fixture-context", TAVS_ORGANIZER_INTAKE="1")
sys.stdout.write("".join(k + "\0" + v + "\0" for k, v in fields.items()))' ;;
    --organizer-observe) printf '%s\n' "$4" >> "$TAVS_RUNTIME_DIR/observed" ;;
    --managed-check-context) [[ -f "$TAVS_RUNTIME_DIR/fixture-stale" ]] && exit 3; exit 0 ;;
    --managed-render)
        fields=()
        while IFS= read -r -d '' value; do fields+=("$value"); done
        [[ "${#fields[@]}" == 23 ]] || exit 1
        [[ -f "$TAVS_RUNTIME_DIR/fixture-stale" ]] && exit 3
        [[ ! -f "$TAVS_RUNTIME_DIR/fixture-stuck" ]] || { printf x >> "$TAVS_RUNTIME_DIR/fixture-stuck"; exit 1; }
        [[ ! -f "$TAVS_RUNTIME_DIR/fixture-refused" ]] || { echo 4 >> "$TAVS_RUNTIME_DIR/fixture-refused"; exit 4; }
        if [[ -f "$TAVS_RUNTIME_DIR/fixture-late" ]]; then
            code=$(cat "$TAVS_RUNTIME_DIR/fixture-late"); rm "$TAVS_RUNTIME_DIR/fixture-late"; exit "${code:-1}"
        fi
        [[ "${fields[22]}" == 1 ]] && printf 'bell\n' >> "$TAVS_RUNTIME_DIR/bells"
        printf '%s|%s\n' "${fields[0]}" "${fields[19]}" >> "$TAVS_RUNTIME_DIR/renders"
        printf 'rendered\n' ;;
    --managed-forced-reset)
        python3 -I -c 'import os, sys; sys.path.insert(0, os.environ["FIXTURE_REPO"] + "/src/core")
from portable_render import _safe_text; _safe_text(sys.argv[1], 512)' "$6" 2>/dev/null || exit 1
        printf 'forced-reset|%s\n' "$6" >> "$TAVS_RUNTIME_DIR/renders" ;;
    *) exit 1 ;;
esac
HELPER
    chmod +x "$TAVS_TEST_HELPER_BIN"
}

# A real terminal of the test's own (TTY_FILE), for what TAVS does only for a /dev/ttysNNN. Nothing ever writes to it.
harness_terminal() {
    python3 -I -c 'import os, pty, time; m, s = pty.openpty(); print(os.ttyname(s), flush=True); time.sleep(900)' \
        > "$TEST_HOME/terminal" 3>&- 2>/dev/null &
    TERMINAL_PID=$!
    _until 100 test -s "$TEST_HOME/terminal" || return 1
    TTY_FILE=$(cat "$TEST_HOME/terminal")
}

# Ends every timer the hooks left: a background process holds Bats's fd 3 and keeps the run waiting.
harness_teardown() {
    local pid
    for pid in $(awk '{ print $1 }' "$TAVS_TMP_DIR"/timers.* 2>/dev/null); do kill "$pid" 2>/dev/null || true; done
    [[ -z "${TERMINAL_PID:-}" ]] || kill "$TERMINAL_PID" 2>/dev/null || true
}

# _conf <eye mode> [more lines]: a user.conf with the compact face and a format that shows every part tested here
_conf() {
    printf '%s\n' 'TAVS_TITLE_MODE="full"' 'TAVS_TITLE_PRESET="none"' 'TAVS_IDENTITY_MODE="off"' \
        "TAVS_COMPACT_CONTEXT_EYE=\"$1\"" 'TAVS_TITLE_FORMAT="{FACE} {CACHE} {CHECKPOINT} {AGENTS} {SESSION_ID} {BASE}"' \
        "${@:2}" > "$TEST_HOME/.tavs/user.conf"
}

# _signal <seconds left> [checkpoint] [written, ms] [spec] [progress]: claude-statusband's file for this session, a small
# context; without the last two as an older version writes it
_signal() {
    {
        printf 'v=1\nsession=%s\nexpires=%s\nttl=1h\ntokens=1000\nkeep=0\nkeep_text=\nrest=0\ncheckpoint=%s\n' \
            "$SESSION" "$(( $1 > 0 ? $(date +%s) + $1 : 0 ))" "${2:-}"
        (( $# < 5 )) || printf 'spec=%s\nprogress=%s\n' "$4" "$5"
        printf 'written=%s\n' "${3:-$(( $(date +%s) * 1000 ))}"
    } > "$TAVS_CACHE_SIGNAL_DIR/$SESSION.env"
}

# The commands hooks.json routes for an event and its matcher value, without the path, one per line
_routes() {
    jq -r --arg e "$1" '.hooks[$e][]? | [(.matcher // "*"), (.hooks[].command | sub("^.*trigger.sh "; ""))] | @tsv' \
        "${FIXTURE_ROUTES:-$REPO_ROOT/hooks/hooks.json}" | while IFS=$'\t' read -r matcher command; do
        case "$matcher" in
            '*') ;;
            '.+') [[ -n "$2" ]] || continue ;;
            '^(?!AskUserQuestion$).*') [[ "$2" != AskUserQuestion ]] || continue ;;
            *) [[ "$2" == "$matcher" ]] || continue ;;
        esac
        printf '%s\n' "$command"
    done
}

_age_state() {
    local db="$TAVS_TMP_DIR/state" time=1
    [[ -f "$db" ]] || return 0
    [[ "${FIXTURE_FRESH:-}" != 1 ]] || time=$(( ($(date +%s) + 600) * 1000 ))
    awk -v t="${TTY_FILE//\//_}" -v ms="$time" '$1 == t { $4 = ms } { print }' "$db" > "$db.aged" && mv "$db.aged" "$db"
}

_fire() {
    local event="$1" extra="${2:-}" value="" command
    _age_state
    local field re='^$' folder="${FIXTURE_CWD:-$TEST_HOME/web-shop}"
    case "$event" in
        PermissionRequest|PreToolUse|PostToolUse|PostToolUseFailure) field=tool_name ;;
        Notification) field=notification_type ;;
        SubagentStart|SubagentStop) field=agent_type ;;
        PreCompact) field=trigger ;;
        *) field="" ;;
    esac
    if [[ -n "$field" ]]; then
        re="\"$field\":\"([^\"]*)\""
        [[ "$extra" =~ $re ]] && value="${BASH_REMATCH[1]}"
    fi
    while IFS= read -r command; do
        printf '{"session_id":"%s","cwd":"%s","hook_event_name":"%s"%s}' "${FIXTURE_SESSION:-$SESSION}" "$folder" \
            "$event" "${extra:+,$extra}" | (cd "$folder" && HOME="$TEST_HOME" CFFIXED_USER_HOME="$TEST_HOME" \
            ZDOTDIR="$TEST_HOME" TTY_DEVICE="$TTY_FILE" /bin/bash "$REPO_ROOT/src/agents/claude/trigger.sh" $command 3>&- 2>> "$TEST_HOME/stderr")
    done < <(_routes "$event" "$value")
    return 0
}

_title() { awk -F'|' '$2 != "" { t = $2 } END { print t }' "$RUNTIME_DIR/renders"; }
_bg() { awk -F'|' '$1 != "" { b = $1 } END { print b }' "$RUNTIME_DIR/renders"; }
_state() { awk -v t="${TTY_FILE//\//_}" '$1 == t { print $2 }' "$TAVS_TMP_DIR/state" | tail -1; }
_count() { cat "$RUNTIME_DIR/$1" 2>/dev/null | wc -l | tr -d ' '; }

# _until <tenths of a second> <command>: waits until it succeeds
_until() {
    local tenths="$1" i=0; shift
    until "$@"; do (( i++ >= tenths )) && return 1; sleep 0.1; done
}

# The two eyes of the last title, and an assertion that names what it found
_eyes() { local t; t=$(_title); t="${t#*[}"; printf '%s' "${t%%]*}"; }
_shows() { [[ "$(_eyes)" == "$1" ]] || { echo "eyes '$(_eyes)', wanted '$1' ($2)"; tail -4 "$RUNTIME_DIR/renders"; return 1; }; }
# _leaves <event> [JSON]: the hook neither paints nor publishes an observation
_leaves() {
    local renders observed
    renders=$(_count renders) observed=$(_count observed)
    _fire "$@"
    [[ "$(_count renders)" == "$renders" && "$(_count observed)" == "$observed" ]] \
        || { echo "$* touched the terminal"; tail -3 "$RUNTIME_DIR/renders"; return 1; }
}
_subagents() { cat "$XDG_RUNTIME_DIR"/tavs/subagent-count.* "$TEST_HOME"/.cache/tavs/subagent-count.* 2>/dev/null | head -1; }
# The colours TAVS resolves for this configuration: question's, permission's, subagent's, complete's
_colours() {
    IFS='|' read -r QUESTION PERMISSION SUBAGENT COMPLETE < <(HOME="$TEST_HOME" TAVS_AGENT=claude TTY_DEVICE="$TTY_FILE" \
        /bin/bash -c 'source "$1/theme-config-loader.sh"; printf "%s|%s|%s|%s\n" "$COLOR_PERMISSION_QUESTION" "$COLOR_PERMISSION" "$COLOR_SUBAGENT" "$COLOR_COMPLETE"' _ "$REPO_ROOT/src/core" 2>/dev/null)
    [[ -n "$QUESTION" && "$QUESTION" != "$PERMISSION" && -n "$SUBAGENT" && "$COMPLETE" == '#'* ]]
}
