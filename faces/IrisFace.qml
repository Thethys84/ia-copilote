pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.modules.iris.widgets

// iRiS design: the family's plate and head; the conversation and the prompt stay the widget's own, placed below,
// and wear the design (AiAgentWidget.design).
IrisWidgetFace {
    id: root

    readonly property real bodyTop: root.padding + root.dp(20) + root.gap
    Component.onCompleted: {
        root.widget.placeFaceBody(root.bodyTop, root.padding, root.padding)
        root.widget.wearFace(root, "iris", root.fontMain)
    }
    onBodyTopChanged: root.widget.placeFaceBody(root.bodyTop, root.padding, root.padding)
    onFontMainChanged: root.widget.wearFace(root, "iris", root.fontMain)
    Component.onDestruction: {
        root.widget.placeFaceBody(-1, -1, -1)
        root.widget.leaveFace(root)
    }

    // The room between the title and the status, for the model.
    TextMetrics { id: titleSize; font.pixelSize: root.px(12.5); font.weight: Font.DemiBold; font.family: root.fontMain; text: header.text }
    TextMetrics { id: factSize; font.pixelSize: root.px(11.5); font.family: root.fontMain; text: header.trailing }
    Binding {
        target: root.widget
        property: "faceHead"
        restoreMode: Binding.RestoreNone
        value: ({ y: root.padding + root.dp(10), left: root.padding + root.dp(34) + titleSize.width, right: root.width - root.padding - root.dp(12) - factSize.width })
    }

    FaceHeader {
        id: header
        face: root
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: root.dp(20)
        glyph: "psychology"
        tint: root.widget.familyAccents ? root.widget.colAccent : root.accent
        text: root.widget.widgetTitle
        trailing: root.small ? "" : root.widget.widgetStatusText
    }
    Binding { target: root.widget; property: "faceGlassTop"; restoreMode: Binding.RestoreNone; value: 0 }
    Binding { target: root.widget; property: "faceGlassRadius"; restoreMode: Binding.RestoreNone; value: root.radius }
}
