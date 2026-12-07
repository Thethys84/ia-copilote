import QtQuick

// What the orb does when the person picks a look: it works, searches the web, pours an answer. Ten seconds a round.
Item {
    id: demo
    property int rounds: 1
    property int step: -1
    readonly property bool on: demo.step >= 0
    readonly property int searches: [2, 3, 4].includes(demo.step % 10) ? 2 : 0
    readonly property bool pouring: [6, 7, 8].includes(demo.step % 10)
    function play(): void { demo.step = 0; tick.restart() }
    function stop(): void { demo.step = -1 }
    Timer {
        id: tick
        interval: 1000
        repeat: true
        running: demo.on
        onTriggered: demo.step = demo.step + 1 < 10 * demo.rounds ? demo.step + 1 : -1
    }
}
