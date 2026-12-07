pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.iris.widgets.prism

// Prism design: the slab and its light alone, behind the orb.
PrismFolder {
    id: root
    head: false
    opacity: root.widget.widgetOpacity * root.widget.dimOpacity * root.widget.shown
    lightPass: root.widget.busy ? 1 : 0.4
    Component.onCompleted: root.widget.wearFace(root, "prism")
    Component.onDestruction: root.widget.leaveFace(root)
}
