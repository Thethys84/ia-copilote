pragma ComponentBehavior: Bound

import QtQuick

// The web searches under way, one beam each (six at most). Its origin is the orb's centre.
Item {
    id: rays
    required property var w
    required property var orb
    property int searches: 0
    readonly property bool active: rays._used > 0
    property int _used: 0
    property int _launched: 0
    readonly property var reaches: {
        const list = []
        for (let i = 0; i < pool.count; i++) list.push(pool.itemAt(i)?.reach ?? 0)
        return list
    }
    signal hit(real angle)

    onSearchesChanged: rays.sync()
    // As many beams out as searches: the missing ones leave one after the other, the oldest come back first.
    function sync(): void {
        const all = []
        for (let i = 0; i < pool.count; i++) all.push(pool.itemAt(i))
        const out = all.filter(r => r && r.out).sort((a, b) => a.order - b.order)
        for (let i = 0; i < out.length - rays.searches; i++) out[i].recall()
        if (out.length >= Math.min(pool.count, rays.searches)) return
        const ready = all.findIndex(r => r && r.free)
        if (ready >= 0) {
            all[ready].order = ++rays._launched
            all[ready].launch(ready)
        }
        next.restart()
    }
    Timer { id: next; interval: 140; onTriggered: rays.sync() }

    Repeater {
        id: pool
        model: 6
        WebRay {
            w: rays.w
            orb: rays.orb
            onFreeChanged: rays._used += free ? -1 : 1
            onHit: angle => rays.hit(angle)
        }
    }
}
