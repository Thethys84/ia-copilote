pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.common.functions

// The orb in 2D, for small computers: a disc and its points on flat orbits, plain rectangles that only turn. No shader,
// no canvas. Same states as the 3D one, read from `orb`.
Item {
    id: flat
    required property var orb
    readonly property color glass: flat.orb.ink.hslLightness > 0.5 ? "black" : "white"     // literal: dark glass under light ink, and the reverse
    readonly property int orbits: Math.max(2, flat.orb.rings)

    // An impact: a ring runs out from the disc.
    Repeater {
        model: ["x", "y", "z", "w"]
        Rectangle {
            required property string modelData
            readonly property real age: flat.orb._hitAge[modelData]
            visible: age < 1
            anchors.centerIn: parent
            width: 2 * flat.orb.ballRadius + (flat.width - 2 * flat.orb.ballRadius) * (1 - (1 - age) * (1 - age))
            height: width
            radius: width / 2
            color: "transparent"
            border.width: Math.max(1, 3 * flat.orb.k * (1 - age))
            border.color: ColorUtils.applyAlpha(flat.orb.ink, 0.8 * (1 - age))
        }
    }
    // The disc: a wide soft ring breathing with the work, the dark glass, a fine rim.
    Rectangle {
        anchors.centerIn: parent
        width: 2 * flat.orb.ballRadius * (1.10 + 0.04 * Math.sin(flat.orb.clock * 1.6) * flat.orb._energy)
        height: width
        radius: width / 2
        scale: flat.orb.ballScale
        color: ColorUtils.applyAlpha(flat.orb.colorA, 0.10 + 0.14 * flat.orb._energy)
    }
    Rectangle {
        anchors.centerIn: parent
        width: 2 * flat.orb.ballRadius
        height: width
        radius: width / 2
        scale: flat.orb.ballScale
        border.width: Math.max(1, 1.6 * flat.orb.k)
        border.color: flat.orb.colorA
        gradient: Gradient {
            GradientStop { position: 0; color: ColorUtils.mix(flat.orb.colorA, ColorUtils.applyAlpha(flat.orb.colorA, 0.30), flat.orb.dock) }
            GradientStop { position: 0.45; color: ColorUtils.mix(flat.orb.colorA, ColorUtils.applyAlpha(flat.glass, 0.30), flat.orb.dock) }
            GradientStop { position: 1; color: ColorUtils.mix(flat.orb.colorA, ColorUtils.applyAlpha(flat.orb.colorB, 0.22), flat.orb.dock) }
        }
    }
    // The points: each orbit turns in one piece, its points fading along it like a trail.
    Repeater {
        model: flat.orbits
        Item {
            id: orbit
            required property int index
            readonly property int count: Math.floor(flat.orb.nodeCount / flat.orbits)
            readonly property real wide: flat.width * (0.355 + 0.10 * orbit.index / Math.max(1, flat.orbits - 1))
            readonly property real reach: (orbit.wide + (flat.orb.restRadius + orbit.index * 7 * flat.orb.k - orbit.wide) * flat.orb.dock) * (0.04 + 0.96 * flat.orb.assemble)
            anchors.centerIn: parent
            rotation: (flat.orb._spin * 2 + flat.orb._turn) * (1 - 0.25 * orbit.index) * (orbit.index % 2 ? -1 : 1) * 180 / Math.PI
            Repeater {
                model: orbit.count
                Rectangle {
                    required property int index
                    readonly property real angle: index * 2 * Math.PI / orbit.count
                    readonly property real trail: (orbit.index % 2 ? orbit.count - index : index + 1) / orbit.count
                    x: Math.cos(angle) * orbit.reach - width / 2
                    y: Math.sin(angle) * orbit.reach - height / 2
                    width: (2.4 + 2.2 * trail * (1 - flat.orb.dock)) * flat.orb.k
                    height: width
                    radius: width / 2
                    color: flat.orb.colorA
                    opacity: 0.15 + 0.85 * Math.max(trail * trail, 0.75 * flat.orb.dock)
                }
            }
        }
    }
}
