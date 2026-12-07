pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets

// The confirmation asked before a command mode that runs commands.
Rectangle {
    id: warning
    required property var page          // the settings page
    property string title: ""
    property string text: ""
    property var accept: null
    property var cancel: null
    Layout.fillWidth: true
    implicitHeight: warningColumn.implicitHeight + Math.round(20 * warning.page.k)
    radius: (warning.page.w.radiusControl) * warning.page.w.pageRound
    color: ColorUtils.applyAlpha(warning.page.w.colWarning, 0.12)
    border.width: 1
    border.color: ColorUtils.applyAlpha(warning.page.w.colWarning, 0.6)
    ColumnLayout {
        id: warningColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.margins: Math.round(10 * warning.page.k)
        spacing: Math.round(6 * warning.page.k)
        RowLayout {
            spacing: Math.round(6 * warning.page.k)
            MaterialSymbol { text: "warning"; iconSize: Math.round(16 * warning.page.k); color: warning.page.w.colWarning }
            StyledText {
                font.family: warning.page.w.pageFamily
                text: warning.title
                font.pixelSize: Math.round(warning.page.w.typeLabel * warning.page.k)
                font.weight: Font.DemiBold
                color: warning.page.w.colWarning
            }
        }
        StyledText {
            font.family: warning.page.w.pageFamily
            Layout.fillWidth: true
            text: warning.text
            font.pixelSize: Math.round(warning.page.w.typeFootnote * warning.page.k)
            color: warning.page.ink
            wrapMode: Text.Wrap
        }
        RowLayout {
            Layout.alignment: Qt.AlignRight
            spacing: Math.round(6 * warning.page.k)
            Repeater {
                model: [
                    { label: Translation.tr("Cancel"), strong: false },
                    { label: Translation.tr("Enable"), strong: true }
                ]
                delegate: Rectangle {
                    id: choice
                    required property var modelData
                    implicitHeight: Math.round(26 * warning.page.k)
                    implicitWidth: choiceText.implicitWidth + Math.round(22 * warning.page.k)
                    radius: (warning.page.w.radiusChip) * warning.page.w.pageRound
                    color: choice.modelData.strong ? ColorUtils.applyAlpha(warning.page.w.colWarning, choiceHover.hovered ? 0.4 : 0.25)
                        : ColorUtils.applyAlpha(warning.page.ink, choiceHover.hovered ? 0.16 : 0.08)
                    StyledText {
                        font.family: warning.page.w.pageFamily
                        id: choiceText
                        anchors.centerIn: parent
                        text: choice.modelData.label
                        font.pixelSize: Math.round(warning.page.w.typeMeta * warning.page.k)
                        font.weight: choice.modelData.strong ? Font.DemiBold : Font.Normal
                        color: choice.modelData.strong ? warning.page.w.colWarning : warning.page.ink
                    }
                    HoverHandler { id: choiceHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            const act = choice.modelData.strong ? warning.accept : warning.cancel
                            if (typeof act === "function") act()
                        }
                    }
                }
            }
        }
    }
}
