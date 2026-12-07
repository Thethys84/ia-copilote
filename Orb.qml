pragma ComponentBehavior: Bound

import QtQuick

// The orb of the Orb style, in the look the user chose (`look`). plasma: drawn by the graphics card, a ball of glass with plasma inside, in a sphere of fine points.
// After an answer the points circle the ball (`halo`), then line up around a small core (`dock`). `anchored` brings
// the points to a stop. mercury, singularity, aurora, crystal, nihil: OrbScene. synapse: living
// neurons (OrbSynapse), the network when light. network: the first orb (OrbNetwork). `light`
// is the 2D version of each for small computers, without shaders (plasma: OrbFlat). Nothing is drawn again while `running` is false and no value changes.
Item {
    id: orb

    property string look: "plasma"
    property var w: null                        // the widget, for the network
    property bool busy: false
    property bool light: false
    property bool demo: false                   // shown at work without a request (OrbDemo)
    property var reaches: []                    // how far each web search has gone, 0 to 1 (the scenes draw them)
    readonly property bool scene: ["mercury", "singularity", "aurora", "crystal", "nihil"].includes(orb.look)
    readonly property bool darkInside: orb.scene && orb.look !== "nihil"
    property real timeLeft: 1                   // before the orb goes small, 1 to 0 (NiHiL shows it)
    readonly property bool flat: orb.light && !orb.scene && !orb.network
    readonly property real sceneRadius: (orb.width * 0.36 + (21 * orb.k - orb.width * 0.36) * orb.dock) * (0.05 + 0.95 * orb.assemble)
    readonly property bool synapse: orb.look === "synapse" && !orb.light
    readonly property bool network: orb.look === "network" || (orb.look === "synapse" && orb.light)
    readonly property bool ownRays: orb.scene || orb.synapse        // draws the web searches itself
    property bool running: false
    property bool anchored: false
    property bool thinking: false
    property real activity: 0                   // 0 at rest, 1 in full activity
    property real tokensPerSecond: 0
    property real assemble: 1
    property real halo: 0
    property real dock: 0
    property real hollow: 0                     // 1: `core` holds words
    property int nodeCount: 36                  // the widget's density setting: twenty points for each
    property real k: 1
    property color colorA: "white"
    property color colorB: "white"
    property color ink: "white"
    property alias core: coreItem.data

    readonly property real ballRadius: orb.width * 0.30
    readonly property real shellRadius: orb.width * 0.385
    // Small, it keeps a tenth of its size, and stays large enough to be seen.
    readonly property real ballScale: (1 + (Math.max(0.1, 9 * orb.k / Math.max(1, orb.ballRadius)) - 1) * orb.dock) * (0.1 + 0.9 * orb.assemble)
    readonly property real restRadius: Math.max(orb.width * 0.075, 18 * orb.k)
    readonly property int rings: Math.ceil(orb.nodeCount / 24)

    // From the orb's centre to the widget's sides, where the web searches land. The names before the return only say when
    // to measure again.
    readonly property point _centre: {
        orb.w?.width; orb.w?.height; orb.w?.faceBodyLeft; orb.x; orb.width; orb.parent?.width
        return orb.parent && orb.w ? orb.parent.mapToItem(orb.w, orb.x + orb.width / 2, 0) : Qt.point(0, 0)
    }
    property real nudge: 0                      // how far the orb is pushed aside for now: the searches still end on the frame
    readonly property real roomLeft: Math.max(1, orb._centre.x + orb.nudge)
    readonly property real roomRight: Math.max(1, (orb.w?.width ?? 0) - orb._centre.x - orb.nudge)
    function rise(room: real): real { return Math.min(room * Math.tan(Math.PI / 6), orb.width * 0.46) }
    // The scenes glow in the accent; a dark accent (light themes) is brought up, these orbs being dark inside.
    readonly property color glow: orb.darkInside && orb.colorA.hslLightness < 0.6 ? Qt.hsla(Math.max(0, orb.colorA.hslHue), orb.colorA.hslSaturation, 0.7, 1) : orb.colorA
    readonly property real lastHit: Math.min(orb._hitAge.x, orb._hitAge.y, orb._hitAge.z, orb._hitAge.w)

    readonly property real lastAngle: {
        const key = ["x", "y", "z", "w"].find(n => orb._hitAge[n] === orb.lastHit)
        return orb._hitAngle[key]
    }

    readonly property real clock: orb._time
    property real _time: 0
    property real _flow: 0
    property real _spin: 0
    property real _turn: 0
    property real _free: 1                      // 0: the points are held still
    property real _energy: 0
    property real _pace: 0
    property vector4d _hitAngle: Qt.vector4d(0, 0, 0, 0)
    property vector4d _hitAge: Qt.vector4d(1, 1, 1, 1)
    property int _nextHit: 0
    readonly property bool _struck: orb.lastHit < 1

    // Something hits the rim: a ring runs across the sphere.
    function impact(angle: real): void {
        if (orb.w?.animationDisabled) return
        if (orb.network) { back.item?.triggerBurst(); return }
        const key = ["x", "y", "z", "w"][orb._nextHit]
        orb._nextHit = (orb._nextHit + 1) % 4
        const a = orb._hitAngle, g = orb._hitAge
        a[key] = angle
        g[key] = 0
        orb._hitAngle = a
        orb._hitAge = g
    }

    function advance(dt: real): void {
        const ease = rate => 1 - Math.exp(-rate * dt)
        orb._free += ((orb.anchored ? 0 : 1) - orb._free) * ease(9)
        if (orb.anchored && orb._free < 0.01) orb._free = 0
        orb._energy += (orb.activity * (orb.halo > 0 ? 0.35 : 1) - orb._energy) * ease(2.5)
        orb._pace += (Math.min(1, orb.tokensPerSecond / 60) - orb._pace) * ease(2)
        orb._time += dt * (0.6 + 1.6 * orb._energy)
        orb._flow += dt * (0.5 + 1.5 * orb._energy) * orb._free
        // The sphere keeps still under the halo: each point left it from where it was.
        orb._spin += dt * (0.10 + 0.55 * orb._pace + (orb.thinking ? 0.25 : 0)) * orb._free * Math.max(0, 1 - 4 * orb.halo)
        orb._turn = orb.halo > 0 ? orb._turn + dt * 0.18 * orb.halo * (1 - orb.dock) : 0
        if (orb._struck) {
            const g = orb._hitAge
            orb._hitAge = Qt.vector4d(Math.min(1, g.x + dt), Math.min(1, g.y + dt), Math.min(1, g.z + dt), Math.min(1, g.w + dt))
        }
    }
    readonly property bool _moving: !orb.network && (orb.running || orb._struck) && orb.visible && orb.width > 0
    FrameAnimation { running: orb._moving && !orb.light; onTriggered: orb.advance(Math.min(0.1, frameTime)) }
    // In 2D, 15 frames per second: the processor draws.
    Timer { interval: 66; repeat: true; running: orb._moving && orb.light; onTriggered: orb.advance(interval / 1000) }

    component Points: ShaderEffect {
        anchors.fill: parent
        property real half_: 1
        readonly property real count: Math.max(24, Math.min(96, orb.nodeCount)) * 20
        readonly property real side: orb.width
        readonly property real k: orb.k
        readonly property real spin: orb._spin
        readonly property real turn: orb._turn
        readonly property real flow: orb._flow
        readonly property real energy: orb._energy
        readonly property real assemble: orb.assemble
        readonly property real halo: orb.halo
        readonly property real dock: orb.dock
        readonly property real rings: orb.rings
        readonly property real hollow: orb.hollow
        readonly property vector4d hitAngle: orb._hitAngle
        readonly property vector4d hitAge: orb._hitAge
        readonly property color colorA: orb.colorA
        readonly property color colorB: orb.colorB
        readonly property color ink: orb.ink
        mesh: GridMesh { resolution: Qt.size(2 * Math.max(24, Math.min(96, orb.nodeCount)) * 20 - 1, 1) }
        vertexShader: WidgetFiles.url("shaders/OrbPoints.vert.qsb")
        fragmentShader: WidgetFiles.url("shaders/OrbPoints.frag.qsb")
    }

    Loader {
        id: back
        anchors.fill: parent
        sourceComponent: orb.network ? networkOrb : orb.scene ? sceneOrb : orb.synapse ? synapseOrb : orb.flat ? flatOrb : deepOrb
    }
    Component { id: flatOrb; OrbFlat { orb: orb } }
    Component { id: sceneOrb; OrbScene { orb: orb } }
    Component { id: synapseOrb; OrbSynapse { orb: orb } }
    Component { id: nearNeurons; OrbNeurons { orb: orb } }
    Component {
        id: networkOrb
        OrbNetwork {
            aiState: orb.demo ? "generating" : orb.w.aiState === "collapsed" ? "frozen" : orb.w.aiState
            activity: orb.demo ? 1 : Math.max(0.25, orb.w.activityFactor)
            assemble: orb.assemble
            birthRings: orb.w.birthRings
            birthPulse: orb.w.birthPulse
            birthActive: orb.w.birthAnimActive
            deathActive: orb.w.deathAnimActive
            connecting: orb.w.copilotService.isGenerating && orb.w.copilotService.lastAnswer.length === 0 && orb.w.copilotService.reasoningText.length === 0
            streaming: (aiState === "thinking" || aiState === "generating") && !connecting
            tokensPerSecond: orb.tokensPerSecond
            halo: orb.halo
            dock: orb.dock
            hollow: orb.hollow
            running: orb.running
            breathing: orb.busy
            design: orb.w.designIris ? "iris" : orb.w.designPrism ? "prism" : ""
            calm: orb.light
            nodeCount: orb.nodeCount
            scaleFactor: orb.k
            cornerRadius: width / 2
            nodeColor: orb.w.colAccent
            edgeColor: orb.w.colEdge
            thinkColor: orb.w.colThinking
            sparkColor: orb.ink
            Component.onCompleted: repaint()
            onWidthChanged: repaint()
            onNodeColorChanged: repaint()
        }
    }
    Component {
        id: deepOrb
        Item {
            Points { half_: -1; visible: orb.halo < 0.4 }
            ShaderEffect {
                readonly property real extent: 1.9
                readonly property real time: orb._time
                readonly property real energy: orb._energy
                readonly property real hollow: orb.hollow
                readonly property real dock: orb.dock
                readonly property real dark: orb.ink.hslLightness > 0.5 ? 1 : 0
                readonly property vector4d hitAngle: orb._hitAngle
                readonly property vector4d hitAge: orb._hitAge
                readonly property color colorA: orb.colorA
                readonly property color colorB: orb.colorB
                readonly property color ink: orb.ink
                anchors.centerIn: parent
                width: 2 * orb.ballRadius * extent
                height: width
                scale: orb.ballScale
                opacity: Math.min(1, orb.assemble * 4)
                fragmentShader: WidgetFiles.url("shaders/OrbBody.frag.qsb")
            }
        }
    }
    // The words stand between the far points and the near ones; the network has its own place for them.
    Item {
        id: coreItem
        z: 1
        parent: (orb.network ? back.item?.slot : null) ?? orb
        anchors.fill: parent
    }
    Loader { z: 2; anchors.fill: parent; active: !orb.flat && !orb.network && !orb.scene; sourceComponent: orb.synapse ? nearNeurons : nearPoints }
    Component { id: nearPoints; Points {} }
}
