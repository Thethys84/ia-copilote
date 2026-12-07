import QtQuick

// One half of the Synapse orb's neurons, far (-1) or near (1), placed by the graphics card.
ShaderEffect {
    id: neurons
    required property var orb
    property real half_: 1
    readonly property real cells: Math.max(34, Math.min(96, neurons.orb.nodeCount + 12))
    // The bodies, three axons and six dendrites for each, and thirty strands for the web searches.
    readonly property real strands: neurons.cells * 10 + 30
    readonly property real side: neurons.orb.width
    readonly property real k: neurons.orb.k
    readonly property real spin: neurons.orb._spin
    readonly property real turn: neurons.orb._turn
    readonly property real flow: neurons.orb._flow
    readonly property real clock: neurons.orb.clock
    readonly property real energy: neurons.orb._energy
    readonly property real assemble: neurons.orb.assemble
    readonly property real halo: neurons.orb.halo
    readonly property real dock: neurons.orb.dock
    readonly property real rings: neurons.orb.rings
    readonly property real hollow: neurons.orb.hollow
    readonly property vector4d hitAngle: neurons.orb._hitAngle
    readonly property vector4d hitAge: neurons.orb._hitAge
    readonly property var reaches: neurons.orb.reaches
    readonly property vector4d reachA: Qt.vector4d(reaches[0] ?? 0, reaches[1] ?? 0, reaches[2] ?? 0, reaches[3] ?? 0)
    readonly property vector4d reachB: Qt.vector4d(reaches[4] ?? 0, reaches[5] ?? 0, 0, 0)
    readonly property vector4d ends: Qt.vector4d(neurons.orb.roomLeft, neurons.orb.roomRight, neurons.orb.rise(neurons.orb.roomLeft), neurons.orb.rise(neurons.orb.roomRight))
    readonly property color colorA: neurons.orb.colorA
    readonly property color colorB: neurons.orb.colorB
    readonly property color ink: neurons.orb.ink
    mesh: GridMesh { resolution: Qt.size(neurons.strands * 15 - 1, 1) }
    vertexShader: WidgetFiles.url("shaders/Synapse.vert.qsb")
    fragmentShader: WidgetFiles.url("shaders/Synapse.frag.qsb")
}
