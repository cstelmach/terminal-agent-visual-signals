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
    elif scenario == "flash":
        failed = start("error")
        while " tool_error " not in (root / "state/state").read_text():
            time.sleep(0.01)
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

@test "a hook that the grace period refuses leaves the lost colour of the hook before it to that one's repeat" {
    _terminal refused 🟠
    [[ "$output" =~ \ 🔴\ bell\ 11\;#473D2F\ 🟠$ ]]
}

@test "a subagent's end while others run brings back the working colour that was lost before it" {
    _terminal title-only 🔀
    [[ "${output##*🔴 bell}" == *"11;#"* && "${output##*🔴 bell}" == *🔀 ]]
}

@test "a failed tool's colour goes although another tool's result came right after it" {
    _terminal flash 🟠
    [[ "$output" =~ \ ❌\ 11\;#473D2F\ 🟠$ ]]
}

@test "a terminal whose target record is gone is painted by its next hook" {
    _terminal orphan 🟢
    [[ "$output" =~ \ 11\;#[0-9A-F]+\ 🟢\ bell$ ]]
}
