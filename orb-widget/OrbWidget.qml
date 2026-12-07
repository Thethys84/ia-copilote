pragma ComponentBehavior: Bound

import QtQuick
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.shared.background.widgets
import "../ia-copilote" as Copilot

// IA Copilote's orb alone on the desktop, whatever style the conversation wears: the orb and its web searches, no words,
// and the family's frame only where it is asked for. It draws with IA Copilote's own files and follows its state (CopilotLink), so both must be installed.
AbstractBackgroundWidget {
    id: root

    configEntryName: "custom.ia-copilote-orb"
    defaultConfig: ({ placementStrategy: "free", freeWidth: 340, freeHeight: 260, widgetScale: 100, widgetOpacity: 100, colorMode: "auto", dim: 0, x: 60, y: 320,
        showBackground: false, showBorder: true, backgroundOpacity: 0.1, borderWidth: 1, borderOpacity: 0.12 })
    needsColText: true

    // ── The box ── free, in pixels; its size never changes the scale (as in IA Copilote).
    readonly property bool freeShape: true
    readonly property bool freeAllowed: true
    readonly property real _freeFit: 1.0
    readonly property real freeScale: 1.0
    readonly property real scaleFactor: root._baseScale
    property int boxWidth: 340
    property int boxHeight: 260
    function readBox(): void {
        const read = key => Number(DesktopWidgetLayout.value(root.outputName, root.configEntryName, key, 0)) || Number(Config.getNestedValue(root._configPath + "." + key, 0))
        root.boxWidth = Math.round(read("freeWidth") || 340)
        root.boxHeight = Math.round(read("freeHeight") || 260)
    }
    onOutputNameChanged: root.readBox()
    Component.onCompleted: root.readBox()
    Connections {
        target: Config
        function onRevisionChanged(): void { root.readBox() }
    }
    implicitWidth: Math.round(root.boxWidth * root.scaleFactor)
    implicitHeight: Math.round(root.boxHeight * root.scaleFactor)
    resizableAxes: ({ width: "freeWidth", height: "freeHeight" })
    resizeMinWidth: 140
    resizeMinHeight: 120
    resizeMaxWidth: 900
    resizeMaxHeight: 800

    // ── What the orb reads from its widget ── the state comes from IA Copilote, and so do the theme's colours, but on iRiS's and
    // Prism's frames: that glass turns light or dark with the wallpaper under it. The motion is its own.
    readonly property bool ownColours: root.framed && (root.designIris || root.designPrism)
    readonly property var source: Copilot.CopilotLink.source
    readonly property var copilotService: root.source?.copilotService ?? ({ isGenerating: false, lastAnswer: "", reasoningText: "", webSearches: 0, tokensPerSecond: 0, isExternalGenerating: false })
    readonly property string aiState: root.source?.aiState ?? "frozen"
    readonly property real activityFactor: root.source?.activityFactor ?? 0
    readonly property real birthRings: root.source?.birthRings ?? 0
    readonly property real birthPulse: root.source?.birthPulse ?? 0
    readonly property bool birthAnimActive: root.source?.birthAnimActive ?? false
    readonly property bool deathAnimActive: root.source?.deathAnimActive ?? false
    readonly property bool lowEnd: root.source?.lowEnd ?? false
    readonly property bool designIris: root.design === "iris"
    readonly property bool designPrism: root.design === "prism"
    // iRiS's palette is old while another family is active (see AiAgentWidget).
    readonly property bool familyAccents: root.ownColours && Plugins.active !== "iris" && root.look?.paletteName === "wallpaper"
    function familyInk(tint: color): color { return ColorUtils.readableAccentInk(tint, root.accentBackdrop, 4.5, root.widgetInk) }
    readonly property color surfaceInk: (root.ownColours ? null : root.source?.surfaceInk) ?? root.widgetInk
    readonly property color colAccent: (root.ownColours ? null : root.source?.colAccent) ?? (root.familyAccents ? root.familyInk(FamilyStyle.accent) : root.widgetAccentVisible)
    readonly property color colEdge: (root.ownColours ? null : root.source?.colEdge) ?? (root.familyAccents ? root.familyInk(FamilyStyle.secondaryAccent) : root.widgetAccent2Visible)
    readonly property color colThinking: (root.ownColours ? null : root.source?.colThinking) ?? (root.familyAccents ? root.familyInk(Appearance.colors.colTertiary) : root.widgetAccent3Visible)
    readonly property bool animationDisabled: GameMode.active || Appearance.gameModeMinimal || GlobalStates.screenLocked || !root.motionActive
    readonly property int motionMove: FamilyStyle.motionEnabled ? FamilyStyle.moveDuration : 0
    readonly property bool eased: !root.animationDisabled && root.motionMove > 0

    // ── The family's frame ── each design keeps its own choice: shown, hidden, or as the sheet's Background says.
    property string design: ""
    property var faceOwner: null
    function wearFace(face: var, design: string): void {
        root.faceOwner = face
        root.design = design
    }
    // Only the face that wears it takes it off: a new face may already be in place when the old one goes.
    function leaveFace(face: var): void {
        if (root.faceOwner !== face) return
        root.faceOwner = null
        root.design = ""
    }
    readonly property string frameChoice: String(root._readConfigKey(({ nihil: "frameNihil", iris: "frameIris", prism: "framePrism" })[root.design] ?? "framePlain") ?? "auto")
    readonly property bool framed: root.frameChoice === "shown" || (root.frameChoice === "auto" && root._readConfigKey("showBackground") === true)
    // What the family's face and the plain surface read.
    readonly property bool showBackground: root.framed
    readonly property bool showBorder: root.framed && root._readConfigKey("showBorder") !== false
    widgetSurfaceEnabled: root.framed
    Item {
        anchors.fill: parent
        z: -2
        opacity: root.shown
        WidgetSurface {
            widget: root
            anchors.fill: parent
            surfaceOpacity: Number(root._readConfigKey("backgroundOpacity") ?? 0.1)
            surfaceBorderWidth: root.showBorder ? Number(root._readConfigKey("borderWidth") ?? 1) : 0
            shown: !root.familyFaced && root.framed
        }
    }

    // ── At rest ── the points circle the ball for a while, then: small, still large, or gone (never while arranging).
    readonly property string restMode: String(root._readConfigKey("orbRestMode") ?? "small")
    readonly property int restSeconds: Math.max(0, Math.min(300, Math.round(Number(root._readConfigKey("orbRest") ?? 10))))
    readonly property bool busy: (root.source?.widgetBusy ?? false) || root.copilotService.isGenerating
    readonly property bool settled: !root.busy && !demo.on
    readonly property bool resting: root.settled && !rest.running
    property real timeLeft: 1
    property real halo: root.settled && root.restMode !== "large" ? 1 : 0
    property real dock: root.resting && root.restMode === "small" ? 1 : 0
    property real shown: root.resting && root.restMode === "hidden" && !GlobalStates.widgetEditMode ? 0 : 1
    Behavior on halo { enabled: root.eased; NumberAnimation { duration: 1100; easing.type: Easing.InOutCubic } }
    Behavior on dock { enabled: root.eased; NumberAnimation { duration: root.resting ? 1400 : 500; easing.type: Easing.InOutCubic } }
    Behavior on shown { enabled: root.eased; NumberAnimation { duration: 600; easing.type: Easing.InOutCubic } }
    onSettledChanged: {
        wait.stop()
        rest.stop()
        root.timeLeft = 1
        if (!root.settled || root.restSeconds === 0) return
        rest.restart()
        if (!root.animationDisabled) wait.restart()
    }
    onBusyChanged: if (root.busy) demo.stop()
    Timer { id: rest; interval: Math.max(1, root.restSeconds) * 1000; onTriggered: root.timeLeft = 1 }
    NumberAnimation { id: wait; target: root; property: "timeLeft"; from: 1; to: 0; duration: rest.interval }

    // A look or a rest just picked shows itself: at work, large, then at rest.
    readonly property string picked: orb.look + orb.light + root.restMode
    property bool ready: false
    Timer { interval: 1500; running: true; onTriggered: root.ready = true }
    onPickedChanged: if (root.ready && !root.busy) demo.play()
    Copilot.OrbDemo { id: demo }

    Item {
        anchors.fill: parent
        opacity: root.shown * (root.familyFaced ? root.widgetOpacity * root.dimOpacity : 1) * (root.source?.alive ?? false ? 1 : 0.45)
        visible: opacity > 0
        // Without a frame: where the wallpaper is as light (or as dark) as the orb, a soft shade sets it off.
        Canvas {
            id: shade
            readonly property bool light: root.colAccent.hslLightness > 0.5
            readonly property color tone: shade.light ? "black" : "white"     // literal: a shade, whatever the theme
            anchors.centerIn: orb
            width: orb.width
            height: width
            visible: !root.framed && shade.light === root.regionIsBright
            opacity: 0.4
            scale: 1 - 0.62 * root.dock
            onToneChanged: shade.requestPaint()
            onWidthChanged: shade.requestPaint()
            onPaint: {
                const g = shade.getContext("2d"), c = shade.width / 2
                g.reset()
                const fill = g.createRadialGradient(c, c, 0, c, c, c)
                for (const [at, alpha] of [[0, 0.85], [0.45, 0.7], [0.75, 0.25], [1, 0]]) fill.addColorStop(at, Qt.alpha(shade.tone, alpha))
                g.fillStyle = fill
                g.fillRect(0, 0, shade.width, shade.height)
            }
        }
        Copilot.Orb {
            id: orb
            anchors.centerIn: parent
            width: Math.min(parent.height, parent.width * 0.8)
            height: width
            w: root
            k: root.scaleFactor
            look: String(root._readConfigKey("orbLook") ?? "plasma")
            light: root.lowEnd || GraphicsInfo.api === GraphicsInfo.Software
            busy: root.busy || demo.on
            demo: demo.on
            reaches: rays.reaches
            anchored: rays.active
            timeLeft: root.timeLeft
            activity: demo.on ? 1 : root.busy ? Math.max(0.35, root.activityFactor) : root.activityFactor
            thinking: root.aiState === "thinking"
            tokensPerSecond: demo.on ? 30 : root.copilotService.isExternalGenerating && !root.copilotService.isGenerating ? 22 : root.copilotService.tokensPerSecond
            assemble: root.source?.assemble ?? 1
            halo: root.halo
            dock: root.dock
            // At rest nothing moves, and nothing is drawn again.
            running: !root.animationDisabled && parent.visible && (root.busy || demo.on || rays.active || root.activityFactor > 0
                || (!root.resting && root.restMode !== "large") || (root.halo > 0 && root.halo < 1) || (root.dock > 0 && root.dock < 1))
            nodeCount: root.lowEnd ? 24 : 48
            colorA: root.aiState === "thinking" ? root.colThinking : root.colAccent
            colorB: root.colEdge
            ink: root.surfaceInk
            Behavior on colorA { enabled: !root.animationDisabled; ColorAnimation { duration: 600 } }
        }
        Copilot.WebRays {
            id: rays
            z: -1
            w: root
            orb: orb
            x: orb.x + orb.width / 2
            y: orb.y + orb.height / 2
            searches: Math.max(demo.searches, root.copilotService.webSearches)
            onHit: angle => orb.impact(angle)
        }
    }
}
