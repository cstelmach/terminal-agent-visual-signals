#!/bin/bash
# ==============================================================================
# TAVS - Terminal Agent Visual Signals — Face Selection Module
# ==============================================================================
# Provides agent-specific face selection with randomization.
# Extracted from theme-config-loader.sh for modularization.
#
# Public functions:
#   get_random_face()        - Get random face for current state/agent
#   _resolve_agent_faces()   - Resolve agent-specific face arrays
#
# Dependencies:
#   - FACES_* arrays must be populated (by _resolve_agent_faces or config)
#   - UNKNOWN_FACES_* arrays for fallback (from defaults.conf)
#
# Usage:
#   source face-selection.sh
#   _resolve_agent_faces "claude"  # Populate FACES_* from CLAUDE_FACES_*
#   face=$(get_random_face "processing")
# ==============================================================================

# ==============================================================================
# AGENT FACE RESOLUTION
# ==============================================================================

# Resolve AGENT_FACES_* arrays to generic FACES_* arrays
# E.g., CLAUDE_FACES_PROCESSING -> FACES_PROCESSING when agent=claude
# Usage: _resolve_agent_faces <agent>
_resolve_agent_faces() {
    local agent="$1"

    # Security: Validate agent name to prevent shell injection via eval
    # Only allow known agents or alphanumeric names
    case "$agent" in
        claude|gemini|codex|opencode|unknown) ;;  # Known agents - OK
        *)
            # Reject any name with non-alphanumeric characters
            if [[ ! "$agent" =~ ^[a-zA-Z0-9_]+$ ]]; then
                echo "Warning: Invalid agent name '$agent', using 'unknown'" >&2
                agent="unknown"
            fi
            ;;
    esac

    # Convert to uppercase for prefix (Bash 3.2 compatible)
    local prefix
    prefix="$(echo "$agent" | tr '[:lower:]' '[:upper:]')_"  # CLAUDE_, GEMINI_, etc.

    # Face states to resolve
    local states=(
        PROCESSING PERMISSION COMPLETE COMPACTING RESET RESET_FINAL
        IDLE_0 IDLE_1 IDLE_2 IDLE_3 IDLE_4 IDLE_5
        SUBAGENT TOOL_ERROR
    )

    local state count

    for state in "${states[@]}"; do
        # Check if agent-specific array exists and has elements
        eval "count=\${#${prefix}FACES_${state}[@]}"

        if [[ $count -gt 0 ]]; then
            # Copy agent-specific faces to generic
            eval "FACES_${state}=(\"\${${prefix}FACES_${state}[@]}\")"
        else
            # Fall back to UNKNOWN agent faces
            eval "count=\${#UNKNOWN_FACES_${state}[@]}"
            if [[ $count -gt 0 ]]; then
                eval "FACES_${state}=(\"\${UNKNOWN_FACES_${state}[@]}\")"
            else
                # Ultimate fallback: minimal face
                case "$state" in
                    PROCESSING)  eval "FACES_${state}=('(°-°)')" ;;
                    PERMISSION)  eval "FACES_${state}=('(°□°)')" ;;
                    COMPLETE)    eval "FACES_${state}=('(^‿^)')" ;;
                    COMPACTING)  eval "FACES_${state}=('(@_@)')" ;;
                    RESET)       eval "FACES_${state}=('(-_-)')" ;;
                    IDLE_0)      eval "FACES_${state}=('(•‿•)')" ;;
                    IDLE_1)      eval "FACES_${state}=('(‿‿)')" ;;
                    IDLE_2)      eval "FACES_${state}=('(︶‿︶)')" ;;
                    IDLE_3)      eval "FACES_${state}=('(¬‿¬)')" ;;
                    IDLE_4)      eval "FACES_${state}=('(-.-)zzZ')" ;;
                    IDLE_5)      eval "FACES_${state}=('(︶.︶)ᶻᶻ')" ;;
                    SUBAGENT)    eval "FACES_${state}=('(⇆-⇆)')" ;;
                    TOOL_ERROR)  eval "FACES_${state}=('(✕_✕)')" ;;
                esac
            fi
        fi
    done
}

# ==============================================================================
# RANDOM FACE SELECTION
# ==============================================================================

# Get a random face for the given state
# Usage: get_random_face <state>
# Returns: A face string appropriate for the state
get_random_face() {
    local state="$1"
    local array_name

    # Map state to array name
    case "$state" in
        processing) array_name="FACES_PROCESSING" ;;
        permission) array_name="FACES_PERMISSION" ;;
        complete|error|background) array_name="FACES_COMPLETE" ;;
        compacting) array_name="FACES_COMPACTING" ;;
        reset)      array_name="FACES_RESET" ;;
        reset_final) array_name="FACES_RESET_FINAL" ;;
        idle_0)     array_name="FACES_IDLE_0" ;;
        idle_1)     array_name="FACES_IDLE_1" ;;
        idle_2)     array_name="FACES_IDLE_2" ;;
        idle_3)     array_name="FACES_IDLE_3" ;;
        idle_4)     array_name="FACES_IDLE_4" ;;
        idle_5)     array_name="FACES_IDLE_5" ;;
        idle)       array_name="FACES_IDLE_1" ;;  # Default idle to stage 1
        subagent*)  array_name="FACES_SUBAGENT" ;;
        tool_error) array_name="FACES_TOOL_ERROR" ;;
        *)          echo ""; return ;;
    esac

    # Get array count and select random element
    local count
    eval "count=\${#${array_name}[@]}"
    if [[ $count -eq 0 ]]; then
        echo ""
        return
    fi
    local index=$((RANDOM % count))
    # Use [@]:offset:1 slice syntax for zsh compatibility (zsh arrays are 1-based,
    # so direct ${arr[0]} returns empty; slice syntax works in both shells)
    eval "echo \"\${${array_name}[@]:$index:1}\""
}

# ==============================================================================
# COMPACT FACE SELECTION (Emoji Eyes)
# ==============================================================================
# Returns a face with emoji eyes from compact theme pools.
# Embeds state info (emoji color) and optionally subagent count in the face.
#
# Usage: get_compact_face <state>
# Returns: Face with emoji eyes (e.g., "Ǝ[🟠 🟠]E" or "Ǝ[🔶 +2]E")
# ==============================================================================

# True in eye mode "waits": the left eye is the state, the right eye what the session waits for.
tavs_waits_mode() {
    [[ "${TAVS_FACE_MODE:-standard}" == compact && "${COMPACT_CONTEXT_EYE:-${TAVS_COMPACT_CONTEXT_EYE:-mirror}}" == waits ]]
}

# Both eyes for a title of state $1, into _TAVS_EYE_LEFT and _TAVS_EYE_RIGHT, and what the session waits for, into
# _TAVS_WAITS (question, permission, error, checkpoint, questions, auto, final or empty). The first match wins:
# ended, open dialog, working, error, checkpoint, background work, finished, resting, new. The squares are the
# macOS sort order's: red and blue, the rows that need the person, stand on top of a sorted window list.
# Reads the checkpoint's situation as tavs_signal_tokens left it, and the turn file for "no prompt yet".
tavs_waits_eyes() {
    local left="" right="" waits=""
    case "$1" in
        permission)
            left=🟥 right=🟥 waits=permission
            [[ "${_TAVS_DIALOG:-0}" == 1 ]] && right="${TAVS_CHECKPOINT_ICON_DIALOG-💬}" waits=question ;;
        processing|tool_error) left=🟧 right=🟧 ;;
        compacting) left=🟧 right=🔄 ;;
        subagent*) left=🟨 right=🟨 ;;
        error) left=🟥 right=⚠️ waits=error ;;
        reset) [[ "${_TAVS_RESET_FINAL:-}" == true ]] && left=🟫 right=— ;;
    esac
    if [[ -z "$left" ]]; then
        case "${_TAVS_CHECKPOINT_SITUATION:-}" in
            waiting)   left=🟦 right="${TAVS_CHECKPOINT_ICON_WAITING-🔖}" waits=checkpoint ;;
            questions) left=🟦 right="${TAVS_CHECKPOINT_ICON_QUESTIONS-❔}" waits=questions ;;
            auto)      left=🟧 right="${TAVS_CHECKPOINT_ICON_AUTO-⏩}" waits=auto ;;
            final)     left=🟩 right="${TAVS_CHECKPOINT_ICON_FINAL-🌟}" waits=final ;;
        esac
    fi
    if [[ -z "$left" ]]; then
        case "$1" in
            background) left=🟨 right=⏳ ;;
            complete|idle_0) left=🟩 ;;
            idle*) left=🟪 ;;
            reset)
                left=🟪
                type tavs_turn_read &>/dev/null && tavs_turn_read && [[ "$_TAVS_TURN_PROMPTED" == 0 ]] && left=🟫 ;;
        esac
    fi
    _TAVS_EYE_LEFT="$left" _TAVS_EYE_RIGHT="${right:-$left}" _TAVS_WAITS="$waits"
}

# The agent's face with two eyes
_compact_frame() {
    local _default_frame='[{L} {R}]'
    local frame="${SPINNER_FACE_FRAME:-$_default_frame}"
    frame="${frame//\{L\}/$1}"
    printf '%s\n' "${frame//\{R\}/$2}"
}

get_compact_face() {
    local state="$1"
    if tavs_waits_mode; then
        tavs_waits_eyes "$state"
        [[ -z "$_TAVS_EYE_LEFT" ]] || _compact_frame "$_TAVS_EYE_LEFT" "$_TAVS_EYE_RIGHT"
        return
    fi
    local theme="${TAVS_COMPACT_THEME:-squares}"
    local theme_upper
    theme_upper="$(echo "$theme" | tr '[:lower:]' '[:upper:]')"

    # Map state to array suffix (Bash 3.2 compatible - use tr instead of ^^)
    local state_upper
    case "$state" in
        processing) state_upper="PROCESSING" ;;
        permission) state_upper="PERMISSION" ;;
        complete|error|background) state_upper="COMPLETE" ;;
        compacting) state_upper="COMPACTING" ;;
        reset)      state_upper="RESET" ;;
        idle_0)     state_upper="IDLE_0" ;;
        idle_1)     state_upper="IDLE_1" ;;
        idle_2)     state_upper="IDLE_2" ;;
        idle_3)     state_upper="IDLE_3" ;;
        idle_4)     state_upper="IDLE_4" ;;
        idle_5)     state_upper="IDLE_5" ;;
        idle)       state_upper="IDLE_1" ;;
        subagent*)  state_upper="SUBAGENT" ;;
        tool_error) state_upper="TOOL_ERROR" ;;
        *)          echo ""; return ;;
    esac

    # Look up emoji eye pool: COMPACT_SEMANTIC_PROCESSING, etc.
    local array_name="COMPACT_${theme_upper}_${state_upper}"
    local count
    eval "count=\${#${array_name}[@]}"

    if [[ $count -eq 0 ]]; then
        # Fallback: return standard face
        get_random_face "$state"
        return
    fi

    # Random pair selection from pool
    # Use [@]:offset:1 slice for zsh compatibility (1-based arrays)
    local index=$((RANDOM % count))
    local pair
    eval "pair=\"\${${array_name}[@]:$index:1}\""
    local left="${pair%% *}"
    local right="${pair##* }"

    # --- Context eye resolution ---
    # Two-signal dashboard: left eye = state color, right eye = context fill level.
    # When context eye disabled: preserve original subagent count in right eye.
    # Use agent-resolved var with global fallback (per-agent: CLAUDE_COMPACT_CONTEXT_EYE)
    local _ctx_eye="${COMPACT_CONTEXT_EYE:-${TAVS_COMPACT_CONTEXT_EYE:-mirror}}"

    # Session-end reset: em dash resting eyes (muted — session winding down)
    # Session-start reset: use theme array (⚪) + context eye (💧) — wants attention
    if [[ "$state" == "reset" && "${_TAVS_RESET_FINAL:-}" == "true" ]]; then
        left="—"
        right="—"
    elif [[ "$_ctx_eye" == "mirror" ]]; then
        # Mirror mode: both eyes show the same state color square
        right="$left"
    elif [[ "$state" == "compacting" && "$_ctx_eye" == "true" ]]; then
        # After compaction, context window is near-empty — force 0% in right eye
        local _ctx_style="${COMPACT_CONTEXT_STYLE:-${TAVS_COMPACT_CONTEXT_STYLE:-food}}"
        local _ctx_token=""
        _ctx_token=$(_context_style_to_token "$_ctx_style")
        if [[ -n "$_ctx_token" ]]; then
            local _ctx_val
            _ctx_val=$(resolve_context_token "$_ctx_token" "0")
            [[ -n "$_ctx_val" ]] && right="$_ctx_val"
        fi
    elif [[ "$_ctx_eye" == "true" ]]; then
        # Context eye enabled: resolve right eye from context data
        if type load_context_data &>/dev/null; then
            load_context_data 2>/dev/null
        fi

        # Use actual context percentage, or 0% when no data (fresh session)
        local _ctx_pct="${TAVS_CONTEXT_PCT:-0}"
        # Use agent-resolved var with global fallback (per-agent: CLAUDE_COMPACT_CONTEXT_STYLE)
        local _ctx_style="${COMPACT_CONTEXT_STYLE:-${TAVS_COMPACT_CONTEXT_STYLE:-food}}"
        local _ctx_token=""
        _ctx_token=$(_context_style_to_token "$_ctx_style")

        if [[ -n "$_ctx_token" ]]; then
            local _ctx_val
            _ctx_val=$(resolve_context_token "$_ctx_token" "$_ctx_pct")
            [[ -n "$_ctx_val" ]] && right="$_ctx_val"
        fi
    else
        # Context eye DISABLED: preserve original subagent count behavior
        if [[ "$state" == "processing" || "$state" == subagent* ]]; then
            if type has_active_subagents &>/dev/null && has_active_subagents 2>/dev/null; then
                local agent_count
                agent_count=$(get_subagent_count 2>/dev/null)
                [[ $agent_count -gt 0 ]] && right="+${agent_count}"
            fi
        fi
    fi

    # Substitute into agent frame template (reuses spinner face frames)
    _compact_frame "$left" "$right"
}
