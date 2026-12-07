pragma ComponentBehavior: Bound

import QtQuick
import qs.modules.common.functions

// One web search, drawn: an anchor locks on the orb's shell, a beam leaves it for the widget's side and lights the
// frame where it lands. Both ends stay put. When the results are in, the beam comes back and strikes the orb.
// Its origin is the orb's centre.
Item {
    id: ray
    required property var w
    required property var orb
    signal hit(real angle)

    readonly property real k: ray.w.scaleFactor
    readonly property bool still: ray.w.animationDisabled || ray.w.motionMove === 0
    property bool out: false
    property bool free: true                    // not in use, and nothing left on screen
    property int slot: 0
    property int order: 0
    property real angle: 0
    property bool toRight: true
    property point from: Qt.point(0, 0)
    property point to: Qt.point(0, 0)
    property real lock: 0                       // the anchor, 0 to 1
    property real reach: 0
    property real land: 0                       // the light on the frame
    readonly property real span: Math.hypot(ray.to.x - ray.from.x, ray.to.y - ray.from.y)

    // Six places, in mirrored pairs.
    function launch(slot: int): void {
        ray.free = false
        ray.out = true
        ray.slot = slot
        ray.toRight = slot % 2 === 0
        const lift = [-1, 1, 0][Math.floor(slot / 2)]
        const tilt = lift * Math.PI / 6
        ray.angle = ray.toRight ? tilt : Math.PI - tilt
        const r = ray.orb.network ? ray.orb.width * 0.31 : ray.orb.shellRadius
        ray.from = Qt.point(Math.cos(ray.angle) * r, Math.sin(ray.angle) * r)
        // It lands on the side, level with the orb: never on the title or the answer.
        const centre = ray.mapToItem(ray.w, 0, 0).x
        const side = (ray.toRight ? ray.w.width - centre : centre) - 2 * ray.k
        ray.to = Qt.point(ray.toRight ? side : -side, lift * Math.min(side * Math.tan(Math.PI / 6), ray.orb.width * 0.46))
        back.stop()
        if (ray.still) { ray.lock = 1; ray.reach = 1; ray.land = 1 }
        else { trip.restart(); hold.restart() }
    }
    // A quick search still shows the whole trip.
    function recall(): void {
        ray.out = false
        if (!hold.running) ray.comeBack()
    }
    function comeBack(): void {
        trip.stop()
        if (ray.still) { ray.lock = 0; ray.reach = 0; ray.land = 0; ray.free = true }
        else back.restart()
    }

    visible: !ray.free
    Timer { id: hold; interval: 1700; onTriggered: if (!ray.out) ray.comeBack() }
    SequentialAnimation {
        id: trip
        PropertyAction { target: ray; properties: "reach,land"; value: 0 }
        NumberAnimation { target: ray; property: "lock"; from: 0; to: 1; duration: 320; easing.type: Easing.OutBack }
        NumberAnimation { target: ray; property: "reach"; to: 1; duration: 420; easing.type: Easing.InOutCubic }
        NumberAnimation { target: ray; property: "land"; to: 1; duration: 500; easing.type: Easing.OutCubic }
    }
    SequentialAnimation {
        id: back
        ParallelAnimation {
            NumberAnimation { target: ray; property: "land"; to: 0; duration: 300 }
            NumberAnimation { target: ray; property: "reach"; to: 0; duration: 380; easing.type: Easing.InCubic }
        }
        ScriptAction { script: ray.hit(ray.angle) }
        NumberAnimation { target: ray; property: "lock"; to: 0; duration: 420; easing.type: Easing.OutCubic }
        ScriptAction { script: ray.free = true }
    }

    Item {
        visible: ray.reach > 0 && !ray.orb.ownRays        // a scene draws its own
        x: ray.from.x
        y: ray.from.y
        rotation: Math.atan2(ray.to.y - ray.from.y, ray.to.x - ray.from.x) * 180 / Math.PI
        Loader { active: !ray.free && !ray.orb.ownRays; sourceComponent: ray.orb.network ? line : ray.orb.flat ? flatBeam : beam }
    }
    Component {
        id: beam
        Item {
            ShaderEffect {
                readonly property real time: ray.orb.clock * 0.7
                readonly property real reach: ray.reach
                readonly property real back: back.running ? 1 : 0
                readonly property real len: ray.span
                readonly property real thick: height
                readonly property real k: ray.k
                readonly property real gap: 70
                readonly property real tail: 0
                readonly property color color: ray.w.colAccent
                readonly property color ink: ray.w.surfaceInk
                y: -height / 2
                width: ray.span
                height: 22 * ray.k
                fragmentShader: WidgetFiles.url("shaders/WebBeam.frag.qsb")
            }
        }
    }
    // The network's: a line of light in its halo, sparks going out along it.
    Component {
        id: line
        Item {
            Repeater {
                model: [{ thick: 9, light: 0.16 }, { thick: 2.5, light: 0.95 }]
                Rectangle {
                    id: thread
                    required property var modelData
                    y: -height / 2
                    width: ray.span * ray.reach
                    height: thread.modelData.thick * ray.k
                    radius: height / 2
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: ColorUtils.applyAlpha(ray.w.colAccent, thread.modelData.light) }
                        GradientStop { position: 1; color: ColorUtils.applyAlpha(ray.w.colAccent, thread.modelData.light * 0.4) }
                    }
                }
            }
            Repeater {
                model: ray.still || ray.w.lowEnd ? 0 : 3
                Rectangle {
                    id: spark
                    required property int index
                    property real travel: 0
                    width: 5 * ray.k
                    height: width
                    radius: width / 2
                    x: ray.span * ray.reach * spark.travel - width / 2
                    y: -height / 2
                    color: ray.w.surfaceInk
                    opacity: Math.sin(spark.travel * Math.PI)
                    SequentialAnimation {
                        running: true
                        PauseAnimation { duration: spark.index * 300 }
                        NumberAnimation { target: spark; property: "travel"; from: 0; to: 1; duration: 900; loops: Animation.Infinite }
                    }
                }
            }
        }
    }
    // In 2D: a line, and one packet running along it.
    Component {
        id: flatBeam
        Item {
            Rectangle {
                y: -height / 2
                width: ray.span * ray.reach
                height: Math.max(1, 1.4 * ray.k)
                color: ColorUtils.applyAlpha(ray.w.colAccent, 0.6)
            }
            Rectangle {
                readonly property real travel: back.running ? 1 : (ray.orb.clock * 0.7) % 1
                x: ray.span * ray.reach * travel - width
                y: -height / 2
                width: Math.min(14 * ray.k, ray.span * ray.reach * travel)
                height: 3 * ray.k
                radius: height / 2
                color: ray.w.surfaceInk
            }
        }
    }
    // Where it lands, the frame lights up.
    Rectangle {
        width: 2 * ray.k
        height: 96 * ray.k * ray.land
        x: ray.to.x - width / 2
        y: ray.to.y - height / 2
        radius: width / 2
        opacity: ray.land
        gradient: Gradient {
            GradientStop { position: 0; color: ColorUtils.applyAlpha(ray.w.colAccent, 0) }
            GradientStop { position: 0.5; color: ray.w.surfaceInk }
            GradientStop { position: 1; color: ColorUtils.applyAlpha(ray.w.colAccent, 0) }
        }
    }
    // The anchor: a ring closing on its point.
    Item {
        x: ray.from.x
        y: ray.from.y
        visible: !ray.orb.ownRays && !ray.orb.network
        opacity: Math.min(1, ray.lock)
        Rectangle {
            anchors.centerIn: parent
            width: (24 - 13 * ray.lock) * ray.k
            height: width
            radius: width / 2
            color: "transparent"
            border.width: Math.max(1, 1.2 * ray.k)
            border.color: ray.w.colAccent
        }
        Rectangle {
            anchors.centerIn: parent
            width: 4 * ray.k
            height: width
            radius: width / 2
            color: ray.w.surfaceInk
        }
    }
}
