pragma ComponentBehavior: Bound

import QtQuick

// What moves behind the conversation while the model works, in every style but Orb: a tide of light, a relief map, a grid
// of dots, streams, light along the frame, or the network in depth. Each style has its own unless the person picks one.
// This holds its state and draws it over the widget's glass; Spotlight, which floats, draws it in each of its bars
// (BackdropLight). Without shaders, the flat network (NeuralField). At rest nothing is drawn.
Item {
    id: drive
    required property var w
    readonly property var service: drive.w.copilotService

    readonly property var kinds: ["tide", "relief", "dots", "streams", "edge", "network"]
    readonly property string choice: String(drive.w._readConfigKey("backdrop") ?? "auto")
    readonly property string kind: drive.w.styleKey === "orb" ? "" : drive.kinds.includes(drive.choice) ? drive.choice
        : ({ bubbles: "tide", console: "dots", spotlight: "edge", journal: "streams", instrument: "relief" })[drive.w.styleKey] ?? "tide"
    readonly property int kindIndex: drive.kinds.indexOf(drive.kind) + 1
    readonly property bool flat: GraphicsInfo.api === GraphicsInfo.Software
    readonly property bool inBars: drive.w.styleKey === "spotlight" && !drive.w.familyFaced && !drive.w.isSettingsActive && !drive.flat

    // ── What it shows ── the work under way, or the demonstration of the one just picked (behind the settings too).
    readonly property bool on: drive.kind.length > 0 && !drive.w.animationDisabled && (demo.on || (drive.w.neuralActive && !drive.w.isSettingsActive))
    readonly property bool searching: demo.on ? demo.searches > 0 : drive.service.webSearches > 0
    readonly property bool writing: demo.on ? demo.pouring : drive.w.aiState === "generating" && !drive.searching
        && (drive.service.isGenerating ? drive.service.lastAnswer.length > 0 : drive.service.isExternalGenerating)
    readonly property bool thinking: !drive.searching && !drive.writing && (demo.on || drive.service.isGenerating || drive.w.aiState === "thinking")
    property real level: drive.on ? 1 : 0
    Behavior on level { enabled: !drive.w.animationDisabled; NumberAnimation { duration: 450; easing.type: Easing.InOutQuad } }
    property color tint: drive.w.aiState === "thinking" ? drive.w.colThinking : drive.w.colAccent
    Behavior on tint { enabled: !drive.w.animationDisabled; ColorAnimation { duration: 600 } }

    property real time: 0
    property real e: 0
    property real s: 0
    property real a: 0
    property real hit: 1
    property real sweep: 0
    property real fill: 0
    onSearchingChanged: if (!drive.searching) drive.burst()
    onWritingChanged: if (drive.writing) { drive.sweep = -0.15; drive.fill = 0 }

    // A wave from the centre: a question sent, the results of a search, the end of an answer.
    function burst(): void {
        if (drive.w.animationDisabled) return
        if (drive.flat) whole.item?.triggerBurst()
        else if (drive.level > 0 || drive.on) drive.hit = 0
    }
    function play(): void { if (!drive.w.animationDisabled && drive.kind.length > 0) demo.play() }

    OrbDemo { id: demo }
    property bool ready: false
    Timer { interval: 1500; running: true; onTriggered: drive.ready = true }
    onChoiceChanged: if (drive.ready && !drive.w.neuralActive) drive.play()
    Connections {
        target: drive.w
        function onNeuralActiveChanged(): void { if (drive.w.neuralActive && !drive.w.isSettingsActive) demo.stop() }
        function onAnimationDisabledChanged(): void { if (drive.w.animationDisabled) demo.stop() }
        function onStyleKeyChanged(): void { demo.stop() }
    }

    function advance(dt: real): void {
        const ease = (from, to, rate) => from + (to - from) * (1 - Math.exp(-rate * dt))
        drive.e = ease(drive.e, drive.thinking ? 1 : drive.searching ? 0.6 : 0.3, 2.2)
        drive.s = ease(drive.s, drive.searching ? 1 : 0, 3)
        drive.a = ease(drive.a, drive.writing ? 1 : 0, 2.4)
        drive.time += dt * (0.7 + 0.6 * drive.e)
        drive.hit = Math.min(1, drive.hit + dt / 1.2)
        drive.fill = Math.min(1, drive.fill + dt / 3.2)
        drive.sweep = drive.sweep > 1.3 ? -0.15 : drive.sweep + dt / 3.2
    }
    readonly property bool moving: drive.level > 0 && !drive.flat && !drive.w.animationDisabled
    onMovingChanged: if (!drive.moving) {
        drive.time %= 3600      // the shader's numbers stay exact
        drive.s = 0
        drive.a = 0
        drive.hit = 1
    }
    FrameAnimation { running: drive.moving && !drive.w.lowEnd; onTriggered: drive.advance(Math.min(0.1, frameTime)) }
    Timer { interval: 66; repeat: true; running: drive.moving && drive.w.lowEnd; onTriggered: drive.advance(interval / 1000) }

    Loader {
        id: whole
        anchors.fill: parent
        anchors.topMargin: drive.w.faceHolds ? drive.w.faceGlassTop : 0
        active: drive.kind.length > 0 && (drive.flat || (drive.level > 0 && !drive.inBars))
        sourceComponent: drive.flat ? network : light
    }
    readonly property real glassRadius: drive.w.faceHolds ? drive.w.faceGlassRadius : drive.w.effectiveCornerRadius
    Component { id: light; BackdropLight { drive: drive; radius: drive.glassRadius } }
    Component {
        id: network
        NeuralField {
            opacity: drive.level
            visible: opacity > 0.001
            aiState: demo.on ? "generating" : drive.w.aiState
            activity: demo.on ? 1 : drive.w.activityFactor
            assemble: demo.on ? 1 : drive.w.assemble
            birthRings: drive.w.birthRings
            birthPulse: drive.w.birthPulse
            birthActive: drive.w.birthAnimActive
            deathActive: drive.w.deathAnimActive
            connecting: drive.service.isGenerating && drive.service.lastAnswer.length === 0 && drive.service.reasoningText.length === 0
            streaming: (aiState === "thinking" || aiState === "generating") && !connecting
            // The LM Studio window's own generations give no rate: a steady middle pace.
            tokensPerSecond: demo.on || (drive.service.isExternalGenerating && !drive.service.isGenerating) ? 22 : drive.service.tokensPerSecond
            running: drive.on
            calm: drive.w.lowEnd
            nodeCount: Math.max(12, Math.min(drive.w.lowEnd ? 24 : 256, Math.round(Number(drive.w._readConfigKey("nodeCount") ?? 36))))
            scaleFactor: drive.w.scaleFactor
            cornerRadius: drive.glassRadius
            nodeColor: drive.w.colAccent
            edgeColor: drive.w.colEdge
            thinkColor: drive.w.colThinking
            sparkColor: drive.w.surfaceInk
        }
    }
}
