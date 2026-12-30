#!/usr/bin/env bats
# {TOKEN:N} (aligned titles, SPEC 4.2): columns at fixed points of the macOS menu font, in both shells and in any locale.

setup() {
    REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
    WORK=$(mktemp -d "$TAVS_TEST_ROOT/columns.XXXXXX")
    # One title per line of standard input: face|cache|project|worktree|name|usage|agents|id
    cat > "$WORK/titles.sh" <<'SCRIPT'
source "$1/src/core/title-columns.sh"
tavs_columns_mark "{FACE:67} {CACHE:47} {PROJECT:132} {WORKTREE:13} {NAME:84} ${2:-}{USAGE:51} {AGENTS:17} {SESSION_ID}"
marked="$_TAVS_COLUMNS"
while IFS='|' read -r face cache project worktree name usage agents id; do
    title="${marked//\{FACE\}/$face}" title="${title//\{CACHE\}/$cache}" title="${title//\{PROJECT\}/$project}"
    title="${title//\{WORKTREE\}/$worktree}" title="${title//\{NAME\}/$name}" title="${title//\{USAGE\}/$usage}"
    title="${title//\{PROGRESS\}/[3/6]}"
    title="${title//\{AGENTS\}/$agents}" title="${title//\{SESSION_ID\}/$id}"
    tavs_columns_place "$title"
    printf '%s\n' "$_TAVS_COLUMNS"
done
SCRIPT
    # Made-up names: short, too long, with kerning, with an umlaut in both Unicode forms, a flag, a joined emoji
    printf '%s\n' 'Ǝ[🟥 💬]E|❄️|api-server|||🍫381k||5e6f7a8b' 'Ǝ[🟦 🔖]E|🍵7/8|web-shop|⎇|checkout-fix|🍟187k||1a2b3c4d' \
        'Ǝ[🟧 🟧]E|🔋56m|data_7_pipeline_1_for_all_the_fruit||phase 4b|🍩196k|+2|9c0d1e2f' 'Ǝ[🟫 —]E||tools||||+7|11111111' \
        'Ǝ[🟥 ⚠️]E|🪫13m|grüße-an-die-küche-und-alle-gäste|⎇|grüße-an-die-küche|🍇4k||77777777' \
        $'Ǝ[🟨 ⏳]E|❄️|gru\xcc\x88\xc3\x9fe-an-die-ku\xcc\x88che-und-alle-ga\xcc\x88ste|⎇|gru\xcc\x88\xc3\x9fe-an-die-ku\xcc\x88che|🧀702k||00000000' \
        'Ǝ[🟩 🌟]E||👨‍👩‍👧-family-🇩🇪-shop-🇦🇹🇨🇭-for-everybody-👍🏽||👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻👩‍💻|🍕55k||abcdefab' > "$WORK/rows"
}

@test "each column starts at the same point of the menu font, the project shows in a tab, and the table still fits the font" {
    command -v swift >/dev/null || skip "needs the Swift tools of macOS"
    /bin/bash "$WORK/titles.sh" "$REPO_ROOT" < "$WORK/rows" > "$WORK/titles"
    python3 -I - "$WORK" <<'PYTHON'
import sys
work = sys.argv[1]
spaces = "\u2003\u2002\u2004\u2005\u2006\u2009\u200a "
with open(work + "/parts", "w") as out:
    for row, title in zip(open(work + "/rows"), open(work + "/titles")):
        face, cache, project, worktree, name, usage, agents, session = row.rstrip("\n").split("|")
        rest = title[len(face):].lstrip(spaces)[len(cache):].lstrip(spaces)
        project = rest[:min(rest.index(c) for c in spaces if c in rest)]
        out.write("\t".join([title.rstrip("\n"), project, worktree, usage, session]) + "\n")
PYTHON
    mkdir -p "$WORK/other/scripts" "$WORK/other/src/core"
    cp "$REPO_ROOT/scripts/measure-title-widths.swift" "$WORK/other/scripts/"
    sed 's/(358 397 613/(358 397 713/' "$REPO_ROOT/src/core/title-columns.sh" > "$WORK/other/src/core/title-columns.sh"
    # The three runs do not depend on each other, and Swift takes seconds to start
    swift "$REPO_ROOT/scripts/measure-title-widths.swift" --check 3>&- & local check=$!
    swift "$WORK/other/scripts/measure-title-widths.swift" --check > "$WORK/changed" 2>&1 3>&- & local changed=$!
    swift "$REPO_ROOT/scripts/measure-title-widths.swift" --offsets "$WORK/parts" > "$WORK/offsets"
    wait "$check"
    ! wait "$changed"; grep -q '1 widths differ' "$WORK/changed"
    cat "$WORK/offsets"
    python3 -I - "$WORK/offsets" <<'PYTHON'
import sys
rows = [line.rstrip("\n").split("\t") for line in open(sys.argv[1])]
assert len(rows) == 7
for column, name, apart, tab in ((0, "project", 1, 220), (1, "worktree", 5, 235), (2, "usage", 5, None), (3, "id", 5.5, None)):
    starts = [float(row[2 * column]) for row in rows if row[2 * column] != "-"]
    ends = [float(row[2 * column + 1]) for row in rows if row[2 * column + 1] != "-"]
    assert len(starts) > 2 and max(starts) - min(starts) <= apart, (name, starts)
    assert tab is None or max(ends) <= tab, (name, ends)
PYTHON
}

@test "a long name keeps two thirds of its start and one of its end, whole characters, in both shells and any locale" {
    local shell locale
    LC_ALL=en_US.UTF-8 /bin/bash "$WORK/titles.sh" "$REPO_ROOT" < "$WORK/rows" > "$WORK/titles"
    for shell in /bin/bash "$(command -v zsh)"; do
        for locale in C en_US.UTF-8; do
            LC_ALL=$locale "$shell" "$WORK/titles.sh" "$REPO_ROOT" < "$WORK/rows" | cmp - "$WORK/titles"
        done
    done
    cat "$WORK/titles"
    python3 -I - "$WORK" <<'PYTHON'
import re, sys, unicodedata
work, cuts = sys.argv[1], 0
def joined(char): return unicodedata.combining(char) or char in "\u200d\ufe0f" or 0x1F3FB <= ord(char) <= 0x1F3FF
def flags(text): return sum(0x1F1E6 <= ord(char) <= 0x1F1FF for char in text)
for row, title in zip(open(work + "/rows", encoding="utf-8"), open(work + "/titles", encoding="utf-8")):
    for name in (row.split("|")[2], row.split("|")[4]):
        for start, end in re.findall(r"([^\s…]+)…([^\s…]+)", title):
            if not (name.startswith(start) and name.endswith(end)):
                continue
            cuts += 1
            after, before = name[len(start)], name[-len(end) - 1]
            assert not joined(after) and start[-1] != "\u200d" and not joined(end[0]) and before != "\u200d", (name, start, end)
            assert flags(start) % 2 == 0 and flags(end) % 2 == 0, (name, start, end)
            if name.isascii():
                assert abs(len(start) - 2 * len(end)) <= 2, (start, end)
assert cuts == 7, cuts
PYTHON
}

@test "a number that is wider than its column stands there whole and pushes the next one" {
    /bin/bash -c 'source "$1"; tavs_columns_mark "{USAGE:47} {SESSION_ID}"; tavs_columns_place "${_TAVS_COLUMNS//\{USAGE\}/🍫381k}"
        [[ "$_TAVS_COLUMNS" == "🍫381k {SESSION_ID}" ]] || { printf "%s\n" "$_TAVS_COLUMNS"; exit 1; }' _ "$REPO_ROOT/src/core/title-columns.sh"
}

@test "a title over 255 bytes loses agents, usage, progress and name in this order, and keeps the id" {
    local family='👨‍👩‍👧‍👦' length
    # One family takes 25 bytes and 19 points. The id grows until nothing else is left to lose
    for length in $(seq 8 4 92) 300; do
        printf 'Ǝ[🟧 🟧]E|🔋56m|%s||web-shop|🍩196k|+2|%s\n' "$family$family$family$family" "$(printf "%${length}s" | tr ' ' x)"
    done > "$WORK/rows"
    /bin/bash "$WORK/titles.sh" "$REPO_ROOT" "{PROGRESS:62} " < "$WORK/rows" > "$WORK/titles"
    python3 -I - "$WORK" <<'PYTHON'
import sys
stages = []
for row, title in zip(open(sys.argv[1] + "/rows"), open(sys.argv[1] + "/titles")):
    title, session = title.rstrip("\n"), row.rstrip("\n").split("|")[-1]
    assert len(title.encode()) <= 255, title
    if len(session) == 300:
        assert title.endswith("xxx…"), title
        continue
    assert title.endswith(" " + session), title
    stages.append(tuple(part in title for part in ("+2", "196k", "[3/6]", "web-shop")))
order = [(True,) * 4, (False, True, True, True), (False, False, True, True), (False, False, False, True), (False,) * 4]
assert list(dict.fromkeys(stages)) == order, stages
PYTHON
}
