pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import qs.modules.common
import qs.modules.common.widgets
import qs.modules.common.functions

Item {
    id: root

    signal copyRequested(string text)

    property string markdownText: ""
    property color textColor: Appearance.colors.colText
    property color textMutedColor: Appearance.colors.colSubtext
    property color accentColor: Appearance.colors.colPrimary
    property color bgBlockColor: Appearance.colors.colLayer2
    property color borderBlockColor: Appearance.colors.colOutlineVariant
    property real scaleFactor: 1.0
    property int baseFontSize: 12
    property string fontFamily: Qt.application.font.family

    implicitWidth: mainCol.implicitWidth
    implicitHeight: mainCol.implicitHeight

    function sanitizeText(raw: string): string {
        if (!raw) return ""
        // Escape raw HTML tags
        let s = raw.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")

        // Headings
        s = s.replace(/^### (.*$)/gm, "<b><font size=\"+1\">$1</font></b><br/>")
        s = s.replace(/^## (.*$)/gm, "<b><font size=\"+2\">$1</font></b><br/>")
        s = s.replace(/^# (.*$)/gm, "<b><font size=\"+3\">$1</font></b><br/>")

        // Inline formatting
        s = s.replace(/\*\*(.*?)\*\*/g, "<b>$1</b>")
        s = s.replace(/\*(.*?)\*/g, "<i>$1</i>")
        s = s.replace(/`([^`]+)`/g, "<font face=\"monospace\" color=\"" + root.accentColor + "\">$1</font>")

        // Safe Links: ONLY https:// allowed. Any other scheme is stripped to safe text.
        s = s.replace(/\[([^\]]+)\]\(([^)]+)\)/g, function(match, label, url) {
            let cleanUrl = url.trim()
            if (cleanUrl.toLowerCase().startsWith("https://")) {
                let escapedUrl = cleanUrl.replace(/"/g, "&quot;").replace(/'/g, "&#39;")
                return "<a href=\"" + escapedUrl + "\" style=\"color: " + root.accentColor + ";\">" + label + "</a>"
            } else {
                return label + " (" + cleanUrl + " [insecure])"
            }
        })

        s = s.replace(/\n/g, "<br/>")
        return s
    }

    // A terminal prints text, not markdown (Console): the emphasis marks go, code and lists stay as written; tables are drawn.
    property bool terminal: false
    property string cursor: ""                  // after the last word, in a terminal
    function plain(t: string): string {
        return t.replace(/\*\*([^*\n]+)\*\*/g, "$1").replace(/__([^_\n]+)__/g, "$1")
            .replace(/(^|[^*])\*([^*\n]+)\*/g, "$1$2").replace(/`([^`\n]+)`/g, "$1").replace(/^#{1,6}\s+/gm, "")
    }

    function tableStarts(lines: var, i: int): bool {
        const line = lines[i].trim(), next = (lines[i + 1] ?? "").trim()
        if (line.length > 1 && line.startsWith("|") && line.endsWith("|")) return true
        return line.includes("|") && next.includes("|") && /^\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?$/.test(next)
    }
    // After its line of dashes a table takes any row with a bar; a row still arriving may lack its last one.
    function tableGoesOn(line: string, ruled: bool): bool {
        const t = line.trim()
        return t.startsWith("|") || (t.includes("|") && !t.startsWith("```") && (ruled || /^[ |:-]+$/.test(t)))
    }
    // "\\|" is a bar in the text, not between two cells.
    function tableCells(line: string): var {
        const bare = line.trim().replace(/\\\|/g, "\u0001").replace(/^\|/, "").replace(/\|$/, "")
        return bare.split("|").map(c => c.replace(/\u0001/g, "|").trim())
    }

    function parseBlocks(raw: string): var {
        if (!raw) return []
        const lines = raw.split("\n")
        const blocks = []
        let i = 0
        const n = lines.length

        while (i < n) {
            const line = lines[i]
            const trimmed = line.trim()

            // 1. Horizontal Rule (***, ---, ___)
            if (!root.terminal && /^(\*{3,}|-{3,}|_{3,})$/.test(trimmed)) {
                blocks.push({ type: "hr" })
                i++
                continue
            }

            // 2. Code Block
            if (!root.terminal && trimmed.startsWith("```")) {
                const lang = trimmed.slice(3).trim()
                const codeLines = []
                i++
                let closed = false
                while (i < n) {
                    if (lines[i].trim().startsWith("```")) {
                        closed = true
                        i++
                        break
                    }
                    codeLines.push(lines[i])
                    i++
                }
                blocks.push({
                    type: "code",
                    lang: lang,
                    content: codeLines.join("\n")
                })
                continue
            }

            // 3. Table (GFM): a row of bars, or any row over a line of dashes
            if (root.tableStarts(lines, i)) {
                const rows = [root.tableCells(lines[i++])]
                while (i < n && root.tableGoesOn(lines[i], rows.length > 1)) rows.push(root.tableCells(lines[i++]))
                const isSep = r => r.length > 0 && r.every(c => /^:?-+:?$/.test(c))
                let headers = []
                let dataRows = []
                if (rows.length >= 2 && isSep(rows[1])) {
                    headers = rows[0]
                    dataRows = rows.slice(2)
                } else if (rows.length === 1 && !isSep(rows[0])) {
                    headers = rows[0]
                } else {
                    dataRows = rows
                }
                const numCols = Math.max(headers.length, (dataRows.length > 0 ? Math.max(...dataRows.map(r => r.length)) : 1), 1)
                if (headers.length > 0) {
                    while (headers.length < numCols) headers.push("")
                }
                for (let r = 0; r < dataRows.length; r++) {
                    while (dataRows[r].length < numCols) dataRows[r].push("")
                }
                blocks.push({
                    type: "table",
                    headers: headers,
                    rows: dataRows,
                    numCols: numCols
                })
                continue
            }

            // 4. Regular Text
            let fenced = root.terminal && trimmed.startsWith("```")
            const textLines = [line]
            i++
            while (i < n) {
                const nextTrim = lines[i].trim()
                if (root.terminal && nextTrim.startsWith("```")) fenced = !fenced
                if (!fenced && root.tableStarts(lines, i)) break
                if (!root.terminal && (nextTrim.startsWith("```") || /^(\*{3,}|-{3,}|_{3,})$/.test(nextTrim))) break
                textLines.push(lines[i])
                i++
            }
            blocks.push({
                type: "text",
                content: textLines.join("\n")
            })
        }
        return blocks
    }

    readonly property var blocks: {
        const list = parseBlocks(root.markdownText)
        if (root.cursor.length === 0) return list
        const last = list[list.length - 1]
        if (last?.type === "text") last.content += " " + root.cursor
        else list.push({ type: "text", content: root.cursor })
        return list
    }

    ColumnLayout {
        id: mainCol
        width: parent.width
        spacing: Math.round(6 * root.scaleFactor)

        Repeater {
            // By number: the blocks already there stay while the answer grows.
            model: root.blocks.length
            delegate: Item {
                id: blockDelegate
                required property int index
                readonly property var modelData: root.blocks[blockDelegate.index] ?? ({ type: "" })
                Layout.fillWidth: true
                implicitHeight: blockCol.implicitHeight

                ColumnLayout {
                    id: blockCol
                    width: parent.width
                    spacing: 4

                    // 1. Horizontal Rule (***)
                    Rectangle {
                        visible: modelData.type === "hr"
                        Layout.fillWidth: true
                        implicitHeight: 1
                        color: root.borderBlockColor
                    }

                    // 2. Code Block
                    Rectangle {
                        visible: modelData.type === "code"
                        Layout.fillWidth: true
                        implicitHeight: codeText.implicitHeight + Math.round(16 * root.scaleFactor)
                        color: root.bgBlockColor
                        radius: 6
                        border.width: 1
                        border.color: root.borderBlockColor

                        Text {
                            id: codeText
                            textFormat: Text.PlainText
                            anchors.fill: parent
                            anchors.margins: Math.round(8 * root.scaleFactor)
                            font.family: "monospace"
                            font.pixelSize: Math.round(root.baseFontSize * 0.95 * root.scaleFactor)
                            color: root.textMutedColor
                            text: modelData.type === "code" ? modelData.content : ""
                            wrapMode: Text.Wrap
                        }

                        // Bouton Copier le code
                        Rectangle {
                            anchors.top: parent.top
                            anchors.right: parent.right
                            anchors.margins: Math.round(6 * root.scaleFactor)
                            implicitWidth: Math.round(20 * root.scaleFactor)
                            implicitHeight: Math.round(20 * root.scaleFactor)
                            radius: 4
                            color: ColorUtils.applyAlpha(root.textColor, codeCopyHov.hovered ? 0.22 : 0.08)
                            MaterialSymbol { anchors.centerIn: parent; text: "content_copy"; iconSize: 12; color: root.textColor }
                            HoverHandler { id: codeCopyHov; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                gesturePolicy: TapHandler.WithinBounds
                                onTapped: root.copyRequested(modelData.content)
                            }
                        }
                    }

                    // 3. Table (GFM)
                    Flickable {
                        id: tableFlick
                        visible: modelData.type === "table"
                        Layout.fillWidth: true
                        implicitHeight: tableCol.implicitHeight + (tableFlick.contentWidth > tableFlick.width ? Math.round(8 * root.scaleFactor) : 0)
                        contentWidth: Math.max(width, (modelData.numCols || 1) * Math.round(110 * root.scaleFactor))
                        contentHeight: tableCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.horizontal: ScrollBar { policy: ScrollBar.AsNeeded; implicitHeight: 4 }

                        ColumnLayout {
                            id: tableCol
                            width: tableFlick.contentWidth
                            spacing: 2

                            // Table Headers
                            RowLayout {
                                visible: Boolean(modelData.headers && modelData.headers.length > 0)
                                Layout.fillWidth: true
                                spacing: 2

                                Repeater {
                                    model: modelData.headers || []
                                    delegate: Rectangle {
                                        required property string modelData
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        Layout.minimumWidth: Math.round(90 * root.scaleFactor)
                                        implicitHeight: Math.max(Math.round(32 * root.scaleFactor), headerText.implicitHeight + 12)
                                        color: root.borderBlockColor
                                        radius: 4
                                        clip: true

                                        Text {
                                            id: headerText
                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 8
                                            anchors.topMargin: 6
                                            anchors.bottomMargin: 6
                                            text: root.sanitizeText(modelData)
                                            textFormat: Text.StyledText
                                            wrapMode: Text.Wrap
                                            verticalAlignment: Text.AlignVCenter
                                            horizontalAlignment: Text.AlignLeft
                                            font.bold: true
                                            font.family: root.fontFamily
                                            font.pixelSize: Math.max(12, Math.round(root.baseFontSize * 1.15 * root.scaleFactor))
                                            color: root.textColor
                                        }
                                    }
                                }
                            }

                            // Table Rows
                            Repeater {
                                model: modelData.rows || []
                                delegate: RowLayout {
                                    id: dataRowLayout
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true
                                    spacing: 2

                                    Repeater {
                                        model: dataRowLayout.modelData || []
                                        delegate: Rectangle {
                                            required property string modelData
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true
                                            Layout.minimumWidth: Math.round(90 * root.scaleFactor)
                                            implicitHeight: Math.max(Math.round(28 * root.scaleFactor), cellText.implicitHeight + 12)
                                            color: (dataRowLayout.index % 2 === 0) ? root.bgBlockColor : Qt.alpha(root.bgBlockColor, root.bgBlockColor.a * 0.4)
                                            border.width: 1
                                            border.color: Qt.alpha(root.borderBlockColor, Math.min(0.3, root.borderBlockColor.a))
                                            radius: 3
                                            clip: true

                                            Text {
                                                id: cellText
                                                anchors.fill: parent
                                                anchors.leftMargin: 8
                                                anchors.rightMargin: 8
                                                anchors.topMargin: 5
                                                anchors.bottomMargin: 5
                                                text: root.sanitizeText(modelData)
                                                textFormat: Text.StyledText
                                                wrapMode: Text.Wrap
                                                verticalAlignment: Text.AlignVCenter
                                                horizontalAlignment: Text.AlignLeft
                                                font.family: root.fontFamily
                                                font.pixelSize: Math.max(11, Math.round(root.baseFontSize * 1.05 * root.scaleFactor))
                                                color: root.textColor
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 4. Regular Text Paragraph
                    Text {
                        visible: modelData.type === "text"
                        Layout.fillWidth: true
                        textFormat: root.terminal ? Text.PlainText : Text.StyledText
                        text: modelData.type !== "text" ? "" : root.terminal ? root.plain(modelData.content) : root.sanitizeText(modelData.content)
                        wrapMode: root.terminal ? Text.Wrap : Text.WordWrap
                        font.family: root.fontFamily
                        font.pixelSize: Math.round(root.baseFontSize * root.scaleFactor)
                        color: root.textColor
                        linkColor: root.accentColor
                        onLinkActivated: link => {
                            if (link.startsWith("https://")) {
                                Qt.openUrlExternally(link)
                            }
                        }
                    }
                }
            }
        }
    }
}
