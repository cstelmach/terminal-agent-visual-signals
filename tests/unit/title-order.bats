#!/usr/bin/env bats
# In a sorted window list every session that needs the person stands above all that need nobody (aligned titles, G8).
# macOS sorts its Window menu with localizedStandardCompare; one title per row of SPEC 4.1, composed by TAVS.

@test "rows that need the person sort above the rest" {
    [[ "$OSTYPE" == darwin* ]] || skip "the macOS sort order"
    local core="$BATS_TEST_DIRNAME/../../src/core" work
    work=$(mktemp -d "$TAVS_TEST_ROOT/order.XXXXXX")
    cat > "$work/rows.sh" <<'SCRIPT'
#!/bin/bash
export HOME="$2" TTY_DEVICE=/dev/null TTY_SAFE=_dev_null _TAVS_TMP_DIR="$2" TAVS_AGENT=claude
source "$1/theme-config-loader.sh"; source "$1/turn-state.sh"
TAVS_FACE_MODE=compact COMPACT_CONTEXT_EYE=waits
# row <needs the person> <title state> [situation] [dialog] [ended] [prompted]
row() {
    _TAVS_CHECKPOINT_SITUATION="${3:-}" _TAVS_DIALOG="${4:-0}" _TAVS_RESET_FINAL="${5:-}"
    printf '_dev_null - %s 1 - none\n' "${6:-1}" > "$_TAVS_TMP_DIR/turn._dev_null"
    printf '%s %s web-shop\n' "$1" "$(get_compact_face "$2")"
}
row 1 permission "" 1; row 1 permission; row 1 error; row 1 complete waiting; row 1 idle_1 questions
row 0 complete auto; row 0 processing; row 0 compacting; row 0 subagent; row 0 background; row 0 idle_2 final
row 0 complete; row 0 reset; row 0 reset "" 0 "" 0; row 0 reset "" 0 true
SCRIPT
    /bin/bash "$work/rows.sh" "$core" "$work" 2>/dev/null > "$work/rows.txt"
    cat "$work/rows.txt"
    [ "$(sort -u "$work/rows.txt" | wc -l | tr -d ' ')" = 15 ]
    osascript -l JavaScript - "$work/rows.txt" > "$work/sorted.txt" <<'JXA'
ObjC.import('Foundation')
function run(argv) {
    const text = $.NSString.stringWithContentsOfFileEncodingError(argv[0], 4, null).js
    const rows = text.trim().split('\n').map(r => ({needs: r.slice(0, 1), title: r.slice(2)}))
    rows.sort((a, b) => $(a.title).localizedStandardCompare($(b.title)))
    return rows.map(r => r.needs + ' ' + r.title).join('\n')
}
JXA
    cat "$work/sorted.txt"
    [ "$(cut -c1 "$work/sorted.txt" | tr -d '\n')" = 111110000000000 ]
}
