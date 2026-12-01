# Changelog

## [1.0.1] - 2026-12-01

### Changes
- **Stream-based reasoning capture**: reasoning (`reasoning_content` and `<think>`/`<thought>` blocks) is now captured from the stream independently of model-name heuristics, with `_reasoningSeenInStream` updating reasoning support dynamically per model.
- **Display toggles**: added persistent **Show reasoning text** (`showReasoningText`) and **Show neural animation** (`showNeuralViz`) settings in *Model & Reasoning*; removed the redundant `showThinking` alias.
- **Neural animation gating**: `neuralLayer` visibility and `neuralTimer.running` now depend on `showNeuralViz`, stopping the animation timer when disabled.
- **Dedicated status channel**: moved runner status messages (`web_search`, `execute_bash`, runner errors) out of `reasoning_content` into a dedicated `status_text` SSE field displayed as a subtle status line in the answer bubble.
- **Markdown link colour**: set `linkColor: root.accentColor` in `MarkdownBlock.qml` so links follow the widget's iNiR accent colour instead of Qt's default blue.
- **Translations**: added `translations/fr_FR.json` and `translations/es_419.json` UI catalogues for iNiR, translated the remaining 5 French `Translation.tr()` source keys and `Custom` label to English, and added Spanish (`es`) messages to `SECURITY_MESSAGES` in `scripts/ai/iris-ai-runner.py`.
- **Code & log cleanup**: translated QML `//` comments and remaining `console.error` / `console.warn` messages to English.
- **Translation coverage tests**: added `TestTranslationCoverage` to `scripts/dev/test_turbo_guard.py` (4 new tests, 22 tests total) checking QML catalogues, placeholders, and runner locales.

## [1.0.0] - 2026-11-30

### Changes
- **Autonomous widget**: `CopilotService.qml` instantiated locally by the widget (non-singleton) with relative resolution of the Python runner (`iris-ai-runner.py`) and scripts via `Qt.resolvedUrl()`, removing all dependencies on global installation paths.
- **Command modes and Turbo guardrails**:
  - Three command modes: `restricted` (strict whitelisted read-only inspection), `full` (mandatory interactive confirmation for each command), and `turbo`.
  - Adaptive guardrails in `turbo` mode: only whitelisted read-only commands without privilege escalation execute without confirmation.
  - Strict privilege-escalation detection (`sudo`, `doas`, `pkexec`, `su`, `sudoedit`, `machinectl`, `systemd-run`, `runuser`, `chroot`) systematically preventing confirmation bypass, including for pre-approved commands.
- **Interactive confirmation dialog**: modal card with countdown timer (45 s), command display, and explicit reason indicator (privilege escalation or non-whitelisted command).
- **Pixel resizing & magnetic snapping**: direct pixel resizing decoupled from scale factor (`freeFit` and `freeScale` locked to `1.0`), glowing stop lines, and magnetic snapping aligned with neighbouring widgets and screen margins (14 px threshold, `Alt` override).
- **Context length selector**: visible only for LM Studio and Ollama; hidden for other backends.
- The iRiS visual face is not included in this release.
- Removed the LM Studio launch script (`scripts/ai/launch-lm-studio.sh`), whose functionality had already been dropped in 0.1.0.

### Known limitations
- Context length selector and model-loading requests were verified via static analysis of QML contracts; not tested at runtime on OpenWebUI / OpenAI-compatible backends.

## [0.1.0] - 2026-11-12

### Changes
- **English translation**: full internationalisation of the UI and user-facing messages into English via `Translation.tr()`.
- **Explicit `127.0.0.1` addresses**: replaced `localhost` with explicit IPv4 `127.0.0.1` for all default local backends (ports 1234, 11434, 8000).
- **Removed LM Studio auto-launch**: completely removed automatic startup of applications or servers (`lms server start`), leaving explicit control to the user.
- **Read-only runner**: strict restriction of the Python environment to whitelisted read-only system inspection, dynamic `INIR_READ_DIRS` reading, and secure configuration passing via `stdin`.

### Known limitations
- The orchestration service and execution runner were initially loaded from the shell's central services.
- The component was not yet an autonomous standalone widget able to bundle its own service without depending on the global directory tree.

## [0.2.0] - 2026-11-12

### Changes
- **Autonomous service (`CopilotService.qml`)**: renamed and converted the service into a non-singleton component instantiated directly by the widget.
- **Local script resolution**: relative resolution of the runner (`iris-ai-runner.py`) and scripts via `Qt.resolvedUrl()` from the widget folder, removing all dependencies on global installation paths.
