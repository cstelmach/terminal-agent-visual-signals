#!/bin/bash
# ==============================================================================
# TAVS Hook Cost Benchmark
# ==============================================================================
# What a whole Claude Code hook costs here and in another checkout, for example main: the adapter, the real helper, the
# title, the board record and the timers, on a real terminal of its own, with a status line's signal file. Each round
# starts the same hook of both checkouts at the same moment, now one first and now the other, so that both meet the same
# load.
#
# "elapsed" is what a session waits for its terminal, and needs a calm Mac. "processor" is the time the hook and its
# processes computed; it hardly depends on the load.
#
# Usage (absolute paths; 50 rounds are the measure of the aligned-titles spec, goal G6):
#   TAVS_TEST_HELPER_BIN=<TAVSApp> tests/run-isolated.sh tests/bench/hook-cost.sh <other checkout> [rounds] [seconds]
# It ends after so many rounds or seconds (50 and 300), whichever comes first, and says how many rounds its numbers are
# from. A round takes 2 to 3 seconds on a calm Mac and 25 at a load of 80.
# ==============================================================================

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")/../.." && pwd)"
if [[ -z "${TAVS_TEST_ROOT:-}" || ! -x "${1:-}/src/agents/claude/trigger.sh" ]]; then
    echo "Usage: tests/run-isolated.sh tests/bench/hook-cost.sh <other checkout> [rounds] [seconds]" >&2
    exit 2
fi

python3 -I - "$HERE" "$1" "${2:-50}" "${3:-300}" <<'PYTHON'
import json, os, pty, statistics, subprocess, sys, time

here, other, rounds, limit = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4])
root = os.environ["TAVS_TEST_ROOT"]
SESSION = "0a1b2c3d-0000-4000-8000-000000000001"
HOOKS = [("session start", "SessionStart", ["reset"], {"source": "startup"}),
         ("prompt", "UserPromptSubmit", ["processing", "new-prompt"], {}),
         ("tool result", "PostToolUse", ["processing"], {"tool_name": "Read"}),
         ("the same again", "PostToolUse", ["processing"], {"tool_name": "Read"}),
         ("turn's end", "Stop", ["complete"], {"background_tasks": []})]


def environment(name, terminal):
    base = f"{root}/{name}"
    env = dict(os.environ, HOME=base + "/home", TAVS_RUNTIME_DIR=base + "/run", TAVS_TMP_DIR=base + "/state",
               XDG_RUNTIME_DIR=base + "/xdg", TAVS_CACHE_SIGNAL_DIR=base + "/signal", TTY_DEVICE=terminal,
               TAVS_ORGANIZER_SWITCH=base + "/no-organizer")
    env.pop("_TAVS_TMP_DIR", None)
    for folder in ("home/.tavs", "run", "state", "xdg", "signal", "web-shop"):
        os.makedirs(f"{base}/{folder}", 0o700, exist_ok=True)
    with open(base + "/home/.tavs/user.conf", "w") as file:
        file.write('TAVS_TITLE_MODE="full"\nTAVS_TITLE_PRESET="none"\n'
                   'TAVS_TITLE_FORMAT="{FACE} {CACHE} {AGENTS} {SESSION_ICON} {CONTEXT_PCT} {BASE}"\n')
    with open(f"{base}/signal/{SESSION}.env", "w") as file:
        file.write(f"v=1\nsession={SESSION}\nexpires={int(time.time()) + 3500}\nttl=1h\ntokens=1000\nkeep=0\n"
                   f"keep_text=\nrest=0\ncheckpoint=\nwritten={int(time.time() * 1000)}\n")
    return env, base


def fire(checkouts, event, arguments, extra, number=0):
    """The hook of each checkout, started together: seconds elapsed and computed, by checkout."""
    started, result = {}, {}
    for name in sorted(checkouts, reverse=bool(number % 2)):
        path, env, base = checkouts[name]
        text = json.dumps({"session_id": SESSION, "cwd": base + "/web-shop", "hook_event_name": event, **extra})
        with open(base + "/payload", "w") as file:
            file.write(text)
        with open(base + "/payload") as payload, open(base + "/errors", "a") as errors:
            process = subprocess.Popen(["/bin/bash", path + "/src/agents/claude/trigger.sh", *arguments], env=env,
                                       cwd=base + "/web-shop", stdin=payload, stdout=errors, stderr=errors)
        started[process.pid] = (name, time.monotonic())
    while started:
        pid, _, usage = os.wait4(-1, 0)
        if pid in started:
            name, begin = started.pop(pid)
            result[name] = (time.monotonic() - begin, usage.ru_utime + usage.ru_stime)
    return result


def measure():
    terminal = os.ttyname(0)
    checkouts = {name: (path, *environment(name, terminal)) for name, path in (("here", here), ("other", other))}
    times = {hook[0]: {"here": [], "other": []} for hook in HOOKS}
    begin = time.monotonic()
    for number in range(rounds + 1):
        for title, event, arguments, extra in HOOKS:
            for name, pair in fire(checkouts, event, arguments, extra, number).items():
                if number:  # the first round only fills the caches
                    times[title][name].append(pair)
        if number and time.monotonic() - begin > limit:
            break
    record = f"{root}/here/home/.cache/tavs/board/{os.path.basename(terminal)}.env"
    recorded = os.path.exists(record)
    fire(checkouts, "SessionEnd", ["reset", "session-end"], {"reason": "other"})
    with open(root + "/hook-cost.json", "w") as file:
        json.dump({"times": times, "recorded": recorded}, file)


pid, terminal = pty.fork()
if pid == 0:
    try:
        measure()
    finally:
        os._exit(0)
try:
    while os.read(terminal, 65536):
        pass
except OSError:
    pass
os.waitpid(pid, 0)
with open(root + "/hook-cost.json") as file:
    result = json.load(file)
if not result["recorded"]:
    sys.exit("No board record was written here, so its cost is not in these numbers.")
done = len(result["times"][HOOKS[0][0]]["here"])
print(f"{'median of ' + str(done):16} {'elapsed, ms':>28} {'processor, ms':>28}")
print(f"{'':16} {'here':>8} {'other':>8} {'more':>10} {'here':>8} {'other':>8} {'more':>10}")
for title, times in result["times"].items():
    line = f"{title:16}"
    for kind in (0, 1):
        mine, theirs = ([pair[kind] * 1000 for pair in times[name]] for name in ("here", "other"))
        more = statistics.median(a - b for a, b in zip(mine, theirs))
        line += f" {statistics.median(mine):8.0f} {statistics.median(theirs):8.0f} {more:+10.1f}"
    print(line)
PYTHON
