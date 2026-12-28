#!/usr/bin/env bats
# What reaches a terminal when hooks overlap or a render passes its time limit: the real adapter and the real portable
# helper on a terminal of the test's own, which records every title and background written to it.

setup() {
    REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
    [[ -n "${TAVS_TEST_ROOT:-}" ]]
    ROOT=$(mktemp -d "$TAVS_TEST_ROOT/delivery.XXXXXX")
    cat > "$ROOT/driver.py" <<'PYTHON'
import fcntl, json, os, pty, re, select, subprocess, sys, time
from pathlib import Path

repo, root, scenario = sys.argv[1], Path(sys.argv[2]), sys.argv[3]
sys.path.insert(0, repo + "/src/core")
from portable_records import key

SESSION = "0a1b2c3d-0000-4000-8000-000000000001"
HOOKS = {"prompt": ("UserPromptSubmit", ["processing", "new-prompt"], {}),
         "tool": ("PostToolUse", ["processing"], {"tool_name": "Read"}),
         "permission": ("PermissionRequest", ["permission", "batch"], {"tool_name": "Bash"}),
         "answer": ("PostToolUse", ["processing"], {"tool_name": "Bash"}),
         "agent-asks": ("PermissionRequest", ["permission", "batch"], {"tool_name": "Bash", "agent_id": "a1"}),
         "compact": ("PreCompact", ["compacting"], {}),
         "agent": ("SubagentStart", ["subagent-start"], {"agent_id": "a1", "agent_type": "Explore"}),
         "agent-end": ("SubagentStop", ["subagent-stop"], {"agent_id": "a1", "agent_type": "Explore"}),
         "error": ("PostToolUseFailure", ["tool_error"], {"tool_name": "Bash"}),
         "stop": ("Stop", ["complete"], {"background_tasks": []}),
         "failed": ("StopFailure", ["complete", "failed"], {})}


def session():
    """The agent: it owns the terminal, fires hooks and says on its last line what it did."""
    env = dict(os.environ, HOME=f"{root}/home", TAVS_RUNTIME_DIR=f"{root}/run", TAVS_TMP_DIR=f"{root}/state",
               XDG_RUNTIME_DIR=f"{root}/xdg", TAVS_CACHE_SIGNAL_DIR=f"{root}/signal", TTY_DEVICE=os.ttyname(0),
               TAVS_ORGANIZER_SWITCH=f"{root}/no-organizer", FORCE_MODE="dark")
    env.pop("_TAVS_TMP_DIR", None)
    for folder in ("home/.tavs", "run/organizer", "state", "xdg", "signal", "web-shop"):
        (root / folder).mkdir(0o700, parents=True, exist_ok=True)
    (root / "home/.tavs/user.conf").write_text(
        'TAVS_TITLE_MODE="full"\nTAVS_TITLE_PRESET="none"\nTAVS_IDENTITY_MODE="off"\nTAVS_FACE_MODE="standard"\n'
        'TAVS_TITLE_FORMAT="{STATUS_ICON} {BASE}"\nTAVS_SPINNER_STYLE="none"\n')

    def start(name):
        event, arguments, extra = HOOKS[name]
        hook = subprocess.Popen(["/bin/bash", repo + "/src/agents/claude/trigger.sh", *arguments], env=env,
                                cwd=root / "web-shop", stdin=subprocess.PIPE, stdout=subprocess.DEVNULL,
                                stderr=open(root / "errors", "a"))
        hook.stdin.write(json.dumps({"session_id": SESSION, "cwd": f"{root}/web-shop", "hook_event_name": event, **extra}).encode())
        hook.stdin.close()
        return hook

    def pinned(seconds):
        """The state row's time put ahead of now, so that a lower state meets its grace period of 0.4 s for certain."""
        table = root / "state/state"
        row = table.read_text().split()
        row[3] = str(int((time.time() + seconds) * 1000))
        table.write_text(" ".join(row) + "\n")

    def held(*names, pin=False):
        """The hooks run while another writer keeps the terminal's lock, longer than any of them may wait."""
        with open(root / "run/organizer" / f"writer-{key(os.ttyname(0))}.lock", "a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            for name in names:
                start(name).wait()
                if pin:
                    pinned(600)

    def signal():
        """The prompt cache file of a status line: with it every hook leaves a timer behind."""
        (root / f"signal/{SESSION}.env").write_text(
            f"v=1\nsession={SESSION}\nexpires={int(time.time()) + 3000}\nttl=1h\ntokens=1000\nkeep=0\nkeep_text=\nrest=0\n"
            f"checkpoint=\nwritten={int(time.time() * 1000)}\n")

    def newer():
        """A hook that started later and has told nobody but the list of started hooks yet."""
        with open(root / "state" / f"hooks.{os.ttyname(0).replace('/', '_')}", "a") as started:
            started.write(f"{int((time.time() + 60) * 1000)}\n")

    def until(true):
        while not true():
            time.sleep(0.01)

    start("prompt").wait()
    if scenario == "parallel":
        hooks = [start("tool") for _ in range(11)] + [start("stop")]
        for hook in hooks:
            hook.wait()
    elif scenario == "late":
        held(sys.argv[4])
    elif scenario == "overtaken":
        held("stop", "permission")
    elif scenario == "refused":
        # The answer to a prompt, then a hook the grace period refuses: the answer's row is put ahead of now for that
        start("permission").wait()
        time.sleep(0.5)
        held("answer", "agent", pin=True)
    elif scenario == "title-only":
        for name in ("agent", "agent", "permission"):
            start(name).wait()
            time.sleep(0.5)
        held("answer", "agent-end")
    elif scenario == "one-bell":
        # The state table is busy all the time, the terminal only until the render is lost; the observation arrives
        signal()
        with open(root / "state/state.lock", "a") as table, \
                open(root / "run/organizer" / f"writer-{key(os.ttyname(0))}.lock", "a") as lock:
            fcntl.flock(table, fcntl.LOCK_EX)
            before = {file: file.read_bytes() for file in (root / "run/organizer").glob("observation-*")}
            hook = start("permission")
            until(lambda: any(file.read_bytes() != content for file, content in before.items()))
            fcntl.flock(lock, fcntl.LOCK_EX)
            until(lambda: "current render unavailable" in (root / "errors").read_text())
            fcntl.flock(lock, fcntl.LOCK_UN)
            hook.wait()
    elif scenario == "counted":
        newer()
        held("stop")
    elif scenario == "restored":
        start("error").wait()
        newer()
        time.sleep(3)
    elif scenario == "asked-and-gone":
        signal()
        for name in ("agent", "agent", "agent-asks"):
            start(name).wait()
            time.sleep(0.5)
        with open(root / "state/state.lock", "a") as table:
            fcntl.flock(table, fcntl.LOCK_EX)
            start("agent-end").wait()
    elif scenario == "compacting":
        signal()
        for name in ("agent", "agent", "agent", "compact", "agent-end", "agent-end"):
            start(name).wait()
            time.sleep(0.5)
    elif scenario == "just-ended":
        running = int(sys.argv[4])
        time.sleep(0.5)  # the prompt's state is protected from lower ones for 0.4 s
        for _ in range(running):
            start("agent").wait()
        # The turn's end is known, but its state is not in the table yet, because its render waits
        turn = root / "state" / f"turn.{os.ttyname(0).replace('/', '_')}"
        with open(root / "run/organizer" / f"writer-{key(os.ttyname(0))}.lock", "a") as lock:
            fcntl.flock(lock, fcntl.LOCK_EX)
            stop = start("stop")
            until(lambda: turn.read_text().split()[4] != "-")
            for _ in range(running):
                start("agent-end").wait()
            stop.wait()
    elif scenario == "flash":
        failed = start("error")
        until(lambda: " tool_error " in (root / "state/state").read_text())
        pinned(0.7)  # over before the error's colour gives way after 1.5 s
        start("tool").wait()
        failed.wait()
        time.sleep(3)
    elif scenario == "orphan":
        for target in (root / "run/organizer").rglob("target.json"):
            target.unlink()
        start("stop").wait()
    (root / "fired").touch()
    time.sleep(60)


pid, terminal = pty.fork()
if pid == 0:
    try:
        session()
    except BaseException as error:
        (root / "crash").write_text(repr(error))
    os._exit(0)
wanted, output, end = sys.argv[-1], b"", time.monotonic() + 50
quiet = None
while time.monotonic() < end and not (root / "crash").exists():
    if select.select([terminal], [], [], 0.2)[0]:
        output += os.read(terminal, 65536)
        quiet = None
    shown = [a or b or b"bell" for a, b, _ in
             re.findall(rb"\x1b\]0;(\S+)[^\x1b]*\x1b\\|\x1b\](11;#\w+|111)\x1b\\|(\x07)", output)]
    if (root / "fired").exists() and wanted.encode() in shown[-2:]:
        # Whatever a late hook or a second painter still writes has three seconds to show itself
        quiet = quiet or time.monotonic()
        if time.monotonic() - quiet > 3:
            break
os.kill(pid, 9)
print(" ".join(item.decode() for item in shown))
PYTHON
}

teardown() {
    local pid
    for pid in $(awk '{ print $1 }' "$ROOT"/state/timers.* 2>/dev/null); do kill "$pid" 2>/dev/null || true; done
}

# _terminal <scenario> [hook] <icon to wait for>: everything the terminal was sent, in order, into $output
_terminal() {
    run python3 "$ROOT/driver.py" "$REPO_ROOT" "$ROOT" "$@"
    echo "$output"; cat "$ROOT/crash" 2>/dev/null || true; sort "$ROOT/errors" | uniq -c | head -5
    [[ "$status" == 0 && ! -e "$ROOT/crash" ]]
}

@test "the end of a turn stands last after 12 hooks at once, each of the others older" {
    _terminal parallel 🟢
    [[ "${output##* 🟢}" != *🟠* && "$output" == *🟢* ]]
}

@test "the end of a turn that could not be written comes as soon as the terminal is free" {
    _terminal late stop 🟢
    # The colour too, not only the title
    [[ "$output" =~ \ 11\;#[0-9A-F]+\ 🟢\ bell$ ]]
}

@test "a permission prompt that could not be written comes as soon as the terminal is free" {
    _terminal late permission 🔴
    [[ "$output" =~ \ 11\;#[0-9A-F]+\ 🔴\ bell$ ]]
}

@test "a lost end of a turn is never written once a newer hook has started, also when that one was lost too" {
    _terminal overtaken 🔴
    [[ "$output" =~ \ 11\;#[0-9A-F]+\ 🔴\ bell$ && "$output" != *🟢* ]]
}

@test "a lost render waits for a terminal that takes nothing for an hour, but not for a session that is gone" {
    # The clock is counted, not waited for: macOS can let a terminal app in the background stand still for long
    run /bin/bash -c 'source "$1/src/core/organizer-state.sh"
        TTY_DEVICE="$2" _TAVS_HELPER_BACKEND=portable
        sleep() { slept=$(( slept + $1 )); }
        _tavs_hook_overtaken() { return 1; }
        _tavs_render_flush() { tries=$(( tries + 1 )); (( slept >= 3600 )) || return 1; _TAVS_RENDER_LOST=0; }
        slept=0 tries=0 _TAVS_RENDER_LOST=1 TAVS_AGENT_PID=$$; _tavs_render_repeat
        echo "open: $? lost=$_TAVS_RENDER_LOST waited=$(( slept >= 3600 )) seldom=$(( tries < 200 ))"
        /usr/bin/true & wait; slept=0 tries=0 _TAVS_RENDER_LOST=1 TAVS_AGENT_PID=$!; _tavs_render_repeat
        echo "gone: $? soon=$(( slept < 300 ))"' _ "$REPO_ROOT" "$ROOT/driver.py"
    echo "$output"
    [[ "$output" == *"open: 0 lost=0 waited=1 seldom=1"*"gone: 3 soon=1" ]]
}

@test "a turn that ended while the terminal took nothing has its whole fade and its clock afterwards" {
    run /bin/bash -c 'for f in theme-config-loader session-state organizer-state terminal-osc-sequences idle-worker-background; do source "$1/src/core/$f.sh"; done
        ENABLE_TITLE_PREFIX=false _TAVS_CHECKPOINT_TINT=""
        sleep() { SECONDS=$(( SECONDS + $1 )); }
        write_session_state() { :; }; check_and_clear_skip_signal() { return 1; }; _tavs_record() { :; }; tavs_cache_load() { :; }; tavs_cache_eval() { :; }
        _tavs_render_repeat() { SECONDS=$(( SECONDS + 1200 )); }
        _tavs_render_flush() { echo "at $(( SECONDS - 1200 )) stage $current_stage"; }
        _tavs_managed_forced_reset() { echo "safety limit"; }
        _tavs_cache_phase() { echo "clock over $2"; }
        SECONDS=0; unified_timer_worker "$2"; echo "after the idle notification:"; SECONDS=0; unified_timer_worker "$2" idle' \
        _ "$REPO_ROOT" "$ROOT/driver.py"
    echo "$output"
    [[ "${output%%after*}" == *"stage 0"*"stage 1"*"stage 6"*"clock over reset"* && "$output" != *safety* ]]
    [[ "${output#*after}" == *"stage 1"*"stage 6"*"clock over reset" && "${output#*after}" != *"stage 0"* ]]
}

@test "a hook that the grace period refuses leaves the lost colour of the hook before it to that one's repeat" {
    _terminal refused 🟠
    [[ "$output" =~ \ 🔴\ bell\ 11\;#473D2F\ 🟠$ ]]
    # It paints nothing, but its subagent runs
    [[ "$(find "$ROOT/xdg" -name 'subagent-count.*' -exec cat {} +)" == 1 ]]
}

@test "a subagent's end while others run brings back the working colour that was lost before it" {
    _terminal title-only 🔀
    [[ "${output##*🔴 bell}" == *"11;#"* && "${output##*🔴 bell}" == *🔀 ]]
}

@test "a failed tool's colour goes although another tool's result came right after it" {
    _terminal flash 🟠
    [[ "$output" =~ \ ❌\ 11\;#473D2F\ 🟠$ ]]
}

@test "a lost permission prompt rings once although the state table is busy" {
    _terminal one-bell 🔴
    [[ "$output" =~ \ 11\;#[0-9A-F]+\ 🔴\ bell && "$output" != *bell*bell* ]]
    # One process repeats it: with a second one it depends on the moment whether the bell rings again
    [[ "$(cat "$ROOT"/state/timers.* | wc -l)" -eq 1 ]]
}

@test "the end of a turn whose observation was lost changes nothing once a newer hook has started" {
    _terminal counted 🟠
    [[ "$output" != *🟢* ]] && grep -q ' processing ' "$ROOT/state/state"
}

@test "a failed tool's colour is not taken back over a newer hook that only the list of started hooks knows" {
    _terminal restored ❌
    [[ "$output" == *❌ ]]
}

@test "a subagent's end takes its permission prompt from the screen although the state table is busy" {
    _terminal asked-and-gone 🔀
    [[ "${output##*🔴}" =~ \ 11\;#[0-9A-F]+\ 🔀$ ]]
}

@test "a compaction keeps its colour when several subagents end meanwhile" {
    _terminal compacting 🔀
    local colours=" ${output#*🔄}"
    [[ "$output" =~ (11\;#[0-9A-F]+)\ 🔄 ]]
    [[ "$colours" == *"${BASH_REMATCH[1]}"* && "${colours//${BASH_REMATCH[1]}/}" != *"11;#"* ]]
}

@test "subagents' ends that come while the turn's end is on its way do not show working" {
    _terminal just-ended 2 🟢
    [[ "${output##*🔀}" != *🟠* && "$output" =~ 🟢\ bell$ ]]
}

@test "a terminal whose target record is gone is painted by its next hook" {
    _terminal orphan 🟢
    [[ "$output" =~ \ 11\;#[0-9A-F]+\ 🟢\ bell$ ]]
}
