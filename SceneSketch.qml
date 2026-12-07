pragma ComponentBehavior: Bound

import QtQuick

// The light versions of the scene orbs: a few lines and shapes on a canvas, 15 times a second while something moves.
Canvas {
    id: sketch
    required property var orb
    readonly property real clock: sketch.orb.clock
    readonly property real radius: sketch.orb.sceneRadius
    readonly property color glow: sketch.orb.glow
    readonly property string look: sketch.orb.look
    readonly property var reaches: sketch.orb.reaches
    readonly property real hollow: sketch.orb.hollow
    property var faces: []              // the crystal's: { n: direction, p: corners }
    renderStrategy: Canvas.Threaded

    onClockChanged: sketch.requestPaint()
    onRadiusChanged: sketch.requestPaint()
    onGlowChanged: sketch.requestPaint()
    onLookChanged: sketch.requestPaint()
    onHollowChanged: sketch.requestPaint()
    Component.onCompleted: sketch.faces = sketch.dodecahedron()

    // literal: the insides of these orbs are dark by design, whatever the theme
    readonly property string night: "rgba(8,16,21,"

    function shade(alpha: real, white: real): string {
        const c = sketch.glow, up = v => Math.round((v + (1 - v) * white) * 255)
        return "rgba(" + up(c.r) + "," + up(c.g) + "," + up(c.b) + "," + Math.max(0, Math.min(1, alpha)).toFixed(3) + ")"
    }
    function line(g: var, points: var, width: real, style: var): void {
        g.strokeStyle = style
        g.lineWidth = width
        g.beginPath()
        points.forEach((p, i) => i ? g.lineTo(p[0], p[1]) : g.moveTo(p[0], p[1]))
        g.stroke()
    }
    function disc(g: var, r: real, fill: var, stroke: var, width: real): void {
        g.beginPath()
        g.arc(0, 0, r, 0, Math.PI * 2)
        if (fill) { g.fillStyle = fill; g.fill() }
        if (stroke) { g.strokeStyle = stroke; g.lineWidth = width; g.stroke() }
    }
    // Dark behind the words.
    function well(g: var, r: real): void {
        if (sketch.hollow < 0.5 || sketch.orb.dock > 0.5) return
        const f = g.createRadialGradient(0, 0, r * 0.3, 0, 0, r * 0.75)
        f.addColorStop(0, sketch.night + "0.92)")
        f.addColorStop(1, sketch.night + "0)")
        sketch.disc(g, r * 0.75, f, null, 0)
    }
    // Each search under way: `draw(from, to, full)` along x, turned towards where it lands.
    function rays(g: var, start: real, draw: var): void {
        for (let i = 0; i < 6; i++) {
            const reach = sketch.reaches[i] ?? 0
            if (reach < 0.02) continue
            const right = i % 2 === 0, side = right ? sketch.orb.roomRight : sketch.orb.roomLeft
            const x = right ? side : -side, y = [-1, 1, 0][Math.floor(i / 2)] * sketch.orb.rise(side)
            const full = Math.hypot(x, y)
            g.save()
            g.rotate(Math.atan2(y, x))
            draw(start, start + (full - start) * reach, full)
            g.restore()
        }
    }
    function dodecahedron(): var {
        const f = 1.618034, v = []
        for (const a of [-1, 1]) for (const b of [-f, f]) v.push([0, a, b], [a, b, 0], [b, 0, a])
        const dot = (a, b) => a[0] * b[0] + a[1] * b[1] + a[2] * b[2], unit = a => a.map(x => x / Math.hypot(a[0], a[1], a[2]))
        const near = (a, b) => Math.hypot(a[0] - b[0], a[1] - b[1], a[2] - b[2]) < 2.1
        // Its corners are the middles of an icosahedron's faces, its faces that one's corners.
        const corners = []
        for (let i = 0; i < 12; i++) for (let j = i + 1; j < 12; j++) for (let k = j + 1; k < 12; k++)
            if (near(v[i], v[j]) && near(v[j], v[k]) && near(v[i], v[k]))
                corners.push({ of: [i, j, k], p: unit([0, 1, 2].map(n => v[i][n] + v[j][n] + v[k][n])) })
        return v.map((axis, i) => {
            const n = unit(axis), p = corners.filter(c => c.of.includes(i)).map(c => c.p)
            const a = unit(p[0].map((x, m) => x - n[m] * dot(p[0], n))), b = [n[1] * a[2] - n[2] * a[1], n[2] * a[0] - n[0] * a[2], n[0] * a[1] - n[1] * a[0]]
            return { n: n, p: p.sort((s, t) => Math.atan2(dot(s, b), dot(s, a)) - Math.atan2(dot(t, b), dot(t, a))) }
        })
    }

    onPaint: {
        const g = getContext("2d")
        g.reset()
        if (width <= 0 || radius <= 0) return
        g.translate(sketch.orb.roomLeft, height / 2)
        const r = sketch.radius, t = sketch.clock * 0.7, e = sketch.orb._energy, hit = sketch.orb.lastHit
        if (sketch.look === "mercury") sketch.mercury(g, r, t, e, hit)
        else if (sketch.look === "singularity") sketch.singularity(g, r, t, e)
        else if (sketch.look === "aurora") sketch.aurora(g, r, t, e)
        else if (sketch.look === "nihil") sketch.nihil(g, r, t, e, hit)
        else sketch.crystal(g, r, t)
        if (hit < 1 && sketch.look !== "mercury" && sketch.look !== "nihil") sketch.disc(g, r * (1 + 0.5 * hit), null, sketch.shade(0.8 * (1 - hit), 0), 3 * (1 - hit) + 0.3)
    }

    function mercury(g: var, r: real, t: real, e: real, hit: real): void {
        sketch.rays(g, r * 0.9, (a, z) => {
            g.fillStyle = sketch.night + "1)"
            g.strokeStyle = sketch.shade(0.9, 0)
            g.lineWidth = 1.3
            g.beginPath()
            g.moveTo(a - 6, -r * 0.24)
            g.quadraticCurveTo(a + r * 0.22, -4, z, -3)
            g.lineTo(z, 3)
            g.quadraticCurveTo(a + r * 0.22, 4, a - 6, r * 0.24)
            g.fill()
            g.stroke()
        })
        const k = 0.008 + 0.02 * e + 0.04 * (1 - hit), f = g.createLinearGradient(-r * 0.6, -r, r * 0.6, r)
        f.addColorStop(0, sketch.shade(0.95, 0.4))
        f.addColorStop(0.2, "rgba(27,42,51,1)")
        f.addColorStop(0.6, "rgba(7,13,17,1)")
        f.addColorStop(0.86, "rgba(21,34,42,1)")
        f.addColorStop(1, sketch.shade(0.8, 0))
        g.beginPath()
        for (let i = 0; i <= 72; i++) {
            const a = i / 72 * Math.PI * 2, d = r * (0.95 + k * (Math.sin(a * 3 + t * 2) + Math.sin(a * 5 - t * 1.6) + Math.sin(a * 2 + t)))
            if (i) g.lineTo(Math.cos(a) * d, Math.sin(a) * d)
            else g.moveTo(Math.cos(a) * d, Math.sin(a) * d)
        }
        g.closePath()
        g.fillStyle = f
        g.fill()
        g.strokeStyle = sketch.shade(0.85, 0)
        g.lineWidth = 1.4
        g.stroke()
    }

    // Half of the disc's rings: the far ones behind the shadow, the near ones under the words. One line each, with a
    // light that travels along it.
    function rings(g: var, r: real, t: real, e: real, near: bool): void {
        for (let i = 0; i < 6; i++) {
            const size = r * (0.99 + 0.095 * i), points = [], f = g.createLinearGradient(-size, 0, size, 0)
            for (let m = 0; m <= 16; m++) {
                const a = (near ? 0 : Math.PI) + m * Math.PI / 16
                points.push([Math.cos(a) * size, Math.sin(a) * size * 0.42])
            }
            const at = 0.5 + 0.42 * Math.cos(t * (1.5 - 0.15 * i) + i * 1.7 + (near ? 0 : Math.PI)), top = (0.95 - 0.14 * i) * (0.65 + 0.35 * e)
            f.addColorStop(0, sketch.shade(top * 0.45, 0))
            f.addColorStop(at, sketch.shade(top, 0.6 - 0.09 * i))
            f.addColorStop(1, sketch.shade(top * 0.3, 0))
            sketch.line(g, points, r * (0.055 - 0.004 * i), f)
        }
    }
    function singularity(g: var, r: real, t: real, e: real): void {
        sketch.rays(g, r * 1.2, (a, z, full) => {
            const from = full - (z - a), points = []
            for (let i = 0; i <= 12; i++) {
                const x = from + (full - from) * i / 12
                points.push([x, r * 0.12 * Math.sin((full - x) / (full - a) * Math.PI)])
            }
            sketch.line(g, points, 1.6, sketch.shade(0.55, 0))
            const p = points[Math.floor((1 - t * 1.5 % 1) * 12)]
            g.fillStyle = sketch.shade(1, 0.6)
            g.beginPath()
            g.arc(p[0], p[1], 2.4, 0, Math.PI * 2)
            g.fill()
        })
        g.save()
        g.rotate(-0.16)
        // The light of the far side, bent over the shadow.
        for (let i = 0; i < 4; i++) {
            g.strokeStyle = sketch.shade((0.85 - 0.2 * i) * (0.65 + 0.35 * e), 0.5 - 0.12 * i)
            g.lineWidth = r * 0.03
            g.beginPath()
            g.arc(0, 0, r * (0.80 + 0.045 * i), Math.PI * 1.12, Math.PI * 1.88)
            g.stroke()
        }
        sketch.rings(g, r, t, e, false)
        sketch.disc(g, r * 0.76, "rgba(0,0,0,1)", sketch.shade(0.9, 0.5), 1.6)
        sketch.rings(g, r, t, e, true)
        g.restore()
    }

    // The ring of ticks: the same sums as shaders/Nihil.frag.
    function nihil(g: var, r: real, t: real, e: real, hit: real): void {
        const rest = sketch.orb.dock, base = 0.80, full = 0.36, aims = []
        sketch.disc(g, r * (0.70 - 0.28 * rest), sketch.shade(0.07 + 0.04 * e + 0.83 * rest, 0), sketch.shade(0.18, 0), 1)
        for (let k = 0; k < 6; k++) {
            const side = k % 2 === 0 ? sketch.orb.roomRight : sketch.orb.roomLeft
            if ((sketch.reaches[k] ?? 0) > 0.01)
                aims.push({ reach: sketch.reaches[k], angle: Math.atan2([-1, 1, 0][Math.floor(k / 2)] * sketch.orb.rise(side), k % 2 === 0 ? side : -side) })
        }
        const apart = (a, b) => Math.abs(Math.atan2(Math.sin(a - b), Math.cos(a - b)))
        for (let i = 0; i < 60; i += rest > 0.5 ? 2 : 1) {
            const angle = i * Math.PI / 30 - Math.PI / 2, major = i % 5 === 0
            const a = 0.5 + 0.5 * Math.sin(t * 3.4 + i * 0.9 + 1.6 * Math.sin(i * 1.7 + t * 1.3)), b = 0.5 + 0.5 * Math.sin(t * 2.1 - i * 0.37)
            const work = Math.min(1, e * 1.8)
            let l = (major ? 0.50 : 0.28) * (1 - work) + (0.1 + 0.9 * a * (0.35 + 0.65 * b)) * work
            for (const aim of aims) l += (1 - l) * Math.min(1, aim.reach * 3) * Math.exp(-Math.pow(apart(angle, aim.angle) / 0.17, 2))
            if (hit < 1) l += Math.exp(-Math.pow((apart(angle, sketch.orb.lastAngle) - hit * 3.6) * 3, 2)) * (1 - hit)
            l = Math.max(0.1, Math.min(1, l))
            const to = r * (base + full * (l + (0.6 - l) * rest)), x = Math.cos(angle), y = Math.sin(angle)
            const lit = i + 0.5 < sketch.orb.timeLeft * 60 ? 1 : 0.22
            sketch.line(g, [[x * r * base, y * r * base], [x * to, y * to]], major ? 2.4 : 1.7, sketch.shade(lit * (0.42 + 0.58 * l), 0))
        }
        sketch.rays(g, r * (base + full), (a, z) => {
            sketch.line(g, [[a, 0], [z, 0]], 1.6, sketch.shade(0.45, 0))
            for (let x = a + (t * 68) % 26; x < z; x += 26) sketch.line(g, [[Math.max(a, x - 9), 0], [x, 0]], 2.4, sketch.shade(1, 0))
        })
    }

    function aurora(g: var, r: real, t: real, e: real): void {
        sketch.rays(g, r, (a, z, full) => {
            for (let j = 0; j < 3; j++) {
                const points = []
                for (let x = a; x <= z; x += 4)
                    points.push([x, Math.sin((x - a) / (full - a) * Math.PI) * r * 0.1 * Math.sin(x * 0.07 - t * 4 + j * 0.6)])
                if (points.length > 1) sketch.line(g, points, 1.5, sketch.shade(0.9 - 0.25 * j, j * 0.3))
            }
        })
        g.save()
        sketch.disc(g, r, sketch.night + "0.4)", null, 0)
        g.clip()
        for (let j = 0; j < 8; j++) {
            const s = j / 7, points = []
            for (let x = -1; x <= 1.01; x += 0.1)
                points.push([x * r, r * ((s - 0.5) * 0.9 + (0.26 * Math.sin(x * 3 + t * 0.9 + s * 2.4) + 0.12 * Math.sin(x * 6 - t * 1.2 + s * 5)) * (1 + 0.6 * e))])
            sketch.line(g, points, 1.5, sketch.shade(0.85 * (0.6 + 0.4 * e), s * 0.5))
        }
        g.restore()
        sketch.well(g, r)
        sketch.disc(g, r, null, sketch.shade(0.8, 0), 1.5)
    }

    function crystal(g: var, r: real, t: real): void {
        const rainbow = ["#ff5a5a", "#ffb04a", "#f5f06a", "#66e08a", "#5ab4ff", "#b07aff"]     // literal: the colours of light itself
        sketch.rays(g, r * 0.94, (a, z, full) => {
            const split = a + (full - a) * 0.3
            sketch.line(g, [[a, 0], [Math.min(split, z), 0]], 2, sketch.shade(1, 0.5))
            if (z > split) rainbow.forEach((c, j) => sketch.line(g, [[split, 0], [z, (j - 2.5) * r * 0.065 * (z - split) / (full - split)]], 2, c))
        })
        const a = t * 0.35, b = 0.5
        const turned = v => {
            const x = v[0] * Math.cos(a) + v[2] * Math.sin(a), z = -v[0] * Math.sin(a) + v[2] * Math.cos(a)
            return [x, v[1] * Math.cos(b) - z * Math.sin(b), v[1] * Math.sin(b) + z * Math.cos(b)]
        }
        g.lineJoin = "round"
        for (const f of sketch.faces.map(f => ({ n: turned(f.n), p: f.p.map(turned) })).sort((x, y) => x.n[2] - y.n[2])) {
            const near = f.n[2] > 0
            g.beginPath()
            f.p.forEach((p, i) => i ? g.lineTo(p[0] * r * 1.05, p[1] * r * 1.05) : g.moveTo(p[0] * r * 1.05, p[1] * r * 1.05))
            g.closePath()
            if (near) {
                g.fillStyle = sketch.night + "0.55)"
                g.fill()
                g.fillStyle = sketch.shade(0.05 + 0.5 * Math.max(0, -f.n[1] * 0.6 - f.n[0] * 0.5) * (1 - f.n[2] * 0.6), 0)
                g.fill()
            }
            g.strokeStyle = sketch.shade(near ? 0.9 : 0.35, 0)
            g.lineWidth = near ? 1.5 : 1
            g.stroke()
        }
        sketch.well(g, r)
    }
}
