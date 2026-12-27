#!/bin/bash
# ==============================================================================
# TAVS CLI — board command
# ==============================================================================
# Usage: tavs board check
#
# Compares the record TAVS keeps per terminal (src/core/board-record.sh) with Claude Code's own list of sessions.
# Read-only.
# ==============================================================================

source "$CLI_DIR/cli-utils.sh"
source "$CLI_DIR/cmd-sync.sh"    # _tavs_claude_config_dirs

cmd_board() {
    case "${1:-}" in
        check) shift ;;
        ""|--help|-h) set -- --help ;;
        *)
            cli_error "Unknown action: $1"
            cli_info "Usage: tavs board check"
            return 2 ;;
    esac
    if [[ "${1:-}" == --help || "${1:-}" == -h ]]; then
        cat <<'HELP'
tavs board - The record TAVS keeps of what each session does

Usage:
  tavs board check    Compare the records with Claude Code's own list

TAVS writes one small file per terminal, ~/.cache/tavs/board/ttysNNN.env. The check asks
"claude agents --json" in every account folder that has TAVS and lists the sessions that
one of the two shows as working or waiting and the other does not. A difference can be a
change in progress, so it counts only when a second look 30 seconds later shows it too.

Listed, but no difference:
  - busy for Claude Code, finished for TAVS: perhaps a background command still runs
  - no record: no hook of that session has written one since the last "tavs sync"

Exit status: 0 no difference, 1 differences, 2 something could not be checked.
HELP
        return 0
    fi
    if [[ $# -ne 0 ]]; then
        cli_error "Usage: tavs board check"
        return 2
    fi

    local need dir folders=()
    for need in claude python3; do
        command -v "$need" >/dev/null && continue
        cli_error "The $need command was not found, so nothing could be checked."
        return 2
    done
    while IFS= read -r dir; do
        [[ ! -d "$dir/plugins/cache/terminal-agent-visual-signals" \
            && ! -d "$dir/plugins/marketplaces/terminal-agent-visual-signals" ]] || folders+=("$dir")
    done < <(_tavs_claude_config_dirs)
    if [[ ${#folders[@]} -eq 0 ]]; then
        cli_error "No Claude account folder has a TAVS plugin copy, so nothing could be checked."
        return 2
    fi
    _board_check "${folders[@]}"
}

# _board_check <account folder>...: the looks and the report
_board_check() {
    python3 -I - "$@" <<'PYTHON'
import json, os, re, signal, subprocess, sys, tempfile, time

HOME = os.path.expanduser("~")
BOARD = HOME + "/.cache/tavs/board"
BUSY = {"processing", "subagent", "compacting", "tool_error", "background"}
ASKS = {"permission", "question"}
RESTS = {"complete", "idle", "reset"}
ANSWER_SECONDS = 60
# Not str.isprintable(): an older Python does not know the newest emoji
CONTROL = re.compile(r"[\x00-\x1f\x7f-\x9f]")


def ask(folders):
    """Claude Code's sessions that have a process, by its id, and the folders that gave no answer. All are asked at once."""
    asked, sessions, silent = [], {}, []
    try:
        for folder in folders:
            environment = dict(os.environ, CLAUDE_CONFIG_DIR=folder)
            if folder == os.path.realpath(HOME + "/.claude"):
                del environment["CLAUDE_CONFIG_DIR"]
            answer = tempfile.TemporaryFile()
            asked.append((folder, answer, subprocess.Popen(
                ["claude", "agents", "--json"], stdin=subprocess.DEVNULL, stdout=answer, stderr=subprocess.DEVNULL,
                env=environment, start_new_session=True)))
        end = time.monotonic() + ANSWER_SECONDS
        for folder, answer, process in asked:
            try:
                process.wait(max(0, end - time.monotonic()))
                answer.seek(0)
                for session in json.loads(answer.read()):
                    if session.get("pid"):
                        sessions[session["pid"]] = session
            except (subprocess.TimeoutExpired, ValueError, AttributeError, TypeError):
                silent.append(folder)
    finally:
        for _, _, process in asked:
            if process.poll() is None:
                os.killpg(process.pid, signal.SIGKILL)
                process.wait()
    return sessions, silent


def read_records():
    """The records a reader may trust, by process id; of two with the same one the newer."""
    records = {}
    for name in os.listdir(BOARD) if os.path.isdir(BOARD) else []:
        path = os.path.join(BOARD, name)
        if not re.fullmatch(r"ttys[0-9]{1,6}\.env", name) or os.path.islink(path):
            continue
        try:
            with open(path, encoding="utf-8", newline="\n") as file:
                lines = file.read().rstrip("\n").split("\n")
        except (OSError, ValueError):
            continue
        record = dict(line.split("=", 1) for line in lines if "=" in line)
        if (record.get("v") == "1" and record.get("tty") == "/dev/" + name[:-4]
                and record.get("state") in BUSY | ASKS | RESTS | {"error"}
                and all(re.fullmatch(r"[0-9]{1,16}", record.get(key, "")) for key in ("pid", "at", "since"))
                and not any(CONTROL.search(line) for line in lines)):
            pid = int(record["pid"])
            if pid not in records or int(records[pid]["at"]) < int(record["at"]):
                records[pid] = record
    return records


def judge(status, state):
    if status == "busy":
        return "agree" if state in BUSY else "perhaps" if state in RESTS else "differ"
    if status == "waiting":
        return "agree" if state in ASKS else "differ"
    if status in ("idle", "shell"):
        return "agree" if state in RESTS | {"background", "error"} else "differ"
    return "unknown"


def look(folders):
    """The sessions of one look by what the comparison says; a session is (pid, Claude Code's status, TAVS's state)."""
    sessions, silent = ask(folders)
    records = read_records()
    found = {"agree": {}, "perhaps": {}, "differ": {}, "unknown": {}, "no record": {}}
    for pid, session in sessions.items():
        record, status = records.get(pid), session.get("status")
        # The process can have started another session since, or its number belong to another process by now
        if record and record.get("session") != session.get("sessionId"):
            record = None
        verdict = judge(status, record["state"]) if record else "no record"
        found[verdict][pid, status, record and record["state"]] = (session, record)
    return found, silent


def count(sessions, one, many):
    return f"{len(sessions)} session{'s' if len(sessions) != 1 else ''} {one if len(sessions) == 1 else many}"


def show(sessions):
    """One line per session: its terminal when a record names it, session id, project, and what each side says."""
    for (_, status, state), (session, record) in sorted(sessions.items(), key=lambda entry: str(entry[1][1] or "")):
        place = f"{record['tty'][5:]:9} " if record else ""
        project = record.get("project", "") if record else os.path.basename(session.get("cwd") or "")
        line = f"  {place}{str(session.get('sessionId'))[:8]:8}  {CONTROL.sub(' ', project):24}"
        if record:
            minutes = max(0, int(time.time()) - int(record["since"])) // 60
            line += f"  Claude Code: {status}, TAVS: {state} for {minutes} min"
        print(line.rstrip())


folders = sys.argv[1:]
found, silent = look(folders)
differ = found["differ"]
if differ:
    print(f"{count(differ, 'differs', 'differ')} at the first look. The second one follows in 30 seconds.",
          file=sys.stderr, flush=True)
    subprocess.run(["sleep", "30"], check=True)
    found, silent = look(folders)
    differ = {key: value for key, value in found["differ"].items() if key in differ}

compared = sum(len(found[verdict]) for verdict in ("agree", "perhaps", "differ"))
listed = compared + len(found["unknown"]) + len(found["no record"])
if compared:
    print(f"Claude Code and TAVS agree about {len(found['agree'])} of {compared} sessions.")
elif not listed and not silent:
    print("No Claude Code session is running.")
if differ:
    print(f"\n{count(differ, 'differs', 'differ')}, seen in two looks 30 seconds apart:")
    show(differ)
if len(found["differ"]) > len(differ):
    changing = [key for key in found["differ"] if key not in differ]
    print(f"\n{count(changing, 'differs', 'differ')} only at the second look: a change in progress, no difference.")
if found["perhaps"]:
    print(f"\n{count(found['perhaps'], 'is', 'are')} busy for Claude Code and finished for TAVS, "
          "perhaps a background command. No difference:")
    show(found["perhaps"])
if found["no record"]:
    print(f"\n{count(found['no record'], 'has', 'have')} no record, because no hook has written one since the last "
          "tavs sync. No difference:")
    show(found["no record"])
if found["unknown"]:
    print(f"\n{count(found['unknown'], 'has', 'have')} a status this check does not know:")
    show(found["unknown"])
for folder in silent:
    print(f"\nNo answer from Claude Code for the account folder {folder.replace(os.path.realpath(HOME), '~', 1)}: its sessions are not "
          "checked.")
if listed and not compared:
    print("\nNothing could be compared.")
sys.exit(1 if differ else 2 if silent or found["unknown"] or (listed and not compared) else 0)
PYTHON
}
