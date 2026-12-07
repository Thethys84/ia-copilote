pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

// Tools and skills: the user's servers (web search, MCP), each with its switch, and the skills found on the backend.
// A form opens in place of the list to add or change one.
Item {
    id: page
    required property var w
    readonly property var tools: page.w.copilotService.tools
    readonly property real k: page.w.scaleFactor
    readonly property color ink: page.w.surfaceInk
    readonly property color faint: ColorUtils.applyAlpha(page.ink, 0.6)
    property string form: ""                // "", "server" or "skill"
    property var edited: null               // the server being changed; null: a new one
    property string skillError: ""
    property bool adding: false
    visible: page.w.showServerTools
    z: 70
    onVisibleChanged: if (page.visible) {
        page.form = ""
        page.tools.refresh()
    }
    onFormChanged: scroller.contentY = 0

    function openServer(server: var): void {
        page.edited = server
        serverName.text = server?.name ?? ""
        address.text = server?.url ?? ""
        secret.text = server?.key ?? ""
        page.form = "server"
    }
    function saveServer(): void {
        if (!/^https?:\/\/./.test(address.text.trim())) return
        page.tools.saveServer(page.edited?.id ?? "", serverName.text, address.text, secret.text)
        page.form = ""
    }
    function serverLine(server: var): string {
        const error = page.tools.errors[server.id] ?? ""
        if (error.length > 0) return Translation.tr("No answer: %1").arg(error)
        if (server.kind === "tools") return Translation.tr("Works: searches and reads pages")
        if (server.kind === "searxng") return Translation.tr("Works: searches")
        if (server.kind.length > 0) return Translation.tr("Tools: %1").arg(server.tools.map(t => t.name).join(", "))
        return page.tools.checking ? Translation.tr("Testing…") : Translation.tr("Not tested")
    }
    Connections {
        target: page.tools
        function onSkillAdded(error: string): void {
            page.adding = false
            page.skillError = error
            if (error.length > 0) return
            skillName.text = ""
            skillWhen.text = ""
            skillText.text = ""
            if (page.form === "skill") page.form = ""
        }
    }

    component Words: StyledText {
        Layout.fillWidth: true
        font.family: page.w.pageFamily
        font.pixelSize: Math.round(page.w.typeFootnote * page.k)
        textFormat: Text.PlainText
        color: page.faint
        wrapMode: Text.Wrap
    }
    component Title: Words {
        font.pixelSize: Math.round(page.w.typeLabel * page.k)
        color: page.ink
    }
    component Key: Rectangle {
        id: key
        property string text: ""
        property color tint: page.w.colAccent
        signal tapped()
        implicitWidth: keyText.implicitWidth + Math.round(24 * page.k)
        implicitHeight: Math.round(30 * page.k)
        radius: page.w.radiusControl * page.w.pageRound
        opacity: key.enabled ? 1 : 0.45
        color: ColorUtils.applyAlpha(key.tint, keyHover.hovered ? 0.3 : 0.16)
        StyledText {
            id: keyText
            anchors.centerIn: parent
            text: key.text
            font.family: page.w.pageFamily
            font.pixelSize: Math.round(page.w.typeMeta * page.k)
            color: key.tint
        }
        HoverHandler { id: keyHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: key.tapped() }
    }
    component Field: Rectangle {
        id: box
        property alias text: input.text
        property bool secret: false
        property string hint: ""
        signal accepted()
        Layout.fillWidth: true
        implicitHeight: Math.round(32 * page.k)
        radius: page.w.radiusControl * page.w.pageRound
        color: ColorUtils.applyAlpha(page.ink, 0.06)
        border.width: 1
        border.color: ColorUtils.applyAlpha(input.activeFocus ? page.w.colAccent : page.ink, input.activeFocus ? 0.7 : 0.16)
        TextInput {
            id: input
            anchors.fill: parent
            anchors.leftMargin: Math.round(10 * page.k)
            anchors.rightMargin: Math.round(10 * page.k)
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            selectByMouse: true
            activeFocusOnTab: true
            echoMode: box.secret ? TextInput.Password : TextInput.Normal
            color: page.ink
            selectionColor: ColorUtils.applyAlpha(page.w.colAccent, 0.4)
            font.family: page.w.pageFamily
            font.pixelSize: Math.round(page.w.typeMeta * page.k)
            onAccepted: box.accepted()
            Words {
                anchors.fill: parent
                verticalAlignment: Text.AlignVCenter
                visible: input.text.length === 0
                text: box.hint
                elide: Text.ElideRight
                wrapMode: Text.NoWrap
            }
        }
    }
    // A server or a skill: its name, a line under it, its switch.
    component Entry: RowLayout {
        id: entry
        property string title: ""
        property string line: ""
        property color lineColor: page.faint
        property bool on: true
        property bool opens: false
        signal opened()
        signal switched(on: bool)
        Layout.fillWidth: true
        spacing: Math.round(8 * page.k)
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 0
            opacity: entry.on ? 1 : 0.5
            Title { text: entry.title; color: page.w.colAccent }
            Words { text: entry.line; color: entry.lineColor; maximumLineCount: 3; elide: Text.ElideRight }
            HoverHandler { enabled: entry.opens; cursorShape: Qt.PointingHandCursor }
            TapHandler { enabled: entry.opens; onTapped: entry.opened() }
        }
        StyledSwitch { checked: entry.on; onToggled: entry.switched(checked) }
    }

    Flickable {
        id: scroller
        anchors.fill: parent
        clip: true
        contentWidth: width
        contentHeight: (page.form === "server" ? serverForm : page.form === "skill" ? skillForm : list).implicitHeight + Math.round(8 * page.k)
        boundsBehavior: Flickable.StopAtBounds

        ColumnLayout {
            id: list
            visible: page.form === ""
            width: scroller.width
            spacing: Math.round(8 * page.k)
            RowLayout {
                Title { text: Translation.tr("Servers") }
                Key { text: Translation.tr("Add"); onTapped: page.openServer(null) }
            }
            Words {
                visible: page.tools.servers.length === 0
                text: Translation.tr("None: the model only has the basic web search. Add a search server or an MCP server.")
            }
            Repeater {
                model: page.tools.servers
                delegate: Entry {
                    id: server
                    required property var modelData
                    title: server.modelData.name
                    line: page.serverLine(server.modelData)
                    lineColor: page.tools.errors[server.modelData.id] ? page.w.colError : page.faint
                    on: server.modelData.on
                    opens: true
                    onOpened: page.openServer(server.modelData)
                    onSwitched: on => page.tools.setServerOn(server.modelData.id, on)
                }
            }

            RowLayout {
                Layout.topMargin: Math.round(12 * page.k)
                spacing: Math.round(8 * page.k)
                Title { text: Translation.tr("Skills of the server") }
                Key { visible: page.tools.hasSkills; text: Translation.tr("Add"); onTapped: { page.skillError = ""; page.form = "skill" } }
                StyledSwitch { visible: page.tools.hasSkills; checked: page.tools.skillsOn; onToggled: page.tools.setSkillsOn(checked) }
            }
            Words {
                text: !page.tools.hasSkills ? Translation.tr("The active backend has no skills; Open WebUI does.")
                    : page.tools.skillsError.length > 0 ? Translation.tr("No answer: %1").arg(page.tools.skillsError)
                    : page.tools.skills.length === 0 ? (page.tools.checking ? Translation.tr("Testing…") : Translation.tr("No skill on this server yet."))
                    : Translation.tr("The model picks the right one by itself. To call one, start your question with its name. A skill turned off here stays on in Open WebUI.")
            }
            Repeater {
                model: page.tools.hasSkills ? page.tools.skills : []
                delegate: Entry {
                    id: skill
                    required property var modelData
                    enabled: page.tools.skillsOn
                    opacity: enabled ? 1 : 0.45
                    title: "/" + skill.modelData.id
                    line: skill.modelData.description || skill.modelData.name
                    on: !page.tools.skillsOff.includes(skill.modelData.id)
                    onSwitched: on => page.tools.setSkillOn(skill.modelData.id, on)
                }
            }
        }

        ColumnLayout {
            id: serverForm
            visible: page.form === "server"
            width: scroller.width
            spacing: Math.round(8 * page.k)
            Title { text: page.edited ? page.edited.name : Translation.tr("New server") }
            Words { text: Translation.tr("Web search (SearXNG with its JSON format, pi-web-access), MCP over HTTP, or an MCP behind mcpo. Its kind is found by itself.") }
            Field { id: serverName; hint: Translation.tr("Name"); onAccepted: page.saveServer() }
            Field { id: address; hint: "http://127.0.0.1:8000/mcp"; onAccepted: page.saveServer() }
            Field { id: secret; secret: true; hint: Translation.tr("Key (optional)"); onAccepted: page.saveServer() }
            Words { text: Translation.tr("Tools that act ask you first; in turbo they run at once. Add only servers you trust.") }
            RowLayout {
                spacing: Math.round(8 * page.k)
                Key { visible: page.edited !== null; text: Translation.tr("Delete"); tint: page.w.colError; onTapped: { page.tools.removeServer(page.edited.id); page.form = "" } }
                Item { Layout.fillWidth: true }
                Key { text: Translation.tr("Cancel"); tint: page.ink; onTapped: page.form = "" }
                Key { text: Translation.tr("Save"); enabled: /^https?:\/\/./.test(address.text.trim()); onTapped: page.saveServer() }
            }
        }

        ColumnLayout {
            id: skillForm
            visible: page.form === "skill"
            width: scroller.width
            spacing: Math.round(8 * page.k)
            Title { text: Translation.tr("New skill") }
            Words { text: Translation.tr("It is created on %1, for your account, and works in Open WebUI too.").arg(page.tools.backend?.name ?? "Open WebUI") }
            Field { id: skillName; hint: Translation.tr("Name") }
            Field { id: skillWhen; hint: Translation.tr("When to use it, in one sentence") }
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.max(Math.round(150 * page.k), skillText.implicitHeight + Math.round(16 * page.k))
                radius: page.w.radiusControl * page.w.pageRound
                color: ColorUtils.applyAlpha(page.ink, 0.06)
                border.width: 1
                border.color: ColorUtils.applyAlpha(skillText.activeFocus ? page.w.colAccent : page.ink, skillText.activeFocus ? 0.7 : 0.16)
                TextEdit {
                    id: skillText
                    anchors.fill: parent
                    anchors.margins: Math.round(8 * page.k)
                    textFormat: TextEdit.PlainText
                    wrapMode: TextEdit.Wrap
                    selectByMouse: true
                    activeFocusOnTab: true
                    color: page.ink
                    selectionColor: ColorUtils.applyAlpha(page.w.colAccent, 0.4)
                    font.family: page.w.pageFamily
                    font.pixelSize: Math.round(page.w.typeMeta * page.k)
                    Words { width: parent.width; visible: skillText.text.length === 0; text: Translation.tr("Instructions: what the model must do, step by step") }
                }
            }
            Words { visible: page.skillError.length > 0; color: page.w.colError; text: Translation.tr("Not added: %1").arg(page.skillError) }
            RowLayout {
                spacing: Math.round(8 * page.k)
                Item { Layout.fillWidth: true }
                Key { text: Translation.tr("Cancel"); tint: page.ink; onTapped: page.form = "" }
                Key {
                    text: Translation.tr("Add")
                    enabled: !page.adding && skillName.text.trim().length > 0 && skillWhen.text.trim().length > 0 && skillText.text.trim().length > 0
                    onTapped: {
                        page.adding = true
                        page.skillError = ""
                        page.tools.addSkill(skillName.text, skillWhen.text, skillText.text)
                    }
                }
            }
        }
    }
}
