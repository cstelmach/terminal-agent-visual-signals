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
    unset TAVS_CACHE_TINT_MIN_TOKENS TAVS_CACHE_TICK ENABLE_CHECKPOINT_TINT _TAVS_DIALOG
    export TAVS_CHECKPOINT_ICON_FINAL="🏁" TAVS_CHECKPOINT_ICON_DIALOG="💬"
    mkdir -p "$TAVS_CACHE_SIGNAL_DIR"
    NOW=1796997600
}

# _signal <seconds left> [ttl] [tokens] [keep] [keep_text] [rest] [session] [v] [checkpoint]
_signal() {
    printf 'v=%s\nsession=%s\nexpires=%s\nttl=%s\ntokens=%s\nkeep=%s\nkeep_text=%s\nrest=%s\ncheckpoint=%s\nwritten=1\n' \
        "${8:-1}" "${7:-$TAVS_SESSION_ID}" "$((NOW + $1))" "${2:-1h}" "${3:-200000}" "${4:-0}" "${5:-}" "${6:-0}" "${9:-}" \
        > "$TAVS_CACHE_SIGNAL_DIR/$TAVS_SESSION_ID.env"
}

# _situation <seconds left> <checkpoint>: a large session's 1-hour cache with that checkpoint field
_situation() { _signal "$1" 1h 200000 0 "" 0 "" 1 "$2"; }

# checkpoint token|checkpoint tint|cache stage|cold at NOW
_eval_checkpoint() {
    /bin/bash -c 'source "$1"; tavs_cache_load || { echo none; exit 0; }; tavs_cache_eval "$2"
        printf "%s|%s|%s|%s\n" "$_TAVS_CHECKPOINT_TOKEN" "$_TAVS_CHECKPOINT_TINT" "$_TAVS_CACHE_STAGE" "$_TAVS_CACHE_COLD"' \
        _ "$REPO_ROOT/src/core/cache-signal.sh" "$NOW"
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

@test "the checkpoint field: {CHECKPOINT}'s icon, the situation's tint, and no cache stage in any situation" {
    local pair situation expected
    for pair in "waiting 🔖|waiting||0" "questions ❔|questions||0" "auto ⏩|auto||0" "final 🏁|||0" \
                "- ||red|0" "later ||red|0"; do
        situation="${pair%% *}" expected="${pair#* }"
        [[ "$situation" == - ]] && situation=""
        _situation 300 "$situation"
        run _eval_checkpoint
        [ "$output" = "$expected" ] || { echo "$situation: got '$output', want '$expected'"; return 1; }
    done
}

@test "a cold cache keeps the situation; with the checkpoint tint switched off only its icon stays" {
    _situation 0 waiting
    run _eval_checkpoint; [ "$output" = "🔖|waiting||1" ]
    ENABLE_CHECKPOINT_TINT=false run _eval_checkpoint; [ "$output" = "🔖|||1" ]
}

@test "{CHECKPOINT} shows the situation only when no turn runs, and the dialog's icon while one is open" {
    local state
    _situation 600 waiting
    for state in complete idle_2 reset; do
        run /bin/bash -c 'source "$1"; tavs_checkpoint_token "$2"' _ "$REPO_ROOT/src/core/cache-signal.sh" "$state"
        [ "$output" = "🔖" ] || { echo "$state: '$output'"; return 1; }
    done
    for state in processing permission compacting subagent tool_error; do
        run /bin/bash -c 'source "$1"; tavs_checkpoint_token "$2"' _ "$REPO_ROOT/src/core/cache-signal.sh" "$state"
        [ "$output" = "" ] || { echo "$state: '$output'"; return 1; }
    done
    _TAVS_RESET_FINAL=true run /bin/bash -c 'source "$1"; tavs_checkpoint_token reset' _ "$REPO_ROOT/src/core/cache-signal.sh"
    [ "$output" = "" ]
    _TAVS_DIALOG=1 run /bin/bash -c 'source "$1"; tavs_checkpoint_token permission' _ "$REPO_ROOT/src/core/cache-signal.sh"
    [ "$output" = "💬" ]
    rm -f "$TAVS_CACHE_SIGNAL_DIR/$TAVS_SESSION_ID.env"
    run /bin/bash -c 'source "$1"; tavs_checkpoint_token complete' _ "$REPO_ROOT/src/core/cache-signal.sh"
    [ "$output" = "" ]
    _TAVS_DIALOG=1 run /bin/bash -c 'source "$1"; tavs_checkpoint_token permission' _ "$REPO_ROOT/src/core/cache-signal.sh"
    [ "$output" = "💬" ]
}

@test "each tinted situation has its colour key; final has none" {
    run /bin/bash -c 'source "$1"; COLOR_CHECKPOINT_WAITING=w COLOR_CHECKPOINT_QUESTIONS=q COLOR_CHECKPOINT_AUTO=a
        printf "%s|%s|%s|%s" "$(tavs_checkpoint_color waiting)" "$(tavs_checkpoint_color questions)" \
            "$(tavs_checkpoint_color auto)" "$(tavs_checkpoint_color final)"' _ "$REPO_ROOT/src/core/cache-signal.sh"
    [ "$output" = "w|q|a|" ]
}

# token|stage|wait|cold at unix time $1, as _eval, after the prompt mark functions ran: $2 is run first
_eval_at() {
    /bin/bash -c 'source "$1"; eval "$3"; tavs_cache_load || { echo none; exit 0; }; tavs_cache_eval "$2"
        printf "%s|%s|%s|%s\n" "$_TAVS_CACHE_TOKEN" "$_TAVS_CACHE_STAGE" "$_TAVS_CACHE_WAIT" "$_TAVS_CACHE_COLD"' \
        _ "$REPO_ROOT/src/core/cache-signal.sh" "$1" "${2:-:}"
}

@test "from a prompt on the cache shows renewed until the file's expiry changes or 5 minutes pass (cache-keeper SPEC appendix P.11, review 12b)" {
    export _TAVS_TMP_DIR="$BATS_TEST_TMPDIR/state" TTY_SAFE="_dev_ttys999"
    mkdir -p "$_TAVS_TMP_DIR"
    _signal 600
    run _eval_at "$NOW"; [ "$output" = "🪫10m|red|15|0" ]
    # The prompt's mark keeps the file's expiry at the prompt: renewed while the file still has it
    run _eval_at "$NOW" "tavs_cache_mark_prompt $NOW"; [ "$output" = "🔋60m||15|0" ]
    _signal 600 1h 200000 0 "" 1
    run _eval_at "$((NOW + 60))"; [ "$output" = "🔋59m||15|0" ]
    # Any other expiry ends the mark: a renewal, or 0 (the cache not warm)
    _signal 3700
    run _eval_at "$NOW"; [ "$output" = "🔋62m||15|0" ]
    _signal "$(( -NOW ))"
    run _eval_at "$NOW"; [ "$output" = "❄️||15|1" ]
    # A cold prompt shows renewed too, and only for 5 minutes without a renewal (a failed request)
    run _eval_at "$((NOW + 240))" "tavs_cache_mark_prompt $NOW"; [ "$output" = "🔋56m||15|0" ]
    run _eval_at "$((NOW + 300))"; [ "$output" = "❄️||15|1" ]
    _signal 120 5m
    run _eval_at "$NOW" "tavs_cache_mark_prompt $NOW"; [ "$output" = "🪫5m||15|0" ]
}

@test "a session's end drops only its own prompt mark, not a newer session's after a /clear (review 12b)" {
    export _TAVS_TMP_DIR="$BATS_TEST_TMPDIR/state" TTY_SAFE="_dev_ttys999"
    mkdir -p "$_TAVS_TMP_DIR"
    local old="0a1b2c3d-0000-4000-8000-000000000002"
    _signal 600
    run _eval_at "$NOW" "tavs_cache_mark_prompt $NOW; TAVS_SESSION_ID=$old tavs_cache_clear_prompt"
    [ "$output" = "🔋60m||15|0" ]
    # Another session's mark counts for nothing
    run _eval_at "$NOW" "TAVS_SESSION_ID=$old tavs_cache_mark_prompt $NOW; tavs_cache_clear_prompt"
    [ "$output" = "🪫10m|red|15|0" ]
}
