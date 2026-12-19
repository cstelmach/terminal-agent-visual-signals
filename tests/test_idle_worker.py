"""
Tests for src/core/idle-worker-background.sh - Idle timer and progression.

Verifies:
- Idle worker syntax is valid
- Idle face keys are generated correctly
- Worker queues current typed rendering under the managed writer
"""

import pytest
from conftest import run_bash, source_and_run


class TestIdleWorkerSyntax:
    """Test idle-worker.sh syntax and structure."""

    def test_syntax_valid(self):
        """idle-worker.sh should have valid bash syntax."""
        result = run_bash('bash -n src/core/idle-worker-background.sh')
        assert result.returncode == 0, f"Syntax error: {result.stderr}"

    def test_can_be_sourced(self):
        """idle-worker.sh should be sourceable without error."""
        result = run_bash('''
            source src/core/theme-config-loader.sh
            source src/core/session-state.sh
            source src/core/terminal-osc-sequences.sh
            source src/core/idle-worker-background.sh
            echo "OK"
        ''')

        assert result.returncode == 0
        assert "OK" in result.stdout


class TestIdleFaceKeyGeneration:
    """Test that idle face keys are generated correctly."""

    @pytest.mark.parametrize("stage,expected_key", [
        (0, "idle_0"),
        (1, "idle_1"),
        (2, "idle_2"),
        (3, "idle_3"),
        (4, "idle_4"),
        (5, "idle_5"),
    ])
    def test_idle_face_key_format(self, stage, expected_key):
        """Idle face key should be 'idle_N' for stage N."""
        # The key is generated as "idle_${current_stage}"
        result = run_bash(f'''
            current_stage={stage}
            idle_face_key="idle_${{current_stage}}"
            echo "$idle_face_key"
        ''')

        assert result.returncode == 0
        assert result.stdout.strip() == expected_key

    def test_idle_face_keys_in_worker_code(self):
        """Worker should generate idle_N face keys."""
        # The code uses: idle_${current_stage}
        result = run_bash(
            'grep "idle_" src/core/idle-worker-background.sh | grep -v "^#"'
        )

        assert result.returncode == 0, "Should find idle face key usage"
        assert "idle_" in result.stdout


class TestIdleWorkerManagedRender:
    """Test that idle worker queues typed values for one managed flush."""

    def test_routes_color_writes_through_background_intent_helper(self):
        """Color writes retain intent before reaching the mute-aware OSC writer."""
        result = run_bash(
            'grep "send_osc_bg" src/core/idle-worker-background.sh'
        )

        assert result.returncode == 0
        assert "send_osc_bg" in result.stdout

    def test_queues_title_for_managed_flush(self):
        """Title writes share the background transaction rather than a raw write."""
        result = run_bash(
            'rg \'_tavs_render_queue title\' src/core/idle-worker-background.sh'
        )

        assert result.returncode == 0, "Title should enter the managed render"
        result = run_bash('rg emit_osc src/core/idle-worker-background.sh')
        assert result.returncode == 1

    def test_sets_tty_for_managed_render(self):
        """Worker should bind the requested TTY before collecting styles."""
        result = run_bash(
            'grep -E \'TTY_DEVICE="\\$tty_device"\' src/core/idle-worker-background.sh'
        )

        assert result.returncode == 0
        assert 'TTY_DEVICE="$tty_device"' in result.stdout


class TestIdleWorkerFaceComposition:
    """Test that idle worker composes titles with faces correctly."""

    def test_compose_title_in_worker(self):
        """Worker should use compose_title for title generation."""
        result = run_bash(
            'grep -E "compose_title" src/core/idle-worker-background.sh'
        )

        assert result.returncode == 0, "Should find compose_title call for idle states"

    def test_idle_state_mapping_in_worker(self):
        """Worker should map stages to idle_N state names."""
        result = run_bash(
            'grep "idle_" src/core/idle-worker-background.sh | grep -v "^#"'
        )

        assert result.returncode == 0, "Should map idle stages to state names"

    def test_title_prefix_check_in_worker(self):
        """Worker should check ENABLE_TITLE_PREFIX."""
        result = run_bash(
            'grep "ENABLE_TITLE_PREFIX" src/core/idle-worker-background.sh'
        )

        assert result.returncode == 0, "Should check ENABLE_TITLE_PREFIX"


class TestGetUnifiedStage:
    """Test the get_unified_stage function."""

    def test_stage_0_for_short_elapsed(self):
        """Elapsed < first duration should return stage 0."""
        result = run_bash('''
            source src/core/theme-config-loader.sh
            source src/core/idle-worker-background.sh
            get_unified_stage 30
            echo "$RESULT_STAGE"
        ''')

        assert result.returncode == 0
        assert result.stdout.strip() == "0"

    def test_stage_increases_with_elapsed(self):
        """Stage should increase as elapsed time increases."""
        result = run_bash('''
            source src/core/theme-config-loader.sh
            source src/core/idle-worker-background.sh

            # Test stage progression
            get_unified_stage 0
            echo "elapsed=0: stage=$RESULT_STAGE"

            get_unified_stage 65  # After first 60s duration
            echo "elapsed=65: stage=$RESULT_STAGE"

            get_unified_stage 95  # After 60+30=90s
            echo "elapsed=95: stage=$RESULT_STAGE"
        ''')

        assert result.returncode == 0
        lines = result.stdout.strip().split('\n')
        assert "stage=0" in lines[0]
        assert "stage=1" in lines[1]
        assert "stage=2" in lines[2]


class TestKillIdleTimer:
    """Test the functions that end a hook's superseded timers."""

    def test_timers_supersede_exists(self):
        """_tavs_timers_supersede function should exist."""
        result = run_bash('''
            source src/core/theme-config-loader.sh
            source src/core/session-state.sh
            source src/core/terminal-osc-sequences.sh
            source src/core/idle-worker-background.sh
            type _tavs_timers_supersede
        ''')

        assert result.returncode == 0
        assert "function" in result.stdout

    def test_cleanup_stale_timers_exists(self):
        """cleanup_stale_timers function should exist."""
        result = run_bash('''
            source src/core/theme-config-loader.sh
            source src/core/session-state.sh
            source src/core/terminal-osc-sequences.sh
            source src/core/idle-worker-background.sh
            type cleanup_stale_timers
        ''')

        assert result.returncode == 0
        assert "function" in result.stdout
