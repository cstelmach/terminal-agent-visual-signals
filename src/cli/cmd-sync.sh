#!/bin/bash
# ==============================================================================
# TAVS CLI — sync command
# ==============================================================================
# Usage: tavs sync [--help]
#
# Developer tool: copies source files to the Claude Code plugin cache.
# Only needed after code changes — user.conf changes take effect immediately.
# ==============================================================================

source "$CLI_DIR/cmd-install-shell-integration.sh"

cmd_sync() {
    # Handle --help
    if [[ "${1:-}" == "--help" || "${1:-}" == "-h" ]]; then
        cat <<'EOF'
tavs sync - Sync source to plugin installations (developer tool)

Usage:
  tavs sync               Copy source files to all plugin installations

Copies the CLI, core modules, Claude/Codex adapters, hook definitions,
Codex installer and shell integration to existing plugin installations.
Only needed after modifying source code. user.conf changes apply immediately.
Sync does not build/install the native helper. Missing render/metadata
capabilities are reported separately from successful source copying.

Sync targets, in every Claude config dir that has TAVS installed
(~/.claude, ~/.claude-* such as ~/.claude-team, and $CLAUDE_CONFIG_DIR):
  <config>/plugins/cache/terminal-agent-visual-signals/tavs/<version>/
  <config>/plugins/marketplaces/terminal-agent-visual-signals/
EOF
        return 0
    fi

    # A plugin copy is a target, never a source: its files may be older than the other accounts' ones
    case "$(cd -P "$TAVS_ROOT" && pwd)/" in
        */plugins/cache/*|*/plugins/marketplaces/*)
            cli_error "This is a plugin copy: $TAVS_ROOT"
            cli_info "Run tavs sync from the source repository."
            return 1 ;;
    esac

    local synced_any=false config_dir label

    # --- Targets 1+2: Plugin cache and marketplace of every Claude account ---
    while IFS= read -r config_dir; do
        label="${config_dir/#$HOME/~}"

        local cache_base="$config_dir/plugins/cache/terminal-agent-visual-signals/tavs"
        local cache_dir=""
        if [[ -d "$cache_base/$TAVS_VERSION" ]]; then
            cache_dir="$cache_base/$TAVS_VERSION"
        elif [[ -d "$cache_base" ]]; then
            local latest
            latest=$(ls -1d "$cache_base"/*/ 2>/dev/null | tail -1) || true
            [[ -n "$latest" ]] && cache_dir="${latest%/}"
        fi

        if [[ -n "$cache_dir" && -d "$cache_dir" ]]; then
            _sync_to_target "$cache_dir" "plugin cache ($label)" || return 1
            synced_any=true
        fi

        local market_dir="$config_dir/plugins/marketplaces/terminal-agent-visual-signals"
        if [[ -d "$market_dir/src/core" ]]; then
            _sync_to_target "$market_dir" "marketplace ($label)" || return 1
            synced_any=true
        fi
    done < <(_tavs_claude_config_dirs)

    if [[ "$synced_any" != "true" ]]; then
        cli_error "No plugin installation found"
        cli_info "Is the TAVS plugin installed? Try: claude plugin install tavs@terminal-agent-visual-signals"
        return 1
    fi

    # --- Target 3: Installed shell integration (only when present) ---
    if [[ -f "$HOME/.tavs/shellrc" && -f "$TAVS_ROOT/src/shell/tavs-shellrc.sh" ]]; then
        _tavs_install_shellrc_files || return 1
        echo "  Synced ~/.tavs/shellrc and required helpers"
    fi

    echo ""
    # shellcheck source=../core/organizer-state.sh
    source "$TAVS_ROOT/src/core/organizer-state.sh" || return 1
    if _tavs_managed_helper && _tavs_organizer_helper; then
        if [[ "$_TAVS_HELPER_BACKEND" == native ]]; then
            cli_success "Plugin cache synced. Submit a prompt to test."
        else
            cli_info "Portable ordinary helper selected; native organizer/focus/recovery require the companion and the organizer switch."
            cli_success "Plugin cache synced."
        fi
    else
        cli_warn "Sources copied; native render/metadata helper unavailable or unsupported."
        cli_info "Sync copies sources only; it does not build/install a compatible helper."
        cli_success "Plugin cache synced."
    fi
}

# Internal: print each Claude config dir once, physically resolved.
# Claude Code accounts live in ~/.claude (default) and in sibling dirs selected
# through CLAUDE_CONFIG_DIR (e.g. ~/.claude-team for claude-lbi); each keeps its
# own plugins/ copy, so every one of them must receive the synced sources.
_tavs_claude_config_dirs() {
    local dir resolved seen=$'\n'
    for dir in "$HOME/.claude" "$HOME"/.claude-* ${CLAUDE_CONFIG_DIR:+"$CLAUDE_CONFIG_DIR"}; do
        [[ -d "$dir" ]] || continue
        resolved=$(cd -P "$dir" 2>/dev/null && pwd) || continue
        [[ "$seen" == *$'\n'"$resolved"$'\n'* ]] && continue
        seen+="$resolved"$'\n'
        printf '%s\n' "$resolved"
    done
}

# Internal: replace every file with extension $2 of source folder $1 in $target_dir, except the
# dispatcher, which _sync_to_target publishes after its modules
_sync_folder() {
    local file
    mkdir -p "$target_dir/$1" || return 1
    for file in "$TAVS_ROOT/$1/"*."$2"; do
        [[ "$file" == */src/core/trigger.sh ]] && continue
        _tavs_replace_file "$file" "$target_dir/$1/${file##*/}" || return 1
    done
}

# Internal: sync source files to a target directory. Hooks run meanwhile, so modules come before the
# scripts that need them, and the hook routes come last.
_sync_to_target() {
    local target_dir="$1"
    local target_name="$2"

    echo "Syncing source → $target_name"
    echo "  From: $TAVS_ROOT"
    echo "  To:   $target_dir"
    echo ""

    # No hook reads these two
    _sync_folder src/cli sh || return 1
    _sync_folder src/wizard sh || return 1

    _sync_folder src/config conf || return 1
    _sync_folder src/config template || return 1
    echo "  Synced src/config/*.conf (+ template)"

    # Theme files
    if [[ -d "$target_dir/src/themes" ]]; then
        _sync_folder src/themes conf || return 1
        echo "  Synced src/themes/*.conf"
    fi

    # Core modules and their required challenge data.
    mkdir -p "$target_dir/src/core" || return 1
    _tavs_copy_ordinary_helper_files "$target_dir/src/core" || return 1
    _sync_folder src/core sh || return 1
    _sync_folder src/core txt || return 1
    echo "  Synced src/core/*.sh (+ data and ordinary helper modules)"

    # Entry points, then the hook routes
    local file
    for file in src/core/trigger.sh src/agents/claude/statusline-bridge.sh src/agents/claude/trigger.sh \
        src/agents/codex/trigger.sh src/agents/gemini/trigger.sh src/shell/tavs-shellrc.sh \
        src/install/install-codex.sh src/install/install-gemini.sh src/install/install.sh tavs \
        src/agents/gemini/hooks.json src/agents/codex/hooks.json src/agents/claude/hooks.json hooks/hooks.json; do
        [[ "$file" != */* ]] || mkdir -p "$target_dir/${file%/*}" || return 1
        _tavs_replace_file "$TAVS_ROOT/$file" "$target_dir/$file" || return 1
    done
    chmod +x "$target_dir/tavs" "$target_dir/src/core/trigger.sh" \
        "$target_dir/src/agents/claude/trigger.sh" "$target_dir/src/agents/codex/trigger.sh" \
        "$target_dir/src/agents/gemini/trigger.sh" "$target_dir/src/install/install-codex.sh" \
        "$target_dir/src/install/install-gemini.sh" "$target_dir/src/install/install.sh" || return 1
    echo "  Synced CLI, wizard, adapters, hooks, installers and shell integration"

    echo ""
}
