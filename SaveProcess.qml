import QtQuick
import Quickshell.Io

// Gives `text` to a script that reads its standard input to the end, and closes it: left open, the script would wait
// for ever. A save asked while another runs goes next; only the last one is kept.
Process {
    id: saver
    property string _text: ""
    property var _next: null
    function save(script: var, text: string): void {
        if (saver.running) {
            saver._next = { script: script, text: text }
            return
        }
        saver.command = script
        saver._text = text
        saver.stdinEnabled = true
        saver.running = true
    }
    onStarted: {
        saver.write(saver._text)
        saver._text = ""
        saver.stdinEnabled = false
    }
    onExited: {
        const next = saver._next
        saver._next = null
        if (next) Qt.callLater(() => saver.save(next.script, next.text))
    }
}
