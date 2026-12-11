#!/usr/bin/env bats
# ==============================================================================
# The prompt cache signal: claude-statusband's per-session file, the {CACHE} title token, the
# tint stage and the next wake (src/core/cache-signal.sh). Run under macOS's /bin/bash 3.2, as
# Claude Code's hooks run it.
# ==============================================================================

setup() {
    [[ -n "${TAVS_TEST_ROOT:-}" ]] || return 1
    REPO_ROOT="$(cd "$BATS_TEST_DIRNAME/../.." && pwd)"
    export TAVS_CACHE_SIGNAL_DIR="$BATS_TEST_TMPDIR/signal"
    export TAVS_SESSION_ID="0a1b2c3d-0000-4000-8000-000000000001"
    unset TAVS_CACHE_TINT_MIN_TOKENS TAVS_CACHE_TICK
    mkdir -p "$TAVS_CACHE_SIGNAL_DIR"
    NOW=1796997600
}

# _signal <seconds left> [ttl] [tokens] [keep] [keep_text] [rest] [session] [v]
_signal() {
    printf 'v=%s\nsession=%s\nexpires=%s\nttl=%s\ntokens=%s\nkeep=%s\nkeep_text=%s\nrest=%s\nwritten=1\n' \
        "${8:-1}" "${7:-$TAVS_SESSION_ID}" "$((NOW + $1))" "${2:-1h}" "${3:-200000}" "${4:-0}" "${5:-}" "${6:-0}" \
        > "$TAVS_CACHE_SIGNAL_DIR/$TAVS_SESSION_ID.env"
}

# token|stage|wait|cold at NOW, or "none" when no usable file is loaded
_eval() {
    /bin/bash -c 'source "$1"; tavs_cache_load || { echo none; exit 0; }; tavs_cache_eval "$2"
        printf "%s|%s|%s|%s\n" "$_TAVS_CACHE_TOKEN" "$_TAVS_CACHE_STAGE" "$_TAVS_CACHE_WAIT" "$_TAVS_CACHE_COLD"' \
        _ "$REPO_ROOT/src/core/cache-signal.sh" "$NOW"
}

@test "the stages follow the person's thresholds and the token the status line's glyphs" {
    local left expected
    for pair in "1860 🔋31m||15|0" "1800 🔋30m|yellow|15|0" "1201 🔋21m|yellow|1|0" "1200 🪫20m|orange|15|0" \
                "601 🪫11m|orange|1|0" "600 🪫10m|red|15|0" "1 🪫1m|red|1|0" "0 ❄️||15|1"; do
        left="${pair%% *}" expected="${pair#* }"
        _signal "$left"
        run _eval
        [ "$output" = "$expected" ] || { echo "left $left: got '$output', want '$expected'"; return 1; }
    done
}

@test "the gate: no tint below the token threshold, while armed, at a waiting checkpoint, or for a 5-minute cache" {
    _signal 300 1h 149999
    run _eval; [ "$output" = "🪫5m||15|0" ]
    TAVS_CACHE_TINT_MIN_TOKENS=100000 run _eval; [ "$output" = "🪫5m|red|15|0" ]
    _signal 300 1h 200000 1 "🫖2"
    run _eval; [ "$output" = "🫖2||15|0" ]
    _signal 300 1h 200000 0 "" 1
    run _eval; [ "$output" = "🪫5m||15|0" ]
    _signal 180 5m 200000
    run _eval; [ "$output" = "🪫3m||15|0" ]
}

@test "the next wake is the next minute boundary, at most one tick" {
    _signal 125
    run _eval; [ "$output" = "🪫3m|red|5|0" ]
    _signal 1800
    TAVS_CACHE_TICK=4 run _eval; [ "$output" = "🔋30m|yellow|4|0" ]
}

@test "no usable file is no token" {
    run _eval; [ "$output" = none ]
    _signal 600 1h 200000 0 "" 0 "another-session"
    run _eval; [ "$output" = none ]
    _signal 600 1h 200000 0 "" 0 "" 2
    run _eval; [ "$output" = none ]
    _signal 600
    TAVS_SESSION_ID="../$TAVS_SESSION_ID" run _eval; [ "$output" = none ]
    mv "$TAVS_CACHE_SIGNAL_DIR/$TAVS_SESSION_ID.env" "$BATS_TEST_TMPDIR/real.env"
    ln -s "$BATS_TEST_TMPDIR/real.env" "$TAVS_CACHE_SIGNAL_DIR/$TAVS_SESSION_ID.env"
    run _eval; [ "$output" = none ]
}

@test "an item text with a control character is not shown; the battery stands in" {
    _signal 600 1h 200000 1 $'\033]0;x'
    run _eval; [ "$output" = "🪫10m||15|0" ]
    _signal 600 1h 200000 1 $'🫖\xc2\x9b2'
    run _eval; [ "$output" = "🪫10m||15|0" ]
}

@test "the module needs no other TAVS module to read and judge the file" {
    _signal 1800
    run /bin/bash -c 'source "$1" && tavs_cache_load && tavs_cache_eval 1796997600 && printf "%s" "$_TAVS_CACHE_STAGE"' \
        _ "$REPO_ROOT/src/core/cache-signal.sh"
    [ "$status" -eq 0 ]
    [ "$output" = yellow ]
}
