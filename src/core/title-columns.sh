#!/bin/bash
# ==============================================================================
# TAVS - Terminal Agent Visual Signals — Title Columns
# ==============================================================================
# {TOKEN:N} in a title format gives a token N points of the macOS menu font, so that the titles of all windows, stacked in
# the Window menu, line up like a table. Shorter text is padded, a longer name is cut in its middle.
#
# The menu font is proportional, so the width of a text is added up from a table of its characters, in hundredths of a
# point, and one of the pairs that the font moves together or apart (kerning). The padding is made of Unicode spaces of seven widths, which hits a place within 0.42 points. Each column's place
# counts from the start of the title, so that these remainders do not add up. Texts are read byte by byte in the C locale:
# hooks run in any locale, and a cut must not split a character.
#
# Public functions (Bash 3.2 and zsh; no process):
#   tavs_columns_mark <format>   sets _TAVS_COLUMNS to the format with a marked {TOKEN} for each {TOKEN:N}, which
#                                compose_title fills in as any other
#   tavs_columns_place <title>   sets _TAVS_COLUMNS to the filled title with its columns at their places
# ==============================================================================

# Measured in the font: do not edit by hand
# >>> widths (scripts/measure-title-widths.swift --write)
_TAVS_WIDTHS_ASCII=(358 397 613 811 811 1195 917 378 489 489 606 811 378 606 378 388 811 595 777 807 829 796 820 733
    823 820 378 378 811 811 811 659 1186 868 847 923 937 767 736 963 957 340 692 849 731 1129 957 995 818 995 842
    821 816 951 868 1250 875 844 852 489 388 489 811 751 642 710 791 720 791 735 463 785 757 314 313 698 321 1124
    751 760 786 785 488 673 465 751 697 999 674 698 693 489 329 489 811)
_TAVS_WIDTHS_LATIN=(358 397 811 811 811 811 329 769 642 1155 500 852 811 0 894 642 606 811 436 453 642 791 769 378
    642 333 536 852 1006 1049 1133 659 868 868 868 868 868 868 1240 923 767 767 767 767 340 340 340 340 976 957 995
    995 995 995 995 811 992 951 951 951 951 844 805 801 710 710 710 710 710 710 1166 720 735 735 735 735 314 314 314
    314 749 751 760 760 760 760 760 811 760 751 751 751 751 698 786 698 868 710 868 710 868 710 923 720 923 720 923
    720 923 720 937 905 976 827 767 735 767 735 767 735 767 735 767 735 963 785 963 785 963 785 963 785 957 757 1034
    793 340 314 340 314 340 314 340 314 340 314 1032 627 692 313 849 698 699 731 321 731 321 731 435 731 462 726 407
    957 751 957 751 957 751 862 957 751 995 760 995 760 995 760 1468 1254 842 488 842 488 842 488 821 673 821 673
    821 673 821 673 816 465 816 465 816 498 951 751 951 751 951 751 951 751 951 751 951 751 1250 999 844 698 844 852
    693 852 693 852 693 463)
_TAVS_WIDTHS_PADDING=(1292 642 425 317 208 175 84)
_TAVS_KERNING_LEFT=(0 0 0 0 0 0 0 0 0 0 0 0 0 1 2 3 4 5 6 7 8 7 9 10 9 4 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0
    0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 11 0 12 13 14 0 15 16 17 12 0 0 18 0 12 12 13 13 17 19 20 21 22 23 24 25 23 26 0 0
    0 0 2)
_TAVS_KERNING_RIGHT=(0 0 0 0 0 0 0 0 0 0 0 0 0 1 2 3 4 5 6 7 8 7 4 9 7 10 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0
    0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 11 0 12 0 13 13 13 14 13 0 0 15 0 0 16 16 13 17 13 16 18 19 20 21 22 23 21 24 0
    0 0 0 2)
_TAVS_KERNING_COLUMNS=25
_TAVS_KERNING=(0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -26 0 0 0 0 -26 0 -13
    -13 -26 -13 0 0 0 52 -50 -37 -25 -37 -38 -45 -50 0 0 -25 -38 0 0 0 0 -25 0 -95 -95 0 0 0 0 -50 0 0 0 0 0 -25 0 0
    0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -50 0 0 0 0 0 0 -26 0 -63 0 0 0 0 0 0 0 0 0 -12 -12 -12 0 0 0 -31 0 0 0 0 0 0 0
    0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -19 0 0 0 0 0 -19 0 0 0 0 -7 0 0 0 0 0 0 0 0 0 0 0 0 0 -44 0 0 0 0 0 0 0 0 -25
    0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -44 0 0 -12 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -19 -19 -6 0 0 0 -44 0 0 0 0 0 0 0 0 -63
    0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -140 -38 -19 0 0 -19 -77 24 -13 -210 -58 -64 0 0 0 0 -51 0 -32 0 0 -26 0 0 0 0 0
    -63 -146 0 -63 -76 0 -63 -51 -13 -38 0 101 0 12 -13 0 -26 6 -108 0 0 0 0 0 0 0 -51 0 0 0 -20 0 0 0 0 0 0 0 0 0 0
    0 -26 -32 0 0 0 0 -12 0 0 -31 0 0 0 -39 0 -38 0 0 0 0 0 0 0 0 0 -25 -25 -32 -19 0 0 0 0 0 0 0 0 0 -26 0 -19 0 0
    25 0 0 0 0 12 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -26 0 -25 0 0 0 0 0 0 0 0 0 -13 0 -25 0 0 -32 -70 -32 0 0 0 0 -76 0 0
    -26 -20 -29 0 0 0 0 -32 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -20 0 38 0 0 0 0 0 0 0 0 0 0 0 0 0 0 -57 0 0 -31 0 0 0 -57
    -26 0 0 -19 -32 0 0 0 0 -25 0 0 0 0 0 0 0 -52 -83 -44 0 0 0 0 -26 -14 0 -45 0 -20 37 0 12 12 -13 12 0 6 0 0 0 0
    0 0 0 0 -19 0 0 0 -26 0 -13 0 0 0 0 0 0 -13 -7 0 -19 -19 -13 0 0 -26 0 0 0 0 0 0 -26 0 0 0 0 -10 0 0 0 0 -13 0 0
    0 0 0 0 0 0 0 0 0 0 0 0 0 -13 0 0 0 0 19 0 0 0 0 0 0 0 0 0 0 0 -13 -95 -69 -12 0 0 0 -25 0 0 -102 -26 -26 0 0 0
    0 -19 0 0 0 0 0 0 0 -13 -95 -37 -12 0 0 0 -25 0 0 -108 -19 -25 0 0 0 0 -19 0 0 0 0 0 0 0 -26 0 0 -12 0 0 0 -25
    -13 0 0 0 -32 25 0 0 0 -13 0 0 0 0 0 0 0 -76 0 0 0 0 0 0 0 0 0 0 0 -19 0 0 0 0 0 0 0 0 0 0 0)
_TAVS_WIDTHS_OTHER=" 8211:751 8212:1129 8226:606 8230:1038 9095:1260 398:766 7461:751 660:656 661:657 65228:693 3589:847 "
# <<< widths
_TAVS_WIDTH_EMOJI=1900
# The spaces of the padding, as wide as _TAVS_WIDTHS_PADDING says
_TAVS_COLUMNS_SPACES=($'\xe2\x80\x83' $'\xe2\x80\x82' $'\xe2\x80\x84' $'\xe2\x80\x85' $'\xe2\x80\x86' $'\xe2\x80\x89' $'\xe2\x80\x8a')
_TAVS_COLUMNS_ELLIPSIS=$'\xe2\x80\xa6'

# Around a column in a marked title: <open>TOKEN:N<middle>text<close>
_TAVS_COLUMN_OPEN=$'\034' _TAVS_COLUMN_MIDDLE=$'\035' _TAVS_COLUMN_CLOSE=$'\036'

# Ghostty ignores a longer title as a whole
_TAVS_TITLE_BYTES=255

tavs_columns_mark() {
    local LC_ALL=C rest="$1" token name points
    _TAVS_COLUMNS=""
    while [[ "$rest" == *"{"* ]]; do
        _TAVS_COLUMNS+="${rest%%\{*}"
        rest="${rest#*\{}"
        token="${rest%%\}*}"
        name="${token%%:*}" points="${token#*:}"
        if [[ "$rest" == *"}"* && "$token" == *:* && -n "$name" && "$name" != *[!A-Z0-9_]* \
            && "$points" == [1-9]* && "$points" != *[!0-9]* && ${#points} -le 4 ]]; then
            _TAVS_COLUMNS+="$_TAVS_COLUMN_OPEN$token$_TAVS_COLUMN_MIDDLE{$name}$_TAVS_COLUMN_CLOSE"
            rest="${rest#*\}}"
        else
            _TAVS_COLUMNS+="{"
        fi
    done
    _TAVS_COLUMNS+="$rest"
}

# The width of a character that is neither ASCII nor joined to the one before it, into _TAVS_CHAR_WIDTH
_tavs_columns_char() {
    local code="$1"
    if (( code >= 0xA0 && code < 0x180 )); then
        _TAVS_CHAR_WIDTH=${_TAVS_WIDTHS_LATIN[$(( code - 0xA0 ))]}
    elif [[ "$_TAVS_WIDTHS_OTHER" == *" $code:"* ]]; then
        _TAVS_CHAR_WIDTH="${_TAVS_WIDTHS_OTHER#*" $code:"}"
        _TAVS_CHAR_WIDTH="${_TAVS_CHAR_WIDTH%% *}"
    elif (( code < 0x2000 )); then
        _TAVS_CHAR_WIDTH=780    # Greek, Cyrillic and others, on average
    elif (( ( code >= 0x2E80 && code < 0xE000 ) || ( code >= 0xF900 && code < 0xFB00 ) )); then
        _TAVS_CHAR_WIDTH=1300   # Chinese, Japanese, Korean
    else
        _TAVS_CHAR_WIDTH=$_TAVS_WIDTH_EMOJI
    fi
}

# The width of a text into _TAVS_WIDTH. For a cut also its characters as one sees them (a letter with its accents, a flag, a
# joined emoji): their number into _TAVS_CHARS, and after the n-th the bytes and the width so far, into _TAVS_ENDS[n] and
# _TAVS_SUMS[n]. Needs the C locale and arrays that begin at 0.
_tavs_columns_measure() {
    local text="$1" length=${#1} at=0 code byte more width joins=0 flag=0 index before=-1
    _TAVS_WIDTH=0 _TAVS_CHARS=0
    _TAVS_ENDS=(0) _TAVS_SUMS=(0)
    while (( at < length )); do
        printf -v code '%d' "'${text:$at:1}"
        code=$(( code & 255 )) at=$(( at + 1 ))
        if (( code < 128 )); then
            width=0 index=-1 joins=0 flag=0
            (( code < 32 || code > 126 )) || index=$(( code - 32 )) width=${_TAVS_WIDTHS_ASCII[$(( code - 32 ))]}
        else
            more=0
            if (( code >= 240 )); then more=3 code=$(( code & 7 ))
            elif (( code >= 224 )); then more=2 code=$(( code & 15 ))
            elif (( code >= 192 )); then more=1 code=$(( code & 31 )); fi
            while (( more > 0 && at < length )); do
                printf -v byte '%d' "'${text:$at:1}"
                code=$(( code << 6 | byte & 63 )) at=$(( at + 1 )) more=$(( more - 1 ))
            done
            if (( ( code >= 0x300 && code < 0x370 ) || ( code >= 0x200B && code < 0x2010 ) || ( code >= 0x20D0 && code < 0x2100 ) \
                || ( code >= 0xFE00 && code < 0xFE10 ) || ( code >= 0x1F3FB && code < 0x1F400 ) || code < 0xA0 )); then
                # An accent, a variant, a skin colour: part of the character before it. A joiner takes the next one too
                (( code != 0x200D )) || joins=1
                before=-1
                _TAVS_ENDS[$_TAVS_CHARS]=$at
                continue
            elif (( joins == 1 || ( flag == 1 && code >= 0x1F1E6 && code < 0x1F200 ) )); then
                joins=0 flag=0
                _TAVS_ENDS[$_TAVS_CHARS]=$at
                continue
            fi
            flag=0
            (( code < 0x1F1E6 || code >= 0x1F200 )) || flag=1
            _tavs_columns_char "$code"
            width=$_TAVS_CHAR_WIDTH index=-1
            (( code != 8230 )) || index=95
        fi
        if (( before >= 0 && index >= 0 )); then
            width=$(( width + _TAVS_KERNING[_TAVS_KERNING_LEFT[before] * _TAVS_KERNING_COLUMNS + _TAVS_KERNING_RIGHT[index]] ))
        fi
        before=$index
        _TAVS_WIDTH=$(( _TAVS_WIDTH + width )) _TAVS_CHARS=$(( _TAVS_CHARS + 1 ))
        _TAVS_ENDS[$_TAVS_CHARS]=$at _TAVS_SUMS[$_TAVS_CHARS]=$_TAVS_WIDTH
    done
}

# The text measured last cut in its middle to a width, into _TAVS_CUT, with the new width in _TAVS_WIDTH: two thirds of what
# stays are its start, one third its end. Unchanged when fewer than three characters would stay.
_tavs_columns_cut() {
    local text="$1" limit="$2" keep head from width ellipsis
    _tavs_columns_char 8230; ellipsis=$_TAVS_CHAR_WIDTH
    _TAVS_CUT="$text"
    for (( keep = _TAVS_CHARS - 1; keep >= 3; keep-- )); do
        head=$(( (2 * keep + 2) / 3 )) from=$(( _TAVS_CHARS - keep + head ))
        width=$(( _TAVS_SUMS[head] + ellipsis + _TAVS_WIDTH - _TAVS_SUMS[from] ))
        (( width <= limit )) || continue
        _TAVS_CUT="${text:0:${_TAVS_ENDS[$head]}}$_TAVS_COLUMNS_ELLIPSIS${text:${_TAVS_ENDS[$from]}}"
        _tavs_columns_measure "$_TAVS_CUT"
        return 0
    done
}

# Spaces as wide as the gap, into _TAVS_PAD, and their width into _TAVS_WIDTH
_tavs_columns_pad() {
    local gap="$1" size width last=$(( ${#_TAVS_WIDTHS_PADDING[@]} - 1 ))
    _TAVS_PAD="" _TAVS_WIDTH=$1
    for (( size = 0; size <= last; size++ )); do
        width=${_TAVS_WIDTHS_PADDING[$size]}
        while (( gap >= width || ( size == last && gap > width / 2 ) )); do
            _TAVS_PAD+="${_TAVS_COLUMNS_SPACES[$size]}" gap=$(( gap - width ))
        done
    done
    _TAVS_WIDTH=$(( _TAVS_WIDTH - gap ))
}

# The marked title $1 with its columns at their places, without the columns named in $2 (" AGENTS USAGE ")
_tavs_columns_lay_out() {
    local rest="$1" without="$2" token name text at=0 goal=0
    _TAVS_COLUMNS=""
    while [[ "$rest" == *"$_TAVS_COLUMN_OPEN"* ]]; do
        text="${rest%%"$_TAVS_COLUMN_OPEN"*}" rest="${rest#*"$_TAVS_COLUMN_OPEN"}"
        _tavs_columns_measure "$text"
        _TAVS_COLUMNS+="$text" at=$(( at + _TAVS_WIDTH )) goal=$(( goal + _TAVS_WIDTH ))

        token="${rest%%"$_TAVS_COLUMN_MIDDLE"*}" rest="${rest#*"$_TAVS_COLUMN_MIDDLE"}"
        text="${rest%%"$_TAVS_COLUMN_CLOSE"*}" rest="${rest#*"$_TAVS_COLUMN_CLOSE"}"
        name="${token%%:*}" token=$(( ${token#*:} * 100 ))
        [[ "$without" != *" $name "* ]] || continue
        _tavs_columns_measure "$text"
        if (( _TAVS_WIDTH > token )); then
            # Only names: half a number or half a face would say something else. What cannot be cut pushes the rest
            case "$name" in PROJECT|NAME|BASE|MODEL|MODE) _tavs_columns_cut "$text" "$token"; text="$_TAVS_CUT" ;; esac
        fi
        _TAVS_COLUMNS+="$text" at=$(( at + _TAVS_WIDTH )) goal=$(( goal + token ))
        [[ -n "$rest" ]] || return 0
        _tavs_columns_pad $(( goal - at ))
        _TAVS_COLUMNS+="$_TAVS_PAD"
        [[ -z "$_TAVS_PAD" ]] || at=$(( at + _TAVS_WIDTH ))
    done
    _TAVS_COLUMNS+="$rest"
}

tavs_columns_place() {
    [[ -z "${ZSH_VERSION:-}" ]] || setopt local_options ksh_arrays
    local LC_ALL=C without
    # Too long, it loses its columns from the right; the session's id stays, unless a text that is never dropped (a path in
    # {BASE}) fills the title alone
    for without in " " " AGENTS " " AGENTS USAGE " " AGENTS USAGE PROGRESS " " AGENTS USAGE PROGRESS NAME "; do
        _tavs_columns_lay_out "$1" "$without"
        (( ${#_TAVS_COLUMNS} > _TAVS_TITLE_BYTES )) || return 0
    done
    _tavs_columns_measure "$_TAVS_COLUMNS"
    while (( _TAVS_CHARS > 0 && _TAVS_ENDS[_TAVS_CHARS] > _TAVS_TITLE_BYTES - ${#_TAVS_COLUMNS_ELLIPSIS} )); do _TAVS_CHARS=$(( _TAVS_CHARS - 1 )); done
    _TAVS_COLUMNS="${_TAVS_COLUMNS:0:${_TAVS_ENDS[$_TAVS_CHARS]}}$_TAVS_COLUMNS_ELLIPSIS"
}
