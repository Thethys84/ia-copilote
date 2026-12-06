#!/usr/bin/env python3
"""
Unit tests for Turbo mode guardrails, privilege detection, and execute_bash_cmd in iris-ai-runner.py.
All tests run in simulated mode with mocked subprocess and queues (no real or privileged commands).
"""

import importlib.util
import io
import glob
import json
import os
import queue
import re
import shutil
import subprocess
import sys
import unittest
from unittest.mock import patch, MagicMock

# Import direct sans effet de bord du module iris-ai-runner.py
REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
RUNNER_PATH = os.path.join(REPO_ROOT, "scripts", "ai", "iris-ai-runner.py")

spec = importlib.util.spec_from_file_location("iris_ai_runner", RUNNER_PATH)
runner = importlib.util.module_from_spec(spec)
sys.modules["iris_ai_runner"] = runner
spec.loader.exec_module(runner)


class TestTurboGuard(unittest.TestCase):
    """Test suite verifying privilege escalation detection and Turbo whitelist guardrails."""

    def test_is_elevated_command_positive(self):
        """Privilege escalation binaries must be detected in tokens or normalized commands."""
        test_cases = [
            "sudo ls",
            "doas ls",
            "pkexec id",
            "su -c ls",
            "/usr/bin/sudo ls",
            "/bin/su - root",
            "sudoedit /etc/hosts",
            "machinectl shell",
            "systemd-run --pty bash",
            "runuser -u root ls",
            "chroot /mnt",
        ]
        for cmd in test_cases:
            tokens = cmd.split()
            with self.subTest(cmd=cmd):
                self.assertTrue(
                    runner.is_elevated_command(tokens, normalized_cmd=cmd),
                    f"Expected is_elevated_command to be True for: {cmd}"
                )

    def test_is_elevated_command_negative(self):
        """Standard non-privileged commands must NOT be flagged as elevated."""
        safe_cases = [
            "ls -la",
            "git status",
            "cat /etc/os-release",
            "uname -a",
            "df -h",
            "which python3",
            "whereis bash",
            "uptime",
            "free -m",
            "wc -l /var/log/pacman.log",
        ]
        for cmd in safe_cases:
            tokens = cmd.split()
            with self.subTest(cmd=cmd):
                self.assertFalse(
                    runner.is_elevated_command(tokens, normalized_cmd=cmd),
                    f"Expected is_elevated_command to be False for: {cmd}"
                )

    def test_check_skip_confirmation_whitelisted(self):
        """In Turbo mode, safe whitelisted read commands skip confirmation."""
        cmd = "ls -la"
        tokens = ["ls", "-la"]
        final_tokens = ["/usr/bin/ls", "-la"]
        skip, is_elev, pre = runner.check_skip_confirmation(
            base_cmd="ls",
            tokens=tokens,
            final_tokens=final_tokens,
            normalized_cmd=cmd,
            command_mode="turbo"
        )
        self.assertTrue(skip, "Whitelisted read command in turbo should skip confirmation")
        self.assertFalse(is_elev)

    def test_check_skip_confirmation_elevated(self):
        """In Turbo mode, elevated commands MUST NOT skip confirmation."""
        elev_cmds = ["pkexec id", "doas ls", "sudo whoami", "su -"]
        for cmd in elev_cmds:
            tokens = cmd.split()
            final_tokens = list(tokens)
            skip, is_elev, pre = runner.check_skip_confirmation(
                base_cmd=tokens[0],
                tokens=tokens,
                final_tokens=final_tokens,
                normalized_cmd=cmd,
                command_mode="turbo"
            )
            with self.subTest(cmd=cmd):
                self.assertFalse(skip, f"Elevated command {cmd} must require confirmation")
                self.assertTrue(is_elev)

    def test_check_skip_confirmation_non_whitelisted(self):
        """In Turbo mode, non-whitelisted commands (rm, sh, etc.) require confirmation."""
        non_wl = ["rm -rf /tmp/x", "sh -c ls", "systemctl status"]
        for cmd in non_wl:
            tokens = cmd.split()
            skip, is_elev, pre = runner.check_skip_confirmation(
                base_cmd=tokens[0],
                tokens=tokens,
                final_tokens=list(tokens),
                normalized_cmd=cmd,
                command_mode="turbo"
            )
            with self.subTest(cmd=cmd):
                self.assertFalse(skip, f"{cmd} is not whitelisted and must require confirmation")

    def test_full_mode_always_requires_confirmation(self):
        """In Full mode, whitelisted commands still require interactive confirmation (unchanged)."""
        cmd = "ls -la"
        tokens = ["ls", "-la"]
        final_tokens = ["/usr/bin/ls", "-la"]
        skip, is_elev, pre = runner.check_skip_confirmation(
            base_cmd="ls",
            tokens=tokens,
            final_tokens=final_tokens,
            normalized_cmd=cmd,
            command_mode="full"
        )
        self.assertFalse(skip, "Full mode must always ask for confirmation when not pre-approved")

    def test_pre_approved_elevated_command_blocked(self):
        """Privilege escalation cannot be pre-approved; confirmation is always required."""
        cmd = "pkexec id"
        tokens = ["pkexec", "id"]
        final_tokens = ["/usr/bin/pkexec", "id"]
        allowed_actions = ["pkexec id"]
        skip, is_elev, pre = runner.check_skip_confirmation(
            base_cmd="pkexec",
            tokens=tokens,
            final_tokens=final_tokens,
            normalized_cmd=cmd,
            command_mode="full",
            allowed_actions=allowed_actions
        )
        self.assertFalse(skip, "Pre-approved privilege elevation must still require confirmation")
        self.assertFalse(pre, "action_pre_approved must be False when command is elevated")
        self.assertTrue(is_elev)


class TestExecuteBashCmdSimulation(unittest.TestCase):
    """Test suite verifying execute_bash_cmd in production with mock subprocess and queues."""

    def setUp(self):
        # Assure une résolution simulée des binaires système même si non installés (ex: doas)
        self.which_patcher = patch(
            "shutil.which",
            side_effect=lambda cmd, **kw: f"/usr/bin/{cmd}"
        )
        self.which_patcher.start()

    def tearDown(self):
        self.which_patcher.stop()

    @patch("subprocess.run")
    def test_turbo_whitelisted_executes_directly(self, mock_run):
        """Whitelisted read commands in Turbo mode execute directly via subprocess.run without confirmation."""
        mock_proc = MagicMock()
        mock_proc.returncode = 0
        mock_proc.stdout = "Linux myhost 6.12.0"
        mock_proc.stderr = ""
        mock_run.return_value = mock_proc

        with patch("sys.stdout", new_callable=io.StringIO):
            res = runner.execute_bash_cmd("uname -a", full_active=True, command_mode="turbo")

        self.assertTrue(res.allowed, "Whitelisted uname command should succeed in turbo mode")
        mock_run.assert_called_once()

    @patch("subprocess.run")
    def test_chaining_and_metacharacters_rejected(self, mock_run):
        """
        Commands containing shell metacharacters (; & | $( ` > < newline)
        must be rejected or require confirmation, and NEVER execute subprocess.run.
        """
        chaining_cases = [
            "ls;rm x",
            "ls ; rm x",
            'ls";"rm x',
            "ls&&id",
            "ls|sh",
            "ls$(id)",
            "ls`id`",
            "ls\nrm x",
            "ls>/tmp/x",
            "ls<x",
        ]

        for cmd in chaining_cases:
            mock_run.reset_mock()
            with self.subTest(cmd=cmd):
                with patch("sys.stdout", new_callable=io.StringIO):
                    res = runner.execute_bash_cmd(cmd, full_active=True, command_mode="full", stdin_queue=None)
                self.assertFalse(res.allowed, f"Expected allowed=False for: {cmd!r}")
                self.assertEqual(mock_run.call_count, 0, f"Expected subprocess.run call count == 0 for: {cmd!r}")
                self.assertTrue(
                    "[ACTION_REFUSED]" in res.text or "[ACTION_NOT_ALLOWED]" in res.text,
                    f"Expected [ACTION_REFUSED] or [ACTION_NOT_ALLOWED] in res.text for: {cmd!r}"
                )

    @patch("subprocess.run")
    def test_dangerous_commands_no_subprocess_without_confirmation(self, mock_run):
        """sed, find, sort, awk, git, env, xargs, tee must not call subprocess.run without confirmation."""
        dangerous_commands = [
            "sed -i e /tmp/file",
            "find /tmp -name test",
            "sort -o /tmp/x /tmp/y",
            "awk 'BEGIN{print 1}'",
            "git status",
            "env ls",
            "xargs ls",
            "tee /tmp/x",
        ]
        for cmd in dangerous_commands:
            mock_run.reset_mock()
            with self.subTest(cmd=cmd):
                fake_stdout = io.StringIO()
                with patch("sys.stdout", fake_stdout):
                    res = runner.execute_bash_cmd(cmd, full_active=True, command_mode="full", stdin_queue=None)
                self.assertFalse(res.allowed, f"Expected allowed=False without confirmation for: {cmd}")
                self.assertEqual(mock_run.call_count, 0, f"Expected subprocess.run not called for: {cmd}")
                output = fake_stdout.getvalue()
                self.assertIn("confirmation_request", output, f"Expected confirmation_request for {cmd}")

    @patch("subprocess.run")
    def test_privilege_elevation_no_subprocess_without_confirmation(self, mock_run):
        """sudo, doas, pkexec, su in turbo must not call subprocess.run without confirmation."""
        elev_cases = [
            "sudo ls",
            "doas whoami",
            "pkexec id",
            "su -c whoami",
        ]
        for cmd in elev_cases:
            mock_run.reset_mock()
            with self.subTest(cmd=cmd):
                fake_stdout = io.StringIO()
                with patch("sys.stdout", fake_stdout):
                    res = runner.execute_bash_cmd(cmd, full_active=True, command_mode="full", stdin_queue=None)
                self.assertFalse(res.allowed, f"Expected allowed=False without confirmation for: {cmd}")
                self.assertEqual(mock_run.call_count, 0, f"Expected subprocess.run not called for: {cmd}")
                output = fake_stdout.getvalue()
                self.assertIn("confirmation_request", output)

    @patch("subprocess.run")
    def test_sed_inplace_unit_test(self, mock_run):
        """Unit test replacing manual test for 'sed -i e /tmp/file' with strict assertions."""
        fake_stdout = io.StringIO()
        with patch("sys.stdout", fake_stdout):
            res = runner.execute_bash_cmd("sed -i e /tmp/file", full_active=True, command_mode="full", stdin_queue=None)
        self.assertFalse(res.allowed)
        self.assertEqual(mock_run.call_count, 0)
        output = fake_stdout.getvalue()
        self.assertIn("confirmation_request", output)
        self.assertIn("sed -i e /tmp/file", output)

    @patch("subprocess.run")
    def test_restricted_sed_rejected_no_confirmation_request(self, mock_run):
        """In restricted mode, 'sed -i e /tmp/file' must give allowed=False, 0 subprocess.run calls, and no confirmation_request."""
        fake_stdout = io.StringIO()
        with patch("sys.stdout", fake_stdout):
            res = runner.execute_bash_cmd("sed -i e /tmp/file", full_active=False, command_mode="restricted", stdin_queue=None)
        self.assertFalse(res.allowed)
        self.assertEqual(mock_run.call_count, 0)
        output = fake_stdout.getvalue()
        self.assertNotIn("confirmation_request", output)
        self.assertIn("[ACTION_NOT_ALLOWED]", res.text)

    @patch("subprocess.run")
    def test_restricted_sudo_rejected_with_privileges_required(self, mock_run):
        """In restricted mode, 'sudo ls' must be directly refused with privileges_required and 0 subprocess.run calls."""
        fake_stdout = io.StringIO()
        with patch("sys.stdout", fake_stdout):
            res = runner.execute_bash_cmd("sudo ls", full_active=False, command_mode="restricted", stdin_queue=None)
        self.assertFalse(res.allowed)
        self.assertEqual(mock_run.call_count, 0)
        output = fake_stdout.getvalue()
        self.assertNotIn("confirmation_request", output)
        self.assertIn("[PRIVILEGES_REQUIRED]", res.text)

    @patch("subprocess.run")
    def test_restricted_every_elevation_binary_rejected(self, mock_run):
        """In restricted mode, every binary in ELEVATED_BINARIES (doas, pkexec, su, ...) must be refused like sudo."""
        for binary in sorted(runner.ELEVATED_BINARIES):
            with self.subTest(binary=binary):
                mock_run.reset_mock()
                fake_stdout = io.StringIO()
                with patch("sys.stdout", fake_stdout):
                    res = runner.execute_bash_cmd(f"{binary} ls", full_active=False, command_mode="restricted", stdin_queue=None)
                self.assertFalse(res.allowed)
                self.assertEqual(mock_run.call_count, 0)
                self.assertNotIn("confirmation_request", fake_stdout.getvalue())
                self.assertIn("[PRIVILEGES_REQUIRED]", res.text)

    @patch("subprocess.run")
    def test_turbo_confirmed_execution_with_queue(self, mock_run):
        """When an unlisted command is confirmed via stdin_queue, it executes via subprocess.run."""
        mock_proc = MagicMock()
        mock_proc.returncode = 0
        mock_proc.stdout = "branch main"
        mock_proc.stderr = ""
        mock_run.return_value = mock_proc

        test_q = queue.Queue()

        real_write = io.StringIO()

        def custom_write(s):
            real_write.write(s)
            val = real_write.getvalue()
            if "event: confirmation_request" in val and "data: " in val:
                try:
                    for line in val.splitlines():
                        if line.startswith("data: "):
                            data = json.loads(line[6:])
                            req_id = data.get("request_id")
                            if req_id and test_q.empty():
                                test_q.put(f"CONFIRM {req_id}")
                except Exception:
                    pass

        with patch("sys.stdout.write", side_effect=custom_write), patch("sys.stdout.flush"):
            res = runner.execute_bash_cmd("git status", full_active=True, command_mode="turbo", stdin_queue=test_q)

        self.assertTrue(res.allowed, "Confirmed git command should execute successfully")
        mock_run.assert_called_once()


def extract_braced_block(text: str, start_pos: int = 0):
    """
    Finds the first '{' at or after start_pos, then extracts up to the matching '}'.
    Returns (block_text, open_brace_idx, close_brace_idx).
    """
    open_brace_idx = text.find("{", start_pos)
    if open_brace_idx == -1:
        return None, -1, -1

    depth = 0
    in_string = None
    escape = False

    for idx in range(open_brace_idx, len(text)):
        ch = text[idx]
        if escape:
            escape = False
            continue
        if ch == "\\":
            escape = True
            continue
        if in_string:
            if ch == in_string:
                in_string = None
        else:
            if ch in ('"', "'", "`"):
                in_string = ch
            elif ch == "{":
                depth += 1
            elif ch == "}":
                depth -= 1
                if depth == 0:
                    return text[open_brace_idx + 1:idx], open_brace_idx, idx

    return None, -1, -1


class TestTurboPass(unittest.TestCase):
    """Turbo turns nothing down and asks nothing: what the strict rules would refuse runs in a shell at once.
    Only a command suggested after a web search is asked first."""

    def _answer(self, verb):
        q = queue.Queue()
        written = io.StringIO()

        def write(text):
            written.write(text)
            for line in written.getvalue().splitlines():
                if line.startswith("data: ") and q.empty():
                    data = json.loads(line[6:])
                    if "command" in data:
                        q.put(f"{verb} " + data["request_id"])
        return q, written, write

    def _run(self, cmd, verb, web=False):
        q, written, write = self._answer(verb)
        proc = MagicMock(returncode=0, stdout="ok", stderr="")
        with patch("subprocess.run", return_value=proc) as run, \
             patch("sys.stdout.write", side_effect=write), patch("sys.stdout.flush"):
            res = runner.execute_bash_cmd(cmd, full_active=True, command_mode="turbo", stdin_queue=q, from_web_context=web)
        return res, written.getvalue(), run

    def test_refused_kinds_run_in_shell_without_question(self):
        for cmd in ("inir update --dry-run", "ls ~ | wc -l", "rm -rf /tmp/claude-test-x", "ssh host uptime",
                    "cat /etc/shadow", "./script.sh", "echo $HOME > /tmp/x"):
            res, out, run = self._run(cmd, "DENY")
            self.assertNotIn("confirmation_request", out, cmd)
            self.assertTrue(res.allowed, cmd)
            self.assertEqual(run.call_args[0][0], ["bash", "-lc", cmd], cmd)

    def test_web_suggestion_denied_never_runs(self):
        res, out, run = self._run("inir update", "DENY", web=True)
        self.assertIn("confirmation_request", out)
        self.assertFalse(res.allowed)
        run.assert_not_called()

    def test_plain_read_still_runs_without_question(self):
        res, out, run = self._run("uname -a", "CONFIRM")
        self.assertNotIn("confirmation_request", out)
        self.assertTrue(res.allowed)
        self.assertNotEqual(run.call_args[0][0][0], "bash")

    def test_web_suggestion_is_asked_then_runs(self):
        res, out, run = self._run("uname -a", "CONFIRM", web=True)
        self.assertIn("confirmation_request", out)
        self.assertTrue(res.allowed)
        self.assertEqual(run.call_args[0][0], ["bash", "-lc", "uname -a"])

    def test_sudo_goes_through_pkexec(self):
        with patch("shutil.which", side_effect=lambda c, **kw: "/usr/bin/" + c):
            res, out, run = self._run("sudo pacman -Syu", "DENY")
        self.assertNotIn("confirmation_request", out)
        self.assertEqual(run.call_args[0][0], ["bash", "-lc", "pkexec pacman -Syu"])

    def test_full_mode_still_refuses(self):
        with patch("subprocess.run") as run, patch("sys.stdout", new_callable=io.StringIO):
            res = runner.execute_bash_cmd("ls ~ | wc -l", full_active=True, command_mode="full")
        self.assertFalse(res.allowed)
        run.assert_not_called()


class TestBackendLoadModelPayload(unittest.TestCase):
    """Static analysis tests verifying loadModel and sendUserMessage context support in CopilotService.qml."""

    def test_load_model_payload_static_analysis(self):
        """Extract loadModel from CopilotService.qml via balanced braces and statically verify context keys."""
        service_file = os.path.join(os.path.dirname(__file__), "..", "..", "CopilotService.qml")
        with open(service_file, "r", encoding="utf-8") as f:
            content = f.read()

        # 1. Verify supportsContextLength definition
        self.assertIn(
            'readonly property bool supportsContextLength: root.activeBackendType === "lmstudio" || root.activeBackendType === "ollama"',
            content
        )

        # 2. Extract loadModel body by balanced braces
        func_pos = content.find("function loadModel(")
        self.assertNotEqual(func_pos, -1, "function loadModel must be found in CopilotService.qml")
        body, b_start, b_end = extract_braced_block(content, func_pos)
        self.assertIsNotNone(body, "loadModel body must be extracted")
        self.assertTrue(0 < b_end < len(content), "Closing brace must be found before end of file")

        # 3. Guard if (!root.supportsContextLength) must appear before endpoint / payload definitions
        guard_pos = body.find("if (!root.supportsContextLength)")
        self.assertNotEqual(guard_pos, -1, "Guard 'if (!root.supportsContextLength)' must exist in loadModel")
        for term in ["var endpoint", "let endpoint", "endpoint =", "payload ="]:
            term_pos = body.find(term)
            if term_pos != -1:
                self.assertLess(guard_pos, term_pos, f"Guard must appear before '{term}'")

        # 4. Ollama branch extracted by balanced braces: contains num_ctx under options, no context_length
        ollama_branch_pos = body.find('if (root.activeBackendType === "ollama")')
        self.assertNotEqual(ollama_branch_pos, -1, "Ollama branch must exist in loadModel")
        ollama_block, o_start, o_end = extract_braced_block(body, ollama_branch_pos)
        self.assertIsNotNone(ollama_block, "Ollama block must be extracted by balanced braces")
        self.assertIn('"num_ctx"', ollama_block)
        self.assertIn('"options"', ollama_block)
        self.assertNotIn('"context_length"', ollama_block)

        # 5. LM Studio (else) branch extracted by balanced braces: contains context_length, no num_ctx or options
        else_branch_pos = body.find("else", o_end)
        self.assertNotEqual(else_branch_pos, -1, "else branch must exist in loadModel after Ollama branch")
        else_block, e_start, e_end = extract_braced_block(body, else_branch_pos)
        self.assertIsNotNone(else_block, "else block must be extracted by balanced braces")
        self.assertIn('"context_length"', else_block)
        self.assertNotIn('"num_ctx"', else_block)
        self.assertNotIn('"options"', else_block)

    def test_send_user_message_context_gated(self):
        """Extract sendUserMessage by balanced braces and verify contextLength gating and absence in initial literal."""
        service_file = os.path.join(os.path.dirname(__file__), "..", "..", "CopilotService.qml")
        with open(service_file, "r", encoding="utf-8") as f:
            content = f.read()

        sum_pos = content.find("function sendUserMessage(")
        self.assertNotEqual(sum_pos, -1, "function sendUserMessage must be found in CopilotService.qml")
        body, s_start, s_end = extract_braced_block(content, sum_pos)
        self.assertIsNotNone(body, "sendUserMessage body must be extracted")
        self.assertTrue(0 < s_end < len(content), "Closing brace must be found before end of file")

        # Verify initial payload literal does not contain contextLength:
        payload_decl_pos = body.find("const payload =")
        self.assertNotEqual(payload_decl_pos, -1, "const payload = must be found in sendUserMessage")
        payload_literal, p_start, p_end = extract_braced_block(body, payload_decl_pos)
        self.assertIsNotNone(payload_literal, "payload object literal must be extracted")
        self.assertNotIn('"contextLength":', payload_literal, "Initial payload literal must not contain 'contextLength':")
        self.assertNotIn("contextLength:", payload_literal, "Initial payload literal must not contain contextLength:")

        # Verify assignment payload["contextLength"] exists only in a block conditioned by root.supportsContextLength
        assign_pos = body.find('payload["contextLength"]')
        if assign_pos == -1:
            assign_pos = body.find('payload.contextLength')
        self.assertNotEqual(assign_pos, -1, "Assignment to payload contextLength must exist")

        # Find all enclosing if blocks wrapping assign_pos
        enclosing_ifs = []
        for match in re.finditer(r'\bif\s*\(', body[:assign_pos]):
            if_pos = match.start()
            block, b_start, b_end = extract_braced_block(body, if_pos)
            if b_start != -1 and b_start < assign_pos < b_end:
                cond_text = body[if_pos:b_start]
                enclosing_ifs.append((if_pos, cond_text, block))

        self.assertTrue(len(enclosing_ifs) > 0, "assign_pos must be inside an enclosing if block")
        innermost_if = enclosing_ifs[-1]
        self.assertIn("root.supportsContextLength", innermost_if[1], "Innermost enclosing if condition must contain root.supportsContextLength")

    def test_copilot_service_qml_contract(self):
        """Verify that CopilotService.qml strictly enforces supportsContextLength contract across reading and writing."""
        service_file = os.path.join(os.path.dirname(__file__), "..", "..", "CopilotService.qml")
        with open(service_file, "r", encoding="utf-8") as f:
            content = f.read()

        # Check property definition
        self.assertIn('readonly property bool supportsContextLength: root.activeBackendType === "lmstudio" || root.activeBackendType === "ollama"', content)

        # Check guard in loadModel
        self.assertIn('if (!root.supportsContextLength)', content)

        # Check guard in onActiveContextLengthChanged
        self.assertIn('!root.supportsContextLength', content)

        # Check guard in loadContextProcess onExited
        self.assertIn('root.supportsContextLength', content)


class TestTranslationCoverage(unittest.TestCase):
    """Vérifie la couverture des traductions : catalogues QML et dictionnaire du runner."""

    REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
    CATALOG_DIR = os.path.join(REPO_ROOT, "translations")
    # Every QML file of the widget: the host, its components, the styles and the family faces.
    QML_FILES = sorted(
        os.path.relpath(f, REPO_ROOT)
        for pattern in ("*.qml", "styles/*.qml", "faces/*.qml")
        for f in glob.glob(os.path.join(REPO_ROOT, pattern))
    )

    @staticmethod
    def _tr_keys():
        pat = re.compile(r'Translation\.tr\(\s*"((?:[^"\\]|\\.)*)"\s*\)', re.S)
        keys = set()
        base = TestTranslationCoverage.REPO_ROOT
        for f in TestTranslationCoverage.QML_FILES:
            with open(os.path.join(base, f), encoding="utf-8") as fh:
                for m in pat.finditer(fh.read()):
                    keys.add(json.loads('"' + m.group(1) + '"'))
        # The edit sheet's rows come from the manifest: their labels and choices are translated too.
        with open(os.path.join(base, "widget.json"), encoding="utf-8") as fh:
            for option in json.load(fh).get("options", []):
                keys.add(option["label"])
                for choice in option.get("choices", []):
                    keys.add(choice[1])
        return keys

    def _catalog(self, locale):
        path = os.path.join(self.CATALOG_DIR, f"{locale}.json")
        with open(path, encoding="utf-8") as fh:
            return json.load(fh)

    def test_every_tr_key_in_each_catalog(self):
        keys = self._tr_keys()
        for locale in ("fr_FR", "es_419"):
            missing = keys - set(self._catalog(locale))
            self.assertEqual(missing, set(), f"{locale} : clés Translation.tr manquantes")

    def test_no_catalog_key_is_unused(self):
        keys = self._tr_keys()
        for locale in ("fr_FR", "es_419"):
            extra = set(self._catalog(locale)) - keys
            self.assertEqual(extra, set(), f"{locale} : clés inutilisées dans le code")

    def test_placeholders_match(self):
        pat = re.compile(r'%\d+')
        for locale in ("fr_FR", "es_419"):
            for k, v in self._catalog(locale).items():
                self.assertEqual(sorted(pat.findall(k)), sorted(pat.findall(v)),
                                 f"{locale} : placeholders différents pour {k!r}")

    def test_runner_locales_match_english(self):
        import importlib.util as ilu
        spec = ilu.spec_from_file_location("runner_check", RUNNER_PATH)
        mod = ilu.module_from_spec(spec)
        spec.loader.exec_module(mod)
        en = set(mod.SECURITY_MESSAGES["en"])
        for lang in ("fr", "es"):
            self.assertEqual(en - set(mod.SECURITY_MESSAGES[lang]), set(),
                             f"runner : clés manquantes en {lang}")
            self.assertEqual(set(mod.SECURITY_MESSAGES[lang]) - en, set(),
                             f"runner : clés en trop en {lang}")


if __name__ == "__main__":
    unittest.main()

