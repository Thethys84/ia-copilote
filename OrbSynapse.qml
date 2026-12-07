import QtQuick
import qs.modules.common.functions

// The Synapse orb, behind the words: the disc of the first orb, and the far neurons. The near ones are drawn over them.
Item {
    id: back
    required property var orb

    Rectangle {
        anchors.centerIn: parent
        width: 2 * back.orb.ballRadius * (1 + 0.04 * Math.sin(back.orb.clock * 1.4) * back.orb._energy)
        height: width
        radius: width / 2
        scale: back.orb.ballScale
        color: ColorUtils.applyAlpha(back.orb.colorA, 0.07 + 0.07 * back.orb._energy + 0.7 * back.orb.dock)
    }
    OrbNeurons { anchors.fill: parent; orb: back.orb; half_: -1; visible: back.orb.halo < 0.4 }
}
