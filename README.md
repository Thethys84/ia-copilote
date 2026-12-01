# IA Copilote

Multi-backend desktop AI assistant and copilot widget (LM Studio, Ollama, OpenWebUI, and OpenAI-compatible servers) for the iNiR / Quickshell desktop shell.

## Widget Identifier

- **Widget folder ID**: `ia-copilote`

In the iNiR widget architecture, a custom widget's identifier matches the name of its installation directory (`ia-copilote`).

## Requirements

- **iNiR / Quickshell** (Qt Quick / Wayland desktop shell)
- **Python 3** (standard library only; no external Python packages required for `scripts/ai/iris-ai-runner.py`)
- **`curl`** (used by `CopilotService.qml` for backend health checks, model listing, and model load/unload calls)
- At least one reachable LLM backend: **LM Studio** (0.4.0+ for context loading), **Ollama**, **OpenWebUI**, or any **OpenAI-compatible** API endpoint

## Command Execution Modes

The Python runner exposes two tools to the model (`web_search` and `execute_bash`). Shell command execution is governed by three modes:

- **`restricted`** *(default)*: only strictly whitelisted read-only commands are executed. Any privilege escalation (`sudo`, `doas`, `pkexec`, `su`, `sudoedit`, `machinectl`, `systemd-run`, `runuser`, `chroot`) is immediately refused without prompting for confirmation.
- **`full`**: every command requires explicit user confirmation before execution, except commands previously saved via "Always allow" (which is never available for privileged commands).
- **`turbo`**: only whitelisted read-only commands execute without confirmation. Privilege escalation and any non-whitelisted command always require explicit confirmation. Shell chaining and redirection metacharacters (`;`, `&&`, `||`, `|`, `>`, `<`, `$(`, backticks, newlines) are unconditionally rejected.
- "Always allow" is never offered or permitted for privilege-escalation commands.
- Privilege-escalation commands are never executed automatically in any mode.

## Settings

The in-widget settings panel provides:

- **Enable model reasoning (`<think>`)** (`reasoningActive`): instructs reasoning-capable models to enable or disable step-by-step reasoning in requests (`enableReasoning` / `reasoning_effort`).
- **Show reasoning text** (`showReasoningText`): controls whether captured reasoning (`reasoning_content` or `<think>` blocks) is displayed above the answer bubble. Available even before the first response.
- **Show neural animation** (`showNeuralViz`): enables or disables the live synaptic network canvas; when turned off, the animation timer stops so it uses no CPU.
- **Backend Management**: add, edit, test, enable/disable, and switch between local or remote LLM backends.
- **Quick Prompts**: manage reusable prompt presets shown as chips above the input bar.
- **Privacy & Context**: clear conversation history, switch command execution mode (`restricted` / `full` / `turbo`), and export the session to Markdown.

## Persisted Configuration Files

User state is stored under `~/.config/inir/`:

- `~/.config/inir/iris-ai-backends.json` *(overridable via `INIR_BACKENDS_FILE`)* — configured backends list
- `~/.config/inir/iris-ai-active-backend.txt` — active backend ID *(legacy migration source: `~/.config/inir/iris-ai-backend.txt`)*
- `~/.config/inir/iris-ai-allowed-actions.json` — commands saved via "Always allow"
- `~/.config/inir/iris-ai-command-mode.json` — active command mode *(legacy migration source: `~/.config/inir/iris-ai-free-shell-mode.json`)*
- `~/.config/inir/iris-ai-quickprompts.json` — custom quick prompts
- `~/.config/inir/iris-ai-reasoning.txt` — model reasoning toggle (`1` / `0`)
- `~/.config/inir/iris-ai-show-reasoning-text.txt` — show reasoning text toggle (`1` / `0`)
- `~/.config/inir/iris-ai-show-neural-viz.txt` — show neural animation toggle (`1` / `0`)
- `~/.config/inir/iris-ai-node-count.txt` — synaptic canvas node count
- `~/.config/inir/iris-ai-model.txt` — last selected model ID
- `~/.config/inir/iris-ai-context.txt` — selected context length (LM Studio and Ollama only)
- `~/.config/inir/iris-ai-history.json` — conversation history

## Translations

UI strings use iNiR's `Translation.tr()` service with English source keys. Widget-specific catalogues live in `translations/`:

- `translations/fr_FR.json` — French
- `translations/es_419.json` — Spanish *(machine-assisted, not yet reviewed by a native speaker)*

Runner status and security messages (`scripts/ai/iris-ai-runner.py`) support `en`, `fr`, and `es` (falling back to English for other locales).

## File Structure

- `widget.json`: widget manifest (metadata, `options`, `defaultConfig`, default dimensions).
- `hub.json`: iNiR store catalogue metadata (version, permissions, authors, licence).
- `AiAgentWidget.qml`: main widget UI (synaptic canvas, model & context selector, chat bubble, settings).
- `BackendEditor.qml`: UI for adding, editing, and testing local and remote LLM backends.
- `QuickPromptEditor.qml`: quick prompt template manager.
- `MarkdownBlock.qml`: Markdown renderer for assistant answers.
- `CopilotService.qml`: autonomous non-singleton service orchestrating backends, history, and SSE streaming.
- `scripts/ai/iris-ai-runner.py`: Python runner handling HTTP/SSE communication, web search, and command execution guardrails.
- `translations/`: JSON translation catalogues loaded automatically by iNiR.

## License

GPL-3.0
