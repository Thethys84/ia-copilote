pragma ComponentBehavior: Bound

import QtQuick
import qs.services
import qs.modules.iris.widgets
import qs.modules.iris.widgets.prism

// Prism design: the slab, its head and the light; the conversation and the prompt stay the widget's own, in the pane,
// and wear the design (AiAgentWidget.design).
PrismFolder {
    id: root

    tabGlyph: "psychology"
    shelf: root.nothing ? root.signal : root.widget.familyAccents ? root.widget.colAccent : root.accent
    tabText: root.widget.widgetTitle
    // The slab's flap holds one short text: the model in the Orb style (the orb itself shows the work), else the status.
    flapText: root.small ? "" : root.widget.modelOnHead ? root.widget.modelLabel : root.widget.widgetStatusText
    Binding {
        target: root.widget
        property: "faceHead"
        restoreMode: Binding.RestoreNone
        value: root.small ? null : ({ fact: true, y: root.factY, left: root.width - root.inset - root.factRoom, right: root.width - root.inset })
    }
    lightPass: root.widget.widgetBusy ? 1 : 0.4

    Component.onCompleted: {
        root.widget.placeFaceBody(root.paneTop, root.inset, root.inset)
        root.widget.wearFace(root, "prism", root.fontMain)
    }
    onPaneTopChanged: root.widget.placeFaceBody(root.paneTop, root.inset, root.inset)
    onFontMainChanged: root.widget.wearFace(root, "prism", root.fontMain)
    Component.onDestruction: {
        root.widget.placeFaceBody(-1, -1, -1)
        root.widget.leaveFace(root)
    }
    Binding { target: root.widget; property: "faceGlassTop"; restoreMode: Binding.RestoreNone; value: ["quiet", "beam"].includes(root.form) ? 0 : root.paneTop }
    Binding { target: root.widget; property: "faceGlassRadius"; restoreMode: Binding.RestoreNone; value: ["quiet", "beam"].includes(root.form) ? root.slabRadius : root.pick(13, 14, 16) }
}
