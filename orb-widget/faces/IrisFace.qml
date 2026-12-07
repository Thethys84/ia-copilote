pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.iris.widgets

// iRiS design: the family's plate alone, behind the orb.
IrisWidgetFace {
    id: root
    opacity: root.widget.widgetOpacity * root.widget.dimOpacity * root.widget.shown
    Component.onCompleted: root.widget.wearFace(root, "iris")
    Component.onDestruction: root.widget.leaveFace(root)
}
