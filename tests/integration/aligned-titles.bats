#!/usr/bin/env bats
# The layout of aligned titles (SPEC 4.2) as the hooks and the idle worker paint it: {TOKEN:N} in the format, and the
# tokens {PROJECT}, {WORKTREE}, {NAME}, {PROGRESS} and {USAGE}. The columns themselves are tested in tests/unit/title-columns.bats.

load hook_harness

LAYOUT='{FACE:67} {CACHE:47} {PROJECT:132} {WORKTREE:13} {NAME:84} {PROGRESS:62} {USAGE:51} {AGENTS:17} {SESSION_ID}'

setup() {
    harness_setup
    export GIT_CONFIG_GLOBAL=/dev/null GIT_AUTHOR_NAME=t GIT_AUTHOR_EMAIL=t@example.org GIT_COMMITTER_NAME=t \
        GIT_COMMITTER_EMAIL=t@example.org
}
teardown() { harness_teardown; }

# _session <first digit of its id> <folder under the test's home> [tokens] [seconds left] [checkpoint] [spec] [progress]: the
# next session on the terminal
_session() {
    SESSION="${1}a1b2c3d-0000-4000-8000-000000000001" FIXTURE_CWD="$TEST_HOME/$2"
    mkdir -p "$FIXTURE_CWD"
    [[ -z "${3:-}" ]] || { _signal "${4:-0}" "${5:-}" "" "${6:-}" "${7:-}"; sed -i '' "s/^tokens=.*/tokens=$3/" "$TAVS_CACHE_SIGNAL_DIR/$SESSION.env"; }
    _fire SessionStart '"source":"startup"'
}
# _row <the parts wanted, divided by |>: keeps them beside the title that stands now
_row() { printf '%s\t%s\n' "$1" "$(_title)" >> "$TEST_HOME/rows"; }

@test "the hooks' titles have their parts in fixed columns, in every state" {
    command -v swift >/dev/null || skip "needs the Swift tools of macOS"
    _conf waits "TAVS_TITLE_FORMAT=\"$LAYOUT\""
    local long=grüße-an-die-küche-und-alle-gäste
    git init -q "$TEST_HOME/web-shop" && git -C "$TEST_HOME/web-shop" commit -q --allow-empty -m start
    git -C "$TEST_HOME/web-shop" worktree add -q "$TEST_HOME/trees/checkout-fix"

    _session 1 tools
    _row 'Ǝ[🟫 🟫]E||tools||||||1a1b2c3d'
    _session 2 api-server 381000
    _fire UserPromptSubmit '"session_title":"api-server · phase 4b"'
    _fire PermissionRequest '"tool_name":"AskUserQuestion"'
    _row 'Ǝ[🟥 💬]E|🔋60m|api-server||phase 4b||🍫381k||2a1b2c3d'
    _session 3 trees/checkout-fix 187000 3000 waiting fast-search 3/6
    FIXTURE_MS=$(( ($(date +%s) - 21) * 1000 )) _fire UserPromptSubmit
    FIXTURE_MS=$(( ($(date +%s) - 20) * 1000 )) _fire Stop '"background_tasks":[]'
    _row 'Ǝ[🟦 🔖]E|🔋60m|web-shop|⎇|fast-search|[3/6]|🍟187k||3a1b2c3d'
    _session 4 data_7_pipeline_1_for_all_the_fruit 42000 0 '' '' 5b.M/11
    _fire UserPromptSubmit '"session_title":"a name far too long for the column"'
    _fire SubagentStart '"agent_type":"Explore","agent_id":"a1"'
    _fire SubagentStart '"agent_type":"Explore","agent_id":"a2"'
    _row 'Ǝ[🟨 🟨]E|🔋60m|data_7_pipeline_1_for_all_the_fruit||a name far too long for the column|[5b.M/11]|🥗42k|+2|4a1b2c3d'
    _session 5 "$long"
    _fire UserPromptSubmit
    _fire StopFailure '"error":"rate_limit"'
    _row "Ǝ[🟥 ⚠️]E||$long||||||5a1b2c3d"
    _fire SessionEnd '"reason":"other"'
    _row "Ǝ[🟫 —]E||$long||||||5a1b2c3d"

    cat "$TEST_HOME/rows"
    python3 -I - "$TEST_HOME" <<'PYTHON'
import re, sys
home, space = sys.argv[1], "[ \u2002-\u200a]+"
with open(home + "/parts", "w") as out:
    for row in open(home + "/rows"):
        wanted, title = row.rstrip("\n").split("\t")
        assert len(title.encode()) <= 255, title
        parts, found, at = wanted.split("|"), [], 0
        for index, part in enumerate(parts):
            if not part:
                found.append("")
                continue
            # A long name stands there with "…" for its middle
            text = re.escape(part) if index not in (2, 4) else "(?:%s|%s…%s)" % (re.escape(part), re.escape(part[:3]) + ".*?", ".*?" + re.escape(part[-2:]))
            match = re.compile(("" if at == 0 else space) + "(" + text + ")(?=" + space + "|$)").match(title, at)
            assert match, (part, title[at:], title)
            found.append(match[1])
            at = match.end()
        assert at == len(title), title
        out.write("\t".join([title, found[2], found[3], found[5], found[6], found[8]]) + "\n")
PYTHON
    swift "$REPO_ROOT/scripts/measure-title-widths.swift" --offsets "$TEST_HOME/parts" > "$TEST_HOME/offsets"
    cat "$TEST_HOME/offsets"
    python3 -I - "$TEST_HOME/offsets" <<'PYTHON'
import sys
rows = [line.rstrip("\n").split("\t") for line in open(sys.argv[1])]
assert len(rows) == 6
for column, name, apart, tab in ((0, "project", 1, 220), (1, "worktree", 5, 235), (2, "progress", 1, None), (3, "usage", 5, None), (4, "id", 5.5, None)):
    starts = [float(row[2 * column]) for row in rows if row[2 * column] != "-"]
    ends = [float(row[2 * column + 1]) for row in rows if row[2 * column + 1] != "-"]
    assert starts and max(starts) - min(starts) <= apart, (name, starts)
    assert tab is None or max(ends) <= tab, (name, ends)
PYTHON
}

@test "without a signal file the idle worker's time-out leaves the resting title in the same layout, else the bare path" {
    _conf waits "TAVS_TITLE_FORMAT=\"$LAYOUT\"" 'IDLE_CHECK_INTERVAL=0.3' 'MAX_TIMER_RUNTIME=1'
    _fire UserPromptSubmit
    _fire Stop '"background_tasks":[]'
    _until 100 eval '[[ "$(_bg)" == forced-reset ]]'
    _shows '🟪 🟪' resting
    [[ "$(_title)" == *web-shop*[$' \u200a']0a1b2c3d && "$(_title)" != */* ]]

    _conf waits 'IDLE_CHECK_INTERVAL=0.3' 'MAX_TIMER_RUNTIME=1'
    _fire UserPromptSubmit
    [[ "$(_bg)" != forced-reset ]]
    _fire Stop '"background_tasks":[]'
    _until 100 eval '[[ "$(_bg)" == forced-reset ]]'
    [[ "$(_title)" == */web-shop && "$(_title)" != *🟪* ]]
}

@test "the new tokens work without columns and in the other eye modes, and a name is taken as it is" {
    _conf mirror 'TAVS_TITLE_FORMAT="{PROJECT}/{NAME} at 10:30 ({USAGE}) {WORKTREE}{NO:0}{face:9}"' 'ENABLE_ANTHROPOMORPHISING="false"'
    _session 1 api-server 42000
    _fire UserPromptSubmit '"session_title":"R&D {BASE} \\1"'
    _fire Stop '"background_tasks":[]'
    echo "$(_title)"
    [[ "$(_title)" == 'api-server/R&D {BASE} \1 at 10:30 (🥗42k) {NO:0}{face:9}' ]]
    # The progress alone
    _conf mirror 'TAVS_TITLE_FORMAT="{PROGRESS} {SESSION_ID}"'
    _signal 600 "" "" fast-search 3/6
    _fire UserPromptSubmit
    [[ "$(_title)" == '[3/6] 1a1b2c3d' ]]
    # In a format without them they are plain letters of the person's own title
    _conf mirror 'TAVS_TITLE_FORMAT="{BASE}"' 'TAVS_TITLE_BASE="my {NAME} {PROJECT}"'
    _fire UserPromptSubmit
    [[ "$(_title)" == 'my {NAME} {PROJECT}' ]]
}

@test "between hooks the title follows the spec's progress, also while a keep-alive's text stands still" {
    _conf waits 'TAVS_TITLE_FORMAT="{CACHE} {NAME} {PROGRESS}"' 'TAVS_CACHE_TICK=1' 'IDLE_CHECK_INTERVAL=1'
    _armed() {
        _signal 3000 "" "" fast-search "$1"
        sed -i '' 's/^keep=.*/keep=1/; s/^keep_text=.*/keep_text=🫖2/' "$TAVS_CACHE_SIGNAL_DIR/$SESSION.env"
    }
    _follows() { _armed "$1"; _until 80 eval '[[ "$(_title)" == "🫖2 fast-search ['"$1"']" ]]' || { _title; return 1; }; }
    _armed 3/6
    _fire UserPromptSubmit
    # The worker of a turn paints once at its first tick, whatever has changed
    sleep 3
    _follows 4/6
    _fire Stop '"background_tasks":[]'
    sleep 3
    _follows 5/6
}
