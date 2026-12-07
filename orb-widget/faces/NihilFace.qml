pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.nihil.widgets

// NiHiL design: the family's glass alone, behind the orb.
NihilWidgetFace {
    id: root
    opacity: root.widget.widgetOpacity * root.widget.dimOpacity * root.widget.shown
    plateless: !root.widget.framed
    Component.onCompleted: root.widget.wearFace(root, "nihil")
    Component.onDestruction: root.widget.leaveFace(root)
}
