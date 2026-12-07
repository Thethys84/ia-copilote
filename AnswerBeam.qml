pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.common.functions

// The orb pours its answer: with the first words a beam drops to the answer's frame and lights its top edge. Packets run
// down it at the pace of the tokens. After the last word its tail leaves the orb and the frame takes it in.
// Its origin is where the beam leaves the orb.
Item {
    id: beam
    required property var w
    property bool flat: false                   // without shaders
    property bool pouring: false                // the answer's text is arriving
    property real span: 0                       // from the orb to the frame
    property real frameLeft: 0                  // the frame's sides, from the beam
    property real frameRight: 0
    property real tokensPerSecond: 0
    signal leaves()                              // the beam leaves the orb

    readonly property real k: beam.w.scaleFactor
    readonly property bool still: beam.w.animationDisabled || beam.w.motionMove === 0
    property real reach: 0
    property real tail: 0
    property real land: 0                       // the light on the frame
    property real flash: 0
    property real time: 0

    visible: beam.reach > 0 || beam.land > 0
    onPouringChanged: {
        if (!beam.pouring) { if (!trip.running && beam.reach > 0) end.restart() }
        else if (!beam.still && !trip.running) { end.stop(); trip.restart() }
    }
    function advance(dt: real): void { beam.time += dt * (0.7 + 1.1 * Math.min(1, beam.tokensPerSecond / 60)) }
    FrameAnimation { running: beam.visible && !beam.flat; onTriggered: beam.advance(Math.min(0.1, frameTime)) }
    Timer { interval: 66; repeat: true; running: beam.visible && beam.flat; onTriggered: beam.advance(0.066) }

    // A quick answer still shows the whole trip.
    SequentialAnimation {
        id: trip
        PropertyAction { target: beam; properties: "reach,tail"; value: 0 }
        ScriptAction { script: beam.leaves() }
        NumberAnimation { target: beam; property: "reach"; to: 1; duration: 300; easing.type: Easing.InCubic }
        PropertyAction { target: beam; property: "flash"; value: 1 }
        ParallelAnimation {
            NumberAnimation { target: beam; property: "land"; to: 1; duration: 520; easing.type: Easing.OutCubic }
            NumberAnimation { target: beam; property: "flash"; to: 0; duration: 700; easing.type: Easing.OutCubic }
        }
        ScriptAction { script: if (!beam.pouring) end.restart() }
    }
    SequentialAnimation {
        id: end
        NumberAnimation { target: beam; property: "tail"; to: 1; duration: 340; easing.type: Easing.InCubic }
        PropertyAction { target: beam; property: "reach"; value: 0 }
        PropertyAction { target: beam; property: "flash"; value: 0.7 }
        ParallelAnimation {
            NumberAnimation { target: beam; property: "flash"; to: 0; duration: 600; easing.type: Easing.OutCubic }
            NumberAnimation { target: beam; property: "land"; to: 0; duration: 800; easing.type: Easing.InOutCubic }
        }
    }

    Item {
        visible: beam.reach > 0 && beam.span > 4
        rotation: 90
        Loader { active: beam.visible; sourceComponent: beam.flat ? line : light }
    }
    Component {
        id: light
        Item {
            ShaderEffect {
                readonly property real time: beam.time
                readonly property real reach: beam.reach
                readonly property real back: 0
                readonly property real len: beam.span
                readonly property real thick: height
                readonly property real k: 1.6 * beam.k      // wider than a search's
                readonly property real gap: 24
                readonly property real tail: beam.tail
                readonly property color color: beam.w.colAccent
                readonly property color ink: beam.w.surfaceInk
                y: -height / 2
                width: beam.span
                height: 40 * beam.k
                fragmentShader: WidgetFiles.url("shaders/WebBeam.frag.qsb")
            }
        }
    }
    Component {
        id: line
        Item {
            id: path
            readonly property real from: beam.span * beam.tail
            readonly property real to: beam.span * beam.reach
            Rectangle {
                x: path.from
                y: -height / 2
                width: Math.max(0, path.to - path.from)
                height: Math.max(1, 1.4 * beam.k)
                color: ColorUtils.applyAlpha(beam.w.colAccent, 0.6)
            }
            Rectangle {
                readonly property real head: path.from + (path.to - path.from) * (beam.time * 1.2 % 1)
                x: Math.max(path.from, head - 10 * beam.k)
                y: -height / 2
                width: Math.max(0, head - x)
                height: 3 * beam.k
                radius: height / 2
                color: beam.w.surfaceInk
            }
        }
    }

    // The light goes into the frame, under the words.
    Loader {
        active: beam.visible && !beam.flat
        x: beam.frameLeft
        y: beam.span
        width: beam.frameRight - beam.frameLeft
        height: 84 * beam.k
        sourceComponent: ShaderEffect {
            readonly property size box: Qt.size(width, height)
            readonly property real at: -beam.frameLeft
            readonly property real land: beam.land
            readonly property real flash: beam.flash
            readonly property real time: beam.time
            readonly property color color: beam.w.colAccent
            fragmentShader: WidgetFiles.url("shaders/AnswerGlow.frag.qsb")
        }
    }
    // The frame's top edge: the light spreads from where the beam strikes.
    component Edge: Rectangle {
        property real spread: 1
        property color tint: beam.w.colAccent
        readonly property real from: beam.frameLeft * spread
        readonly property real to: beam.frameRight * spread
        readonly property real middle: Math.max(0.02, Math.min(0.98, -from / Math.max(1, to - from)))
        x: from
        y: beam.span - height / 2
        width: to - from
        height: Math.max(1, 1.5 * beam.k)
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: ColorUtils.applyAlpha(tint, 0) }
            GradientStop { position: middle; color: tint }
            GradientStop { position: 1; color: ColorUtils.applyAlpha(tint, 0) }
        }
    }
    Edge { spread: beam.land; opacity: 0.75 * beam.land }
    Edge { spread: 0.25 + 0.75 * (1 - beam.flash); opacity: beam.flash; tint: beam.w.surfaceInk; height: 3 * beam.k }
    Rectangle {
        y: beam.span - height / 2
        x: -width / 2
        width: (8 + 26 * (1 - beam.flash)) * beam.k
        height: width * 0.4
        radius: height / 2
        color: "transparent"
        border.width: Math.max(1, 1.2 * beam.k)
        border.color: beam.w.colAccent
        opacity: beam.flash
    }
}
