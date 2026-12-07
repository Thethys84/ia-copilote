import QtQuick

// One pane of the moving background (Backdrop): the whole widget, or one of Spotlight's bars.
ShaderEffect {
    required property var drive
    property real radius: 0
    readonly property real k: Math.max(0.1, drive.w.scaleFactor)
    readonly property size res: Qt.size(width / k, height / k)
    readonly property real kind: drive.kindIndex
    readonly property real time: drive.time
    readonly property real shown: drive.level
    readonly property real e: drive.e
    readonly property real s: drive.s
    readonly property real a: drive.a
    readonly property real hit: drive.hit
    readonly property real sweep: drive.sweep
    readonly property real fill: drive.fill
    readonly property real corner: Math.min(radius, width / 2, height / 2) / k
    readonly property color color: drive.tint
    readonly property color ink: drive.w.surfaceInk
    visible: shown > 0.001 && width > 0 && height > 0
    fragmentShader: WidgetFiles.url("shaders/Backdrop.frag.qsb")
}
