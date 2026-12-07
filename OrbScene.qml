pragma ComponentBehavior: Bound

import QtQuick

// The place of the Mercury, Singularity, Aurora, Crystal and NiHiL orbs: as wide as the widget, around the orb, so the web
// searches can reach its sides. Drawn by a shader, or in 2D (`orb.light`, SceneSketch).
Item {
    id: scene
    required property var orb
    Loader {
        x: scene.orb.width / 2 - scene.orb.roomLeft
        width: scene.orb.roomLeft + scene.orb.roomRight
        height: Math.round(scene.orb.width * 1.5)
        anchors.verticalCenter: parent.verticalCenter
        opacity: Math.min(1, scene.orb.assemble * 4)
        sourceComponent: scene.orb.light ? sketch : shader
    }
    Component { id: sketch; SceneSketch { orb: scene.orb } }
    Component {
        id: shader
        ShaderEffect {
            readonly property var reaches: scene.orb.reaches
            readonly property real radius: scene.orb.sceneRadius
            readonly property real t: scene.orb.clock * 0.7
            readonly property real e: scene.orb._energy
            readonly property real hit: scene.orb.lastHit
            readonly property real hollow: scene.orb.hollow * (1 - scene.orb.dock)
            readonly property size res: Qt.size(width, height)
            readonly property point c: Qt.point(scene.orb.roomLeft, height / 2)
            readonly property vector4d reachA: Qt.vector4d(reaches[0] ?? 0, reaches[1] ?? 0, reaches[2] ?? 0, reaches[3] ?? 0)
            readonly property vector4d reachB: Qt.vector4d(reaches[4] ?? 0, reaches[5] ?? 0, 0, 0)
            readonly property vector4d ends: Qt.vector4d(scene.orb.roomLeft, scene.orb.roomRight, scene.orb.rise(scene.orb.roomLeft), scene.orb.rise(scene.orb.roomRight))
            readonly property color tint: scene.orb.glow
            readonly property real hitAt: scene.orb.lastAngle
            readonly property real rest: scene.orb.dock
            readonly property real remain: scene.orb.timeLeft
            fragmentShader: WidgetFiles.url("shaders/" + ({ mercury: "Mercury", singularity: "Singularity", aurora: "Aurora", crystal: "Crystal", nihil: "Nihil" })[scene.orb.look] + ".frag.qsb")
        }
    }
}
