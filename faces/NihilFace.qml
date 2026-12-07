pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.nihil.widgets

// NiHiL design: the family's glass and head; the conversation and the prompt stay the widget's own, placed below.
NihilWidgetFace {
    id: root

    FaceHead {
        id: head
        face: root
        anchors.top: parent.top
        glyph: "psychology"
        title: root.widget.widgetTitle
        trailing: root.small ? "" : root.widget.widgetStatusText
    }

    readonly property real bodyTop: root.padding + head.height + root.dp(8)
    Component.onCompleted: root.widget.placeFaceBody(root.bodyTop, root.padding, root.padding)
    onBodyTopChanged: root.widget.placeFaceBody(root.bodyTop, root.padding, root.padding)
    // The room between the title and the status, for the model.
    TextMetrics { id: titleSize; font.pixelSize: root.dp(root.large ? 14 : 13); font.weight: Font.DemiBold; font.family: root.widget.widgetTitleFamily; text: head.title }
    TextMetrics { id: factSize; font.pixelSize: root.dp(12); font.family: root.widget.widgetTitleFamily; text: head.trailing }
    Binding {
        target: root.widget
        property: "faceHead"
        restoreMode: Binding.RestoreNone
        value: ({ y: root.padding + head.height / 2, left: root.padding + root.dp(36) + titleSize.width, right: root.width - root.padding - root.dp(12) - factSize.width })
    }
    Component.onDestruction: root.widget.placeFaceBody(-1, -1, -1)
    Binding { target: root.widget; property: "faceGlassTop"; restoreMode: Binding.RestoreNone; value: 0 }
    Binding { target: root.widget; property: "faceGlassRadius"; restoreMode: Binding.RestoreNone; value: root.radius }
}
