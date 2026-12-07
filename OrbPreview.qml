pragma ComponentBehavior: Bound

import QtQuick

// The settings' preview: the orb just picked, large and at work, for three rounds of its demonstration. It opens on
// `play()` and closes by itself, or with the settings.
Item {
    id: preview
    required property var w
    property string look: "plasma"
    readonly property real k: preview.w.scaleFactor
    readonly property real openHeight: Math.round(Math.min(preview.width * 0.8, 260 * preview.k))
    function play(): void { demo.play() }

    implicitHeight: demo.on ? preview.openHeight : 0
    Behavior on implicitHeight { NumberAnimation { duration: preview.w.motionMove; easing.type: Easing.OutCubic } }
    clip: true
    onVisibleChanged: if (!preview.visible) demo.stop()

    OrbDemo { id: demo; rounds: 3 }
    Loader {
        active: preview.implicitHeight > 0
        width: preview.width
        height: preview.openHeight
        sourceComponent: Item {
            Orb {
                id: orb
                anchors.centerIn: parent
                width: preview.openHeight
                height: width
                w: preview.w
                k: preview.k
                look: preview.look
                light: preview.w.lowEnd || GraphicsInfo.api === GraphicsInfo.Software
                demo: true
                busy: true
                activity: 1
                tokensPerSecond: 30
                anchored: rays.active
                reaches: rays.reaches
                running: preview.visible && !preview.w.animationDisabled
                nodeCount: Math.max(24, Math.min(preview.w.lowEnd ? 24 : 96, Math.round(Number(preview.w._readConfigKey("nodeCount") ?? 36))))
                colorA: preview.w.colAccent
                colorB: preview.w.colEdge
                ink: preview.w.surfaceInk
            }
            WebRays {
                id: rays
                z: -1
                w: preview.w
                orb: orb
                x: orb.x + orb.width / 2
                y: orb.y + orb.height / 2
                searches: demo.searches
                onHit: angle => orb.impact(angle)
            }
        }
    }
}
