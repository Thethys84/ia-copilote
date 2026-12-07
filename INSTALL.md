# Installing IA Copilote from GitHub

This guide installs **version 1.2.3**. The widget is not in the iNiR Hub yet, so `inir hub install` does not find it.

## 1. Check the requirements

- **iNiR 3.2.0 or newer**: check with `inir version`, update with `inir update`.
- **`git`**, **`python3`** and **`curl`**. No Python packages are needed.
- **`notify-send`** (package `libnotify` or `libnotify-bin`), for notifications.
- **An AI server**, on this computer or on your network: LM Studio, Ollama, OpenWebUI or any OpenAI-compatible API, with at least one model installed.

## 2. Download the widget

```bash
mkdir -p ~/.config/inir/widgets
git clone --branch v1.2.3 https://github.com/Thethys84/ia-copilote.git ~/.config/inir/widgets/ia-copilote
inir restart
```

Keep the folder name `ia-copilote`: iNiR uses it as the widget's id. Git prints a note about a "detached HEAD"; that is normal when you install a tagged version.

## 3. Put it on your desktop

1. Open the widget manager:

   ```bash
   inir background toggleWidgetManager
   ```

2. Find **IA Copilote** and add it.
3. Drag it where you want it. Select it to open its sheet, where the **Look** page has the **Style** row.
4. Leave edit mode:

   ```bash
   inir background setEditMode false
   ```

## 4. Connect your AI server

LM Studio and Ollama are already listed, but **turned off**.

1. Start your AI server.
2. Click the gear on the widget, then open **Backends**.
3. Turn on your server, or choose **Add new backend**:

   | Server | Default address |
   | --- | --- |
   | LM Studio | `http://127.0.0.1:1234` |
   | Ollama | `http://127.0.0.1:11434` |
   | OpenWebUI or another server | The address you open it with, plus its API key if it needs one |

4. Make it the active backend and check that it says **Online**.
5. Go back to the settings, open **Model** and pick a model.
6. Type a question in the widget and press Enter.

API keys are saved as plain text in `~/.config/inir/iris-ai-backends.json`. Do not share that file.

## 5. Choose what the AI may run

The model can run commands on your computer. Set the limit in the settings, under **Commands**:

| Mode | What happens |
| --- | --- |
| **Restricted** (default) | Only a short list of read-only commands runs. |
| **Full** | Each command waits for your confirmation, unless you chose "Always allow" for it. |
| **Turbo** | Commands run at once, **without asking**. `sudo` opens your desktop's password window. Only commands suggested after a web search ask first. |

> **Warning:** in Turbo, a mistake by the model can change or delete any file your account can. Stay in Restricted or Full unless you accept that risk.

## The orb alone (optional)

A second widget shows only the orb, above or beside IA Copilote in any style. It comes with IA Copilote: turn on **Orb on the desktop** in the settings (under Appearance) or in the edit sheet, then place it like any widget. The first time, this adds a link named `ia-copilote-orb` in `~/.config/inir/widgets`.

## Update

Replace `vX.Y.Z` with a version from the [tags page](https://github.com/Thethys84/ia-copilote/tags):

```bash
cd ~/.config/inir/widgets/ia-copilote
git fetch --tags
git checkout vX.Y.Z
inir restart
```

Your settings and conversations are kept.

## Uninstall

Remove the widget from your desktop in edit mode, then:

```bash
rm -rf ~/.config/inir/widgets/ia-copilote ~/.config/inir/widgets/ia-copilote-orb
inir restart
```

This keeps your backends, API keys and conversation history. To delete those too:

```bash
rm -f ~/.config/inir/iris-ai-*
```

Exported conversations stay in `~/Documents/INIR-AI`, or in the folder you picked.

## Troubleshooting

| Problem | What to do |
| --- | --- |
| IA Copilote is not in the widget manager | Check that `~/.config/inir/widgets/ia-copilote/widget.json` exists, then run `inir restart`. |
| `git clone` says the folder already exists | The widget is already there: follow [Update](#update). If you copied it without git, move that folder out of `widgets/` first. |
| The backend is **Offline** | Check that the server is running and the address is right. For LM Studio: `curl http://127.0.0.1:1234/v1/models`. For Ollama: `curl http://127.0.0.1:11434/api/tags`. |
| No model is listed | Download a model in your AI server first, and check that the right backend is active. |
| The widget is blank or behaves oddly | Run `inir logs --issues` and include the output in a [GitHub issue](https://github.com/Thethys84/ia-copilote/issues). Remove anything private first. |

See the [README](README.md) for styles, slash commands and every setting.
