pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import Quickshell
import Quickshell.Io
import qs
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import qs.modules.shared.background.widgets

AbstractBackgroundWidget {
    id: root

    CopilotService {
        id: copilotService
        active: root.visible
    }
    readonly property alias copilotService: copilotService

    Component.onDestruction: {
        copilotService.stopGeneration()
    }

    configEntryName: "custom.ia-copilote"
    property bool showFullWarning: false
    property bool showTurboWarning: false
    defaultConfig: ({
        placementStrategy: "free",
        freeWidth: 440,
        freeHeight: 320,
        widgetScale: 100,
        widgetOpacity: 100,
        colorMode: "auto",
        dim: 0,
        showBackground: true,
        useBlur: false,
        showBorder: true,
        backgroundOpacity: 0.10,
        borderWidth: 1,
        borderOpacity: 0.12,
        cornerRadius: -1,
        x: 60,
        y: 620
    })

    // ── Environment and Available Space Detection (iNiR) ──
    readonly property real screenW: root.desktop?.screen?.width ?? Quickshell.screens[0]?.width ?? 1920
    readonly property real screenH: root.desktop?.screen?.height ?? Quickshell.screens[0]?.height ?? 1080

    readonly property real envZoneBottom: (root.placement && root.placement.zoneBottom > 0)
        ? root.placement.zoneBottom
        : (root.screenH - 48)
    readonly property real envZoneRight: (root.placement && root.placement.zoneRight > 0)
        ? root.placement.zoneRight
        : (root.screenW - 32)

    // Available space from the bottom / right corner of the widget in normal position
    readonly property real spaceBelow: Math.max(0, root.envZoneBottom - (root.y + Math.round(root.normalHeight * root.scaleFactor)))
    readonly property real spaceRight: Math.max(0, root.envZoneRight - (root.x + Math.round(root.normalWidth * root.scaleFactor)))

    // Active state of the settings or sub-editors (Backend, QuickPrompt, Model)
    readonly property bool isSettingsActive: root.showSettings || root.showBackendEditor || root.showQuickPromptEditor || root.showModelSelector

    // ── Full Decoupling of Scale and Pixel Dimensions ──
    // This widget lays out its content with fluid reflow, independent and in pixels (Width x Height).
    // Resizing (drag or settings) must NEVER alter the scaleFactor (no scale increase/decrease).
    readonly property bool freeShape: true
    readonly property real _freeFit: 1.0
    readonly property real freeScale: 1.0
    readonly property real scaleFactor: root._baseScale

    // ── Stable Geometry and Dimensions (Anti-Jank / Anti-Slip) ──
    property int _committedWidth: 440
    property int _committedHeight: 320

    // Normal dimensions: STRICTLY locked to _committedWidth / _committedHeight.
    // This guarantees that the iNiR settings sheet (IrisWidgetSheet) and the widget remain
    // 100% STILL (frozen) during any manipulation, eliminating any cursor drift.
    readonly property int normalWidth: root._committedWidth
    readonly property int normalHeight: root._committedHeight

    // Detection of an ongoing resize (either by mouse drag or by the slider in the settings)
    readonly property bool isSizingActive: root._isResizing || root._previewing || _previewSettleTimer.running

    function _syncCommittedSizes(): void {
        let fw = Number(DesktopWidgetLayout.value(root.outputName, root.configEntryName, "freeWidth", 0))
        if (!(fw > 0)) fw = Number(Config.getNestedValue(root._configPath + ".freeWidth", 0))
        if (fw > 0) {
            root._committedWidth = Math.round(fw)
        } else {
            const cw = Number(DesktopWidgetLayout.value(root.outputName, root.configEntryName, "contentWidth", 0))
                || Number(Config.getNestedValue(root._configPath + ".contentWidth", 0)) || 440
            if (cw > 0) root._committedWidth = Math.round(cw)
        }

        let fh = Number(DesktopWidgetLayout.value(root.outputName, root.configEntryName, "freeHeight", 0))
        if (!(fh > 0)) fh = Number(Config.getNestedValue(root._configPath + ".freeHeight", 0))
        if (fh > 0) {
            root._committedHeight = Math.round(fh)
        } else {
            const ch = Number(DesktopWidgetLayout.value(root.outputName, root.configEntryName, "contentHeight", 0))
                || Number(Config.getNestedValue(root._configPath + ".contentHeight", 0)) || 320
            if (ch > 0) root._committedHeight = Math.round(ch)
        }
    }

    // ── Magnetic Snapping (Smart stop against other widgets and edges) ──
    property bool _isSnappedW: false
    property bool _isSnappedH: false

    function _snapSize(rawW: real, rawH: real): var {
        let bestW = rawW
        let bestH = rawH
        const snapDistance = 14
        const gap = (typeof DesktopArrange !== "undefined" && DesktopArrange.gap > 0) ? DesktopArrange.gap : 16
        const room = typeof DesktopArrange !== "undefined" ? DesktopArrange.roomOf(root.outputName) : null
        const others = typeof DesktopArrange !== "undefined" ? DesktopArrange.othersOf(root.outputName, root.editInstanceKey, root._stackId) : []

        // Width snapping (X axis)
        let minDiffW = snapDistance + 1
        const rightTargets = []
        if (room && room.right > 0) {
            rightTargets.push(room.right - root.x)
            rightTargets.push(room.right - gap - root.x)
        }
        for (let i = 0; i < others.length; i++) {
            const o = others[i]
            if (!o || o.w < 2 || o.h < 2) continue
            // 1. Stop just before the neighbor (with gap spacing)
            rightTargets.push(o.x - gap - root.x)
            // 2. Align right edge with the neighbor's right edge
            rightTargets.push(o.x + o.w - root.x)
            // 3. Stop just after the neighbor (with gap spacing)
            rightTargets.push(o.x + o.w + gap - root.x)
        }

        for (let i = 0; i < rightTargets.length; i++) {
            const candidateW = Math.round(rightTargets[i])
            if (candidateW >= root.resizeMinWidth && candidateW <= root.resizeMaxWidth) {
                const diff = Math.abs(rawW - candidateW)
                if (diff <= snapDistance && diff < minDiffW) {
                    minDiffW = diff
                    bestW = candidateW
                }
            }
        }

        // Height snapping (Y axis)
        let minDiffH = snapDistance + 1
        const bottomTargets = []
        if (room && room.bottom > 0) {
            bottomTargets.push(room.bottom - root.y)
            bottomTargets.push(room.bottom - gap - root.y)
        }
        for (let i = 0; i < others.length; i++) {
            const o = others[i]
            if (!o || o.w < 2 || o.h < 2) continue
            // 1. Stop just above the neighbor (with gap spacing)
            bottomTargets.push(o.y - gap - root.y)
            // 2. Align bottom edge with the neighbor's bottom edge
            bottomTargets.push(o.y + o.h - root.y)
            // 3. Stop just below the neighbor (with gap spacing)
            bottomTargets.push(o.y + o.h + gap - root.y)
        }

        for (let i = 0; i < bottomTargets.length; i++) {
            const candidateH = Math.round(bottomTargets[i])
            if (candidateH >= root.resizeMinHeight && candidateH <= root.resizeMaxHeight) {
                const diff = Math.abs(rawH - candidateH)
                if (diff <= snapDistance && diff < minDiffH) {
                    minDiffH = diff
                    bestH = candidateH
                }
            }
        }

        return { w: bestW, h: bestH, snappedW: minDiffW <= snapDistance, snappedH: minDiffH <= snapDistance }
    }

    // Slider handling in the iNiR settings sheet (IrisSheetRows)
    function previewValue(key: string, value: var): void {
        const preview = Object.assign({}, root._resizePreviewValues)
        if (key === "freeWidth") {
            const rawW = Number(value)
            const snapped = (root.dragModifiers & Qt.AltModifier) ? { w: rawW, snappedW: false } : root._snapSize(rawW, root.normalHeight)
            preview.freeWidth = snapped.w
            root._isSnappedW = snapped.snappedW
        } else if (key === "freeHeight") {
            const rawH = Number(value)
            const snapped = (root.dragModifiers & Qt.AltModifier) ? { h: rawH, snappedH: false } : root._snapSize(root.normalWidth, rawH)
            preview.freeHeight = snapped.h
            root._isSnappedH = snapped.snappedH
        } else {
            preview[key] = value
        }
        root._resizePreviewValues = preview
        root._previewing = true
        _previewSettleTimer.stop()
    }

    function settlePreview(): void {
        if (root._resizePreviewValues) {
            let changed = false
            if (root._resizePreviewValues.freeWidth !== undefined) {
                const w = Math.round(Number(root._resizePreviewValues.freeWidth))
                if (w > 0 && w !== root._committedWidth) {
                    root._committedWidth = w
                    changed = true
                }
            }
            if (root._resizePreviewValues.freeHeight !== undefined) {
                const h = Math.round(Number(root._resizePreviewValues.freeHeight))
                if (h > 0 && h !== root._committedHeight) {
                    root._committedHeight = h
                    changed = true
                }
            }
            if (changed) {
                root._showSizeFeedback = true
                sizeFeedbackTimer.restart()
            }
        }
        root._isSnappedW = false
        root._isSnappedH = false
        _previewSettleTimer.restart()
    }

    Timer {
        id: _previewSettleTimer
        interval: 180
        onTriggered: {
            root._resizePreviewValues = ({})
            root._previewing = false
            root._isSnappedW = false
            root._isSnappedH = false
        }
    }

    // Drag handling via the corner handle (IrisSizeGrip):
    // Independent pure-pixel adaptation (Width x Height) with magnetic snapping (stop)
    function beginFreeSize(): void {
        root._isResizing = true
        root._isSnappedW = false
        root._isSnappedH = false
        root._resizePreviewValues = {
            freeWidth: root.normalWidth,
            freeHeight: root.normalHeight
        }
    }

    function previewFreeSize(width: real, height: real): void {
        const rawW = Math.max(root.resizeMinWidth, Math.min(root.resizeMaxWidth, Math.round(width / root.scaleFactor)))
        const rawH = Math.max(root.resizeMinHeight, Math.min(root.resizeMaxHeight, Math.round(height / root.scaleFactor)))
        const snapped = (root.dragModifiers & Qt.AltModifier) ? { w: rawW, h: rawH, snappedW: false, snappedH: false } : root._snapSize(rawW, rawH)
        root._isSnappedW = snapped.snappedW
        root._isSnappedH = snapped.snappedH
        root._resizePreviewValues = { freeWidth: snapped.w, freeHeight: snapped.h }
        root._isResizing = true
    }

    function commitFreeSize(): void {
        const preview = root._resizePreviewValues
        let changed = false
        if (preview && preview.freeWidth !== undefined) {
            const w = Math.round(Number(preview.freeWidth))
            if (w > 0 && w !== root._committedWidth) {
                root._committedWidth = w
                changed = true
            }
        }
        if (preview && preview.freeHeight !== undefined) {
            const h = Math.round(Number(preview.freeHeight))
            if (h > 0 && h !== root._committedHeight) {
                root._committedHeight = h
                changed = true
            }
        }
        if (changed) {
            root._showSizeFeedback = true
            sizeFeedbackTimer.restart()
        }

        root._isResizing = false
        root._resizePreviewValues = ({})
        if (!preview || preview.freeWidth === undefined) return
        const values = { freeWidth: root._committedWidth, freeHeight: root._committedHeight }
        root._setOutputValues(values)
    }

    function cancelFreeSize(): void {
        root._isResizing = false
        root._resizePreviewValues = ({})
        root._showSizeFeedback = false
        sizeFeedbackTimer.stop()
    }

    // Real-time previewed dimensions (during the drag OR the settings slider)
    readonly property int previewTargetWidth: {
        if (root._resizePreviewValues && root._resizePreviewValues.freeWidth !== undefined) {
            return Math.max(root.resizeMinWidth, Math.min(root.resizeMaxWidth, Math.round(Number(root._resizePreviewValues.freeWidth))))
        }
        return root.normalWidth
    }
    readonly property int previewTargetHeight: {
        if (root._resizePreviewValues && root._resizePreviewValues.freeHeight !== undefined) {
            return Math.max(root.resizeMinHeight, Math.min(root.resizeMaxHeight, Math.round(Number(root._resizePreviewValues.freeHeight))))
        }
        return root.normalHeight
    }

    // Comfortable expansion targets for the settings
    readonly property int targetExpandedHeight: Math.min(540, Math.max(440, Math.round(root.normalHeight + Math.min(root.spaceBelow, 200))))
    readonly property int targetExpandedWidth: Math.min(740, Math.max(580, Math.round(root.normalWidth + Math.min(root.spaceRight, 260))))

    // Adaptive strategy depending on the environment:
    // 1. If >= 140px free below -> Enlarge the widget in HEIGHT
    // 2. Else if >= 160px free on the right -> Enlarge the widget in WIDTH
    // 3. Else -> Replace the view in place without overflowing the screen
    readonly property string expansionStrategy: "normal"

    readonly property int currentContentWidth: root.normalWidth
    readonly property int currentContentHeight: root.normalHeight

    implicitWidth: Math.round(root.currentContentWidth * scaleFactor)
    implicitHeight: Math.round(root.currentContentHeight * scaleFactor)

    Behavior on implicitWidth {
        enabled: root._geometryReady && !root.isSizingActive && Appearance.animationsEnabled
        NumberAnimation { duration: Appearance.animation.elementMoveFast.duration; easing.type: Easing.OutCubic }
    }
    Behavior on implicitHeight {
        enabled: root._geometryReady && !root.isSizingActive && Appearance.animationsEnabled
        NumberAnimation { duration: Appearance.animation.elementMoveFast.duration; easing.type: Easing.OutCubic }
    }

    resizableAxes: ({ width: "freeWidth", height: "freeHeight" })
    resizeMinWidth: 340
    resizeMinHeight: 240
    resizeMaxWidth: Math.max(1200, Math.round(root.scaledScreenWidth || Screen.width || 1920))
    resizeMaxHeight: Math.max(800, Math.round(root.scaledScreenHeight || Screen.height || 1080))

    // ── Visual Feedback Handling (Brief Preview / Ghost Preview) ──
    property bool _showSizeFeedback: false
    Timer {
        id: sizeFeedbackTimer
        interval: 1200
        repeat: false
        onTriggered: root._showSizeFeedback = false
    }

    onOutputNameChanged: root._syncCommittedSizes()

    onQuickControlsOpenChanged: {
        if (!root.quickControlsOpen) {
            root._syncCommittedSizes()
        }
    }

    Connections {
        target: Config
        function onRevisionChanged(): void {
            if (!root.isSizingActive && !root.quickControlsOpen) {
                root._syncCommittedSizes()
            }
        }
    }

    // ── Game Mode and Power Saver Detection ──
    readonly property bool gameModeActive: (typeof GameMode !== "undefined" && GameMode.active) || Appearance.gameModeMinimal
    readonly property bool saverActive: !root.powerActive
        || (typeof GlobalStates !== "undefined" && GlobalStates.screenLocked)
        || (typeof PowerProfiles !== "undefined" && PowerProfiles.profile === PowerProfile.PowerSaver)
    readonly property bool animationDisabled: root.gameModeActive || root.saverActive || !root.powerActive || !root.motionActive

    needsColText: true
    readonly property color surfaceInk: root.widgetInk

    // Adaptive colors matching the user theme and the active iNiR palette
    readonly property color colAccent: root.widgetAccent || Appearance.colors.colPrimary || "#88c0d0"
    readonly property color colEdge: root.widgetAccent2 || Appearance.colors.colSecondary || Appearance.colors.colTertiary || "#64dbcf"
    readonly property color colThinking: root.widgetAccent3 || Appearance.colors.colTertiary || "#fabd2f"

    // Background of dialogs and overlays matching the iNiR material
    readonly property color overlayBackground: {
        if (Appearance.inirEverywhere && Appearance.inir?.colLayer2) return Appearance.inir.colLayer2
        if (Appearance.colors?.colLayer2) return Appearance.colors.colLayer2
        return ColorUtils.mix(root.widgetPlateColor, root.surfaceInk, root.backdropIsLight ? 0.05 : 0.12)
    }

    // ── Internal reasoning display control (bound directly to copilotService.showReasoningText) ──
    readonly property bool thinkingShown: copilotService.showReasoningText

    readonly property bool rawAlive: copilotService.serverOnline && (copilotService.loadedModelsCount > 0 || copilotService.availableModels.length > 0)
    property bool alive: rawAlive

    // Interactive overlays
    property bool showModelSelector: false
    property bool showSettings: false
    property bool showBackendEditor: false
    property bool showQuickPromptEditor: false

    Timer {
        id: deathDebounceTimer
        interval: 2000
        repeat: false
        onTriggered: {
            if (!root.rawAlive && !copilotService.isGenerating && !copilotService.isExternalGenerating) {
                root.alive = false
            }
        }
    }

    onRawAliveChanged: {
        if (rawAlive) {
            deathDebounceTimer.stop()
            root.alive = true
        } else {
            if (!copilotService.isGenerating && !copilotService.isExternalGenerating) {
                deathDebounceTimer.restart()
            }
        }
    }

    Connections {
        target: copilotService
        function onIsGeneratingChanged() {
            if (!copilotService.isGenerating && !copilotService.isExternalGenerating && !root.rawAlive) {
                deathDebounceTimer.restart()
            }
        }
        function onIsExternalGeneratingChanged() {
            if (!copilotService.isGenerating && !copilotService.isExternalGenerating && !root.rawAlive) {
                deathDebounceTimer.restart()
            }
        }
    }

    // ── AI activity detection (Animation strictly OFF when the AI is idle) ──
    readonly property bool isAiActing: copilotService.isGenerating
        || copilotService.isExternalGenerating
        || copilotService.isReasoning
        || copilotService.isExternalReasoning

    // Temporary preview while adjusting the points in the settings
    property bool isPreviewing: previewAnimTimer.running
    Timer {
        id: previewAnimTimer
        interval: 1800
        repeat: false
    }
    function triggerPreview(): void {
        previewAnimTimer.restart()
    }

    readonly property bool shouldAnimate: (root.isAiActing || root.isPreviewing || root.birthAnimActive || root.deathAnimActive)
        && !root.animationDisabled

    // [C1] State machine: "collapsed" (no model), "frozen" (model loaded, AI idle), "thinking" (reasoning), "generating" (synthesis)
    readonly property string aiState: {
        if (!root.alive) return "collapsed"
        if (copilotService.isReasoning || copilotService.isExternalReasoning) return "thinking"
        if (copilotService.isGenerating || copilotService.isExternalGenerating) return "generating"
        return "frozen"
    }

    // Activity factor with smooth transition (1s to frozen, 0.6s on wake-up)
    property real activityFactor: (root.aiState === "thinking" || root.aiState === "generating") ? 1.0 : 0.0
    Behavior on activityFactor {
        id: activityBehavior
        NumberAnimation {
            duration: (root.aiState === "thinking" || root.aiState === "generating") ? 600 : 1000
            easing.type: Easing.InOutQuad
        }
    }

    // Assembly parameter (0.0 = collapsed central point, 1.0 = full network)
    property real assemble: root.alive ? 1.0 : 0.0
    property real birthPulse: 0.0
    property real birthRings: 0.0
    property bool birthAnimActive: false
    property bool deathAnimActive: false

    ParallelAnimation {
        id: birthAnimation
        running: false
        onStarted: {
            root.birthAnimActive = true
            neuralTimer.running = true
            neuralCanvas.lastTime = 0
        }
        onFinished: {
            root.birthAnimActive = false
            root.birthRings = 0.0
            root.birthPulse = 0.0
            root.assemble = 1.0
            neuralCanvas.requestPaint()
        }

        SequentialAnimation {
            NumberAnimation { target: root; property: "birthPulse"; from: 0.0; to: 1.0; duration: 250; easing.type: Easing.OutQuad }
            NumberAnimation { target: root; property: "birthPulse"; from: 1.0; to: 0.0; duration: 200; easing.type: Easing.InQuad }
        }
        SequentialAnimation {
            NumberAnimation { target: root; property: "birthRings"; from: 0.0; to: 1.0; duration: 1200; easing.type: Easing.OutQuad }
            PropertyAction { target: root; property: "birthRings"; value: 0.0 }
        }
        SequentialAnimation {
            PauseAnimation { duration: 350 }
            NumberAnimation { target: root; property: "assemble"; from: 0.0; to: 1.0; duration: 1450; easing.type: Easing.OutCubic }
        }
    }

    ParallelAnimation {
        id: deathAnimation
        running: false
        onStarted: {
            root.deathAnimActive = true
            neuralTimer.running = true
            neuralCanvas.lastTime = 0
        }
        onFinished: {
            root.deathAnimActive = false
            root.birthRings = 0.0
            root.birthPulse = 0.0
            root.assemble = 0.0
            neuralCanvas.requestPaint()
        }

        NumberAnimation { target: root; property: "assemble"; from: 1.0; to: 0.0; duration: 1300; easing.type: Easing.InOutCubic }
        SequentialAnimation {
            NumberAnimation { target: root; property: "birthRings"; from: 1.0; to: 0.0; duration: 1100; easing.type: Easing.InQuad }
            PropertyAction { target: root; property: "birthRings"; value: 0.0 }
        }
    }

    onAliveChanged: {
        if (alive) {
            deathAnimation.stop()
            root.deathAnimActive = false
            if (root.aiState === "thinking" || root.aiState === "generating") {
                birthAnimation.restart()
            } else {
                root.assemble = 1.0
                neuralCanvas.initNetwork()
            }
        } else {
            birthAnimation.stop()
            root.birthAnimActive = false
            deathAnimation.restart()
        }
    }

    // Wake-up animations (model loading) and end-of-generation animations
    Connections {
        target: copilotService
        function onIsLoadingModelChanged() {
            if (!copilotService.isLoadingModel && copilotService.loadedModelsCount > 0) {
                if (deathAnimation.running) {
                    deathAnimation.stop()
                    root.deathAnimActive = false
                }
                if (!birthAnimation.running) birthAnimation.restart()
            }
        }
        function onIsGeneratingChanged() {
            if (!copilotService.isGenerating && copilotService.lastAnswer.length > 0) {
                neuralCanvas.triggerBurst(neuralCanvas.width / 2, neuralCanvas.height / 2)
            }
        }
    }

    // Token arrival detection to emit pulses in real time
    property int _tokenTickCount: 0
    Connections {
        target: copilotService
        function onReasoningTextChanged() {
            if (!copilotService.isGenerating && !copilotService.isExternalGenerating) return
            root._onTokenReceived(1)
        }
        function onLastAnswerChanged() {
            if (!copilotService.isGenerating && !copilotService.isExternalGenerating) return
            root._onTokenReceived(0)
        }
    }
    function _onTokenReceived(kind): void {
        var tps = (copilotService.tokensPerSecond !== undefined) ? copilotService.tokensPerSecond : 0.0
        var stepN = Math.max(1, Math.round(tps / 25))
        root._tokenTickCount++
        if (root._tokenTickCount >= stepN) {
            root._tokenTickCount = 0
            neuralCanvas.spawnTokenPulse(kind, tps)
        }
    }

    // Automatic synaptic pulses for direct activity in the LM Studio GUI
    Timer {
        id: externalPulseTimer
        interval: 85
        repeat: true
        running: root.visible && !root.animationDisabled && copilotService.isExternalGenerating && !copilotService.isGenerating
        onTriggered: {
            var kind = copilotService.isExternalReasoning ? 1 : 0
            neuralCanvas.spawnTokenPulse(kind, 22)
        }
    }

    readonly property real effectiveCornerRadius: root.cornerRadiusOverride >= 0 ? root.cornerRadiusOverride : root.widgetCardRadius

    // iNiR MATERIAL SURFACE (Island Plate / Glass / Acrylic / Solid & Wallpaper)
    WidgetSurface {
        id: desktopWidgetSurface
        widget: root
        anchors.fill: parent
        z: -2
        surfaceRadius: root.effectiveCornerRadius
        shown: !root.familyFaced && root.showBackground && (root.backgroundOpacity > 0 || root.borderWidth > 0 || root.effectiveBlur)
    }




    // HIGH-PERFORMANCE FLUID SYNAPTIC LAYER (NEURAL NETWORK CANVAS)
    Item {
        id: neuralLayer
        anchors.fill: parent
        z: 0

        // The animation is strictly OFF (opacity 0, invisible) when the AI is idle or when the settings are open
        opacity: (root.aiState === "thinking" || root.aiState === "generating" || activityBehavior.running || root.isPreviewing || root.birthAnimActive || root.deathAnimActive) ? 1.0 : 0.0
        visible: copilotService.showNeuralViz && !root.isSettingsActive && opacity > 0.001
        Behavior on opacity {
            NumberAnimation { duration: 450; easing.type: Easing.InOutQuad }
        }

        Canvas {
            id: neuralCanvas
            anchors.fill: parent
            renderStrategy: Canvas.Threaded

            // ---------- Network state ----------
            property var nodes: []
            property var pulses: []
            property var edges: []
            property int nodeCount: Math.max(12, Math.min(256, Math.round(Number(root._readConfigKey("nodeCount") ?? 36))))
            onNodeCountChanged: if (width > 0 && height > 0) initNetwork()
            property int maxPulses: 48
            property real maxDistance: Math.max(36.0, 115.0 * Math.sqrt(28.0 / Math.max(12, nodeCount))) * root.scaleFactor
            property double lastTime: 0
            property real lastW: 0
            property real lastH: 0

            function rgbPrefix(c) {
                return "rgba(" + Math.round(c.r * 255) + "," + Math.round(c.g * 255) + "," + Math.round(c.b * 255) + ","
            }

            function initNetwork() {
                var w = width
                var h = height
                if (w <= 0 || h <= 0) return

                var cx = w / 2
                var cy = h / 2
                var maxD = Math.sqrt(cx * cx + cy * cy)

                var list = []
                var count = Math.max(12, Math.min(256, nodeCount))
                for (var i = 0; i < count; i++) {
                    var angle = Math.random() * Math.PI * 2
                    var speed = 0.18 + Math.random() * 0.38
                    var isHub = (i % 6 === 0)
                    var hx = 8 + Math.random() * (w - 16)
                    var hy = 8 + Math.random() * (h - 16)
                    var dc = Math.sqrt((hx - cx) * (hx - cx) + (hy - cy) * (hy - cy))
                    list.push({
                        homeX: hx,
                        homeY: hy,
                        x: hx,
                        y: hy,
                        distNorm: Math.min(1.0, dc / maxD),
                        vx: Math.cos(angle) * speed,
                        vy: Math.sin(angle) * speed,
                        radius: isHub ? 3.2 : (1.6 + Math.random() * 1.4),
                        phase: Math.random() * Math.PI * 2,
                        flash: 0.0,
                        isHub: isHub
                    })
                }
                nodes = list
                pulses = []
                lastW = w
                lastH = h
                rebuildEdges()
            }

            function syncSize() {
                if (width <= 0 || height <= 0) return
                if (nodes.length === 0 || lastW <= 0 || lastH <= 0) {
                    initNetwork()
                    return
                }
                var sx = width / lastW
                var sy = height / lastH
                for (var i = 0; i < nodes.length; i++) {
                    nodes[i].x *= sx
                    nodes[i].y *= sy
                    nodes[i].homeX *= sx
                    nodes[i].homeY *= sy
                }
                lastW = width
                lastH = height
            }

            onWidthChanged: syncSize()
            onHeightChanged: syncSize()
            Component.onCompleted: syncSize()

            function rebuildEdges() {
                var list = []
                var md2 = maxDistance * maxDistance
                var n = nodes.length
                for (var i = 0; i < n; i++) {
                    var a = nodes[i]
                    for (var j = i + 1; j < n; j++) {
                        var b = nodes[j]
                        var dx = a.x - b.x
                        var dy = a.y - b.y
                        var d2 = dx * dx + dy * dy
                        if (d2 < md2) list.push(i, j, Math.sqrt(d2))
                    }
                }
                edges = list
            }

            function neighborsOf(node, exclude) {
                var out = []
                for (var e = 0; e < edges.length; e += 3) {
                    var a = edges[e]
                    var b = edges[e + 1]
                    if (a === node && b !== exclude) out.push(b)
                    else if (b === node && a !== exclude) out.push(a)
                }
                return out
            }

            function addPulse(src, dst, gen, speed, kind, burst) {
                if (pulses.length >= maxPulses) return
                pulses.push({ src: src, dst: dst, progress: 0.0, speed: speed, gen: gen, kind: kind, burst: burst })
            }

            function spawnTokenPulse(kind, tps) {
                if (edges.length === 0 || pulses.length >= maxPulses) return
                var e = Math.floor(Math.random() * (edges.length / 3)) * 3
                var a = edges[e]
                var b = edges[e + 1]
                if (Math.random() < 0.5) { var tmp = a; a = b; b = tmp }

                var base = (kind === 1) ? (0.028 + Math.random() * 0.020) : (0.018 + Math.random() * 0.014)
                var tpsClamped = Math.min(1.0, Math.max(0.0, Math.log2(1 + tps) / Math.log2(101)))
                var speed = base * (0.6 + 1.4 * tpsClamped)

                addPulse(a, b, 0, speed, kind, false)
                if (nodes[a]) nodes[a].flash = Math.min(1.0, nodes[a].flash + 0.4)
            }

            function triggerBurst(cx, cy) {
                if (nodes.length === 0) return
                root.triggerPreview()

                var dists = []
                var order = []
                for (var i = 0; i < nodes.length; i++) {
                    var dx = nodes[i].x - cx
                    var dy = nodes[i].y - cy
                    dists.push(dx * dx + dy * dy)
                    order.push(i)
                }
                order.sort(function(a, b) { return dists[a] - dists[b] })

                for (var k = 0; k < Math.min(3, order.length); k++) {
                    var from = order[k]
                    nodes[from].flash = 1.0
                    var nb = neighborsOf(from, -1)
                    for (var m = 0; m < nb.length; m++) {
                        if (Math.random() < 0.7)
                            addPulse(from, nb[m], 0, 0.045 + Math.random() * 0.04, 0, true)
                    }
                }
                requestPaint()
            }

            function step() {
                var now = Date.now()
                var dt = lastTime > 0 ? (now - lastTime) / 16.667 : 1.0
                lastTime = now
                if (dt > 3.0) dt = 3.0
                updatePhysics(dt)
            }

            function updatePhysics(dt) {
                var w = width
                var h = height
                if (w <= 0 || h <= 0 || nodes.length === 0) return

                var isThinking = (root.aiState === "thinking")
                var isResponding = (root.aiState === "generating")
                var isConnecting = copilotService.isGenerating && !isThinking && copilotService.lastAnswer.length === 0 && copilotService.reasoningText.length === 0

                var speedMult = isThinking ? 1.6 : (isResponding ? 0.35 : (isConnecting ? 0.15 : 0.0))
                speedMult *= root.activityFactor

                var friction = Math.pow(0.985, dt)
                var flashDecay = Math.pow(0.90, dt)
                var pad = 8

                for (var i = 0; i < nodes.length; i++) {
                    var n = nodes[i]
                    n.phase += (isConnecting ? 0.03 : (0.04 * Math.max(0.2, speedMult))) * dt
                    if (n.flash > 0.01) n.flash *= flashDecay
                    else n.flash = 0.0

                    if (speedMult > 0.001) {
                        n.x += n.vx * speedMult * dt
                        n.y += n.vy * speedMult * dt

                        n.vx *= friction
                        n.vy *= friction
                        if (Math.abs(n.vx) < 0.10) n.vx += (Math.random() - 0.5) * 0.07
                        if (Math.abs(n.vy) < 0.10) n.vy += (Math.random() - 0.5) * 0.07

                        if (n.x < pad) { n.x = pad; n.vx = Math.abs(n.vx) * 0.9 }
                        else if (n.x > w - pad) { n.x = w - pad; n.vx = -Math.abs(n.vx) * 0.9 }
                        if (n.y < pad) { n.y = pad; n.vy = Math.abs(n.vy) * 0.9 }
                        else if (n.y > h - pad) { n.y = h - pad; n.vy = -Math.abs(n.vy) * 0.9 }
                    }
                }

                rebuildEdges()

                for (var p = pulses.length - 1; p >= 0; p--) {
                    var pulse = pulses[p]
                    pulse.progress += pulse.speed * dt
                    if (pulse.progress < 1.0) continue

                    var target = nodes[pulse.dst]
                    if (target) {
                        target.flash = Math.min(1.0, target.flash + (isThinking ? 0.7 : 0.35))

                        var chainBase = pulse.burst ? 0.60 : (isThinking ? 0.45 : (isResponding ? 0.20 : 0.05))
                        var chain = chainBase * Math.pow(0.55, pulse.gen)
                        if (pulse.gen < 3 && Math.random() < chain) {
                            var cands = neighborsOf(pulse.dst, pulse.src)
                            if (cands.length > 0) {
                                var next = cands[Math.floor(Math.random() * cands.length)]
                                addPulse(pulse.dst, next, pulse.gen + 1, pulse.speed, pulse.kind, pulse.burst)
                            }
                        }
                    }
                    pulses.splice(p, 1)
                }
            }

            onPaint: {
                var w = width
                var h = height
                if (w <= 0 || h <= 0 || nodes.length === 0) return

                var ctx = getContext("2d")
                ctx.clearRect(0, 0, w, h)

                ctx.save()
                ctx.beginPath()
                ctx.roundedRect(0, 0, w, h, root.effectiveCornerRadius, root.effectiveCornerRadius)
                ctx.clip()

                var isThinking = (root.aiState === "thinking")
                var isResponding = (root.aiState === "generating")

                var accP = rgbPrefix(root.colAccent)
                var thinkP = rgbPrefix(root.colThinking)
                var inkP = rgbPrefix(root.surfaceInk)
                var nodeP = isThinking ? thinkP : accP
                var edgeP = isThinking ? thinkP : rgbPrefix(root.colEdge)

                var cx = w / 2
                var cy = h / 2

                if (root.assemble <= 0.001) {
                    ctx.fillStyle = nodeP + "0.45)"
                    ctx.beginPath()
                    ctx.arc(cx, cy, 3.5, 0, Math.PI * 2)
                    ctx.fill()
                    ctx.restore()
                    return
                }

                if ((root.birthAnimActive || root.deathAnimActive) && root.birthRings > 0.001) {
                    var maxRingR = Math.min(w, h) * 0.45
                    for (var ring = 1; ring <= 3; ring++) {
                        var ringProg = (root.birthRings * 1.25 - ring * 0.20)
                        if (ringProg > 0.0 && ringProg <= 1.0) {
                            var rRadius = maxRingR * ringProg
                            var rAlpha = Math.sin(ringProg * Math.PI) * 0.35
                            ctx.strokeStyle = nodeP + rAlpha.toFixed(2) + ")"
                            ctx.lineWidth = 1.4
                            ctx.beginPath()
                            ctx.arc(cx, cy, rRadius, 0, Math.PI * 2)
                            ctx.stroke()
                        }
                    }
                }

                if (root.birthAnimActive && root.birthPulse > 0.001) {
                    var centralR = 3.5 + root.birthPulse * 6.5
                    ctx.fillStyle = nodeP + (0.45 + root.birthPulse * 0.5).toFixed(2) + ")"
                    ctx.beginPath()
                    ctx.arc(cx, cy, centralR, 0, Math.PI * 2)
                    ctx.fill()
                }

                var renderPos = []
                var assembleVal = root.assemble
                for (var ri = 0; ri < nodes.length; ri++) {
                    var rn = nodes[ri]
                    if (assembleVal >= 0.999) {
                        renderPos.push(rn.x, rn.y)
                    } else {
                        var dDelay = rn.distNorm * 0.35
                        var prog = Math.max(0.0, Math.min(1.0, (assembleVal - dDelay) / (1.0 - dDelay)))
                        renderPos.push(cx + (rn.x - cx) * prog, cy + (rn.y - cy) * prog)
                    }
                }

                var buckets = [[], [], [], [], []]
                var hot = []
                var alphaScale = (isThinking ? 0.48 : 0.22) * assembleVal
                for (var e = 0; e < edges.length; e += 3) {
                    var eai = edges[e]
                    var ebi = edges[e + 1]
                    var ea = nodes[eai]
                    var eb = nodes[ebi]
                    if (!ea || !eb) continue
                    var f = Math.max(ea.flash, eb.flash)
                    if (f > 0.1) {
                        hot.push(e)
                        continue
                    }
                    var al = (1 - edges[e + 2] / maxDistance) * alphaScale
                    buckets[Math.min(4, Math.floor(al / 0.1))].push(e)
                }

                ctx.lineWidth = isThinking ? 1.0 : 0.8
                for (var bi = 0; bi < buckets.length; bi++) {
                    var bucket = buckets[bi]
                    if (bucket.length === 0) continue
                    ctx.strokeStyle = edgeP + ((bi + 0.5) * 0.1).toFixed(2) + ")"
                    ctx.beginPath()
                    for (var q = 0; q < bucket.length; q++) {
                        var be = bucket[q]
                        var ai = edges[be] * 2
                        var bi_idx = edges[be + 1] * 2
                        ctx.moveTo(renderPos[ai], renderPos[ai + 1])
                        ctx.lineTo(renderPos[bi_idx], renderPos[bi_idx + 1])
                    }
                    ctx.stroke()
                }

                for (var hI = 0; hI < hot.length; hI++) {
                    var he = hot[hI]
                    var hai = edges[he] * 2
                    var hbi = edges[he + 1] * 2
                    var ha = nodes[edges[he]]
                    var hb = nodes[edges[he + 1]]
                    var inten = 1 - edges[he + 2] / maxDistance
                    var hAlpha = Math.min(0.9, inten * alphaScale + Math.max(ha.flash, hb.flash) * 0.4)
                    ctx.strokeStyle = edgeP + hAlpha.toFixed(2) + ")"
                    ctx.lineWidth = (isThinking ? 1.0 : 0.8) + (ha.flash + hb.flash) * 0.5
                    ctx.beginPath()
                    ctx.moveTo(renderPos[hai], renderPos[hai + 1])
                    ctx.lineTo(renderPos[hbi], renderPos[hbi + 1])
                    ctx.stroke()
                }

                if (assembleVal > 0.3) {
                    for (var p = 0; p < pulses.length; p++) {
                        var pulse = pulses[p]
                        var sai = pulse.src * 2
                        var tai = pulse.dst * 2
                        var sx = renderPos[sai]
                        var sy = renderPos[sai + 1]
                        var tx = renderPos[tai]
                        var ty = renderPos[tai + 1]
                        if (sx === undefined || tx === undefined) continue

                        var px = sx + (tx - sx) * pulse.progress
                        var py = sy + (ty - sy) * pulse.progress
                        var sparkP = pulse.kind === 1 ? thinkP : inkP

                        var tailProg = Math.max(0.0, pulse.progress - (isThinking ? 0.12 : 0.08))
                        ctx.strokeStyle = sparkP + (isThinking ? "0.75)" : "0.45)")
                        ctx.lineWidth = isThinking ? 2.0 : 1.2
                        ctx.beginPath()
                        ctx.moveTo(sx + (tx - sx) * tailProg, sy + (ty - sy) * tailProg)
                        ctx.lineTo(px, py)
                        ctx.stroke()

                        ctx.fillStyle = sparkP + "0.95)"
                        ctx.beginPath()
                        ctx.arc(px, py, isThinking ? 2.5 : 2.0, 0, Math.PI * 2)
                        ctx.fill()
                    }
                }

                for (var k = 0; k < nodes.length; k++) {
                    var n = nodes[k]
                    var k2 = k * 2
                    var nx = renderPos[k2]
                    var ny = renderPos[k2 + 1]
                    var wave = Math.sin(n.phase)
                    var nAlpha = Math.min(1.0, (0.50 + wave * 0.35 + n.flash * 0.5) * assembleVal)
                    var r = (n.radius + (isResponding ? wave * 0.9 : 0) + n.flash * 1.5) * Math.min(1.0, assembleVal * 1.2)

                    if (n.isHub || n.flash > 0.2 || isThinking) {
                        ctx.fillStyle = nodeP + (0.15 + n.flash * 0.35).toFixed(2) + ")"
                        ctx.beginPath()
                        ctx.arc(nx, ny, r * (1.8 + n.flash * 1.2), 0, Math.PI * 2)
                        ctx.fill()
                    }

                    ctx.fillStyle = n.flash > 0.3 ? (inkP + "1)") : (nodeP + nAlpha.toFixed(2) + ")")
                    ctx.beginPath()
                    ctx.arc(nx, ny, Math.max(1.2, r), 0, Math.PI * 2)
                    ctx.fill()
                }

                ctx.restore()
            }
        }

        // Cadence active ONLY during activity or transitions (0 CPU when frozen or collapsed)
        Timer {
            id: neuralTimer
            interval: (root.aiState === "thinking") ? 16 : (root.aiState === "generating" ? 20 : 40)
            running: root.visible && !root.animationDisabled && copilotService.showNeuralViz && (
                root.aiState === "thinking" ||
                root.aiState === "generating" ||
                activityBehavior.running ||
                root.birthAnimActive ||
                root.deathAnimActive ||
                root.isPreviewing
            )
            repeat: true
            onRunningChanged: if (running) neuralCanvas.lastTime = 0
            onTriggered: {
                neuralCanvas.step()
                neuralCanvas.requestPaint()
            }
        }
    }

    // MAIN INTERFACE LAYOUT
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: Math.round(12 * root.scaleFactor)
        spacing: Math.round(6 * root.scaleFactor)

        // 1. Top Bar: Status, Active Backend, Model & Buttons
        RowLayout {
            Layout.fillWidth: true
            spacing: Math.round(8 * root.scaleFactor)

            // Status Core & Active Model
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.round(30 * root.scaleFactor)
                radius: Math.round(6 * root.scaleFactor)
                color: ColorUtils.applyAlpha(root.surfaceInk, modelHeaderHover.hovered ? 0.12 : 0.06)
                border.width: 1
                border.color: ColorUtils.applyAlpha(root.surfaceInk, 0.15)

                HoverHandler { id: modelHeaderHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    gesturePolicy: TapHandler.WithinBounds
                    onTapped: {
                        root.showSettings = false
                        root.showBackendEditor = false
                        root.showQuickPromptEditor = false
                        root.showModelSelector = !root.showModelSelector
                    }
                }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(8 * root.scaleFactor)
                    anchors.rightMargin: Math.round(8 * root.scaleFactor)
                    spacing: Math.round(6 * root.scaleFactor)

                    Rectangle {
                        implicitWidth: Math.round(8 * root.scaleFactor)
                        implicitHeight: implicitWidth
                        radius: width / 2
                        color: copilotService.serverOnline ? Appearance.colors.colSuccess : (Appearance.colors.colError)
                    }

                    StyledText {
                        Layout.fillWidth: true
                        text: {
                            if (!copilotService.serverOnline) {
                                const bName = copilotService.activeBackend ? copilotService.activeBackend.name : Translation.tr("No backend")
                                return Translation.tr("%1 (Offline)").arg(bName)
                            }
                            if (copilotService.currentModel) {
                                return copilotService.formatModelName(copilotService.currentModel)
                            }
                            const bName = copilotService.activeBackend ? copilotService.activeBackend.name : Translation.tr("No backend")
                            return Translation.tr("%1 (Ready)").arg(bName)
                        }
                        font.weight: Font.DemiBold
                        font.pixelSize: Math.round(Appearance.font.pixelSize.smaller * 0.95 * root.scaleFactor)
                        color: root.surfaceInk
                        elide: Text.ElideRight
                    }

                    // Model origin badge (shown IF several APIs)
                    Rectangle {
                        visible: copilotService.enabledBackendsCount > 1
                        radius: 4
                        color: ColorUtils.applyAlpha(root.colAccent, 0.16)
                        border.width: 1
                        border.color: ColorUtils.applyAlpha(root.colAccent, 0.35)
                        implicitHeight: 18
                        implicitWidth: apiOriginBadgeRow.implicitWidth + 8
                        RowLayout {
                            id: apiOriginBadgeRow
                            anchors.centerIn: parent
                            spacing: 3
                            MaterialSymbol {
                                text: copilotService.activeBackendType === "ollama" ? "terminal" : "dns"
                                iconSize: 10
                                color: root.colAccent
                            }
                            StyledText {
                                text: (copilotService.activeBackend ? copilotService.activeBackend.name : "API") + " · " + (copilotService.activeBackendType || "lmstudio")
                                font.pixelSize: 8
                                font.weight: Font.DemiBold
                                color: root.colAccent
                                elide: Text.ElideRight
                            }
                        }
                    }

                    MaterialSymbol {
                        text: root.showModelSelector ? "expand_less" : "expand_more"
                        iconSize: Math.round(16 * root.scaleFactor)
                        color: root.surfaceInk
                    }
                }
            }

            // AI Reasoning Toggle Button (make the AI reason OR NOT)
            Rectangle {
                id: reasonBtn
                implicitWidth: Math.round(28 * root.scaleFactor)
                implicitHeight: Math.round(28 * root.scaleFactor)
                radius: Math.round(6 * root.scaleFactor)
                readonly property bool isSupported: copilotService.modelSupportsReasoning
                readonly property bool isActive: isSupported && copilotService.reasoningActive

                color: isActive
                    ? ColorUtils.applyAlpha(root.colThinking, 0.25)
                    : ColorUtils.applyAlpha(root.surfaceInk, isSupported && reasonHov.hovered ? 0.18 : (isSupported ? 0.06 : 0.04))
                border.width: 1
                border.color: isActive
                    ? root.colThinking
                    : ColorUtils.applyAlpha(root.surfaceInk, isSupported ? 0.12 : 0.08)

                Item {
                    anchors.centerIn: parent
                    width: Math.round(16 * root.scaleFactor)
                    height: Math.round(16 * root.scaleFactor)

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "psychology"
                        iconSize: Math.round(15 * root.scaleFactor)
                        color: reasonBtn.isActive
                            ? root.colThinking
                            : ColorUtils.applyAlpha(root.surfaceInk, reasonBtn.isSupported ? 0.50 : 0.25)
                    }

                    // Diagonal strike-through line if the model does not support reasoning
                    Rectangle {
                        anchors.centerIn: parent
                        width: Math.round(1.5 * root.scaleFactor)
                        height: Math.round(17 * root.scaleFactor)
                        rotation: 45
                        color: ColorUtils.applyAlpha(root.surfaceInk, 0.40)
                        visible: !reasonBtn.isSupported
                        antialiasing: true
                    }
                }

                HoverHandler {
                    id: reasonHov
                    cursorShape: reasonBtn.isSupported ? Qt.PointingHandCursor : Qt.ArrowCursor
                }

                TapHandler {
                    gesturePolicy: TapHandler.WithinBounds
                    enabled: reasonBtn.isSupported
                    onTapped: copilotService.reasoningActive = !copilotService.reasoningActive
                }
            }

            // Backend Management Button
            Rectangle {
                implicitWidth: Math.round(28 * root.scaleFactor)
                implicitHeight: Math.round(28 * root.scaleFactor)
                radius: Math.round(6 * root.scaleFactor)
                color: ColorUtils.applyAlpha(root.showBackendEditor ? root.colAccent : root.surfaceInk, root.showBackendEditor ? 0.25 : (beHover.hovered ? 0.18 : 0.06))
                border.width: 1
                border.color: root.showBackendEditor ? root.colAccent : ColorUtils.applyAlpha(root.surfaceInk, 0.12)

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "dns"
                    iconSize: Math.round(15 * root.scaleFactor)
                    color: root.showBackendEditor ? root.colAccent : root.surfaceInk
                }
                HoverHandler { id: beHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    gesturePolicy: TapHandler.WithinBounds
                    onTapped: {
                        root.showModelSelector = false
                        root.showSettings = false
                        root.showQuickPromptEditor = false
                        root.showBackendEditor = !root.showBackendEditor
                    }
                }
            }

            // Global Settings Button
            Rectangle {
                implicitWidth: Math.round(28 * root.scaleFactor)
                implicitHeight: Math.round(28 * root.scaleFactor)
                radius: Math.round(6 * root.scaleFactor)
                color: ColorUtils.applyAlpha(root.showSettings ? root.colAccent : root.surfaceInk, root.showSettings ? 0.25 : (stHover.hovered ? 0.18 : 0.06))
                border.width: 1
                border.color: root.showSettings ? root.colAccent : ColorUtils.applyAlpha(root.surfaceInk, 0.12)

                MaterialSymbol {
                    anchors.centerIn: parent
                    text: "settings"
                    iconSize: Math.round(15 * root.scaleFactor)
                    color: root.showSettings ? root.colAccent : root.surfaceInk
                }
                HoverHandler { id: stHover; cursorShape: Qt.PointingHandCursor }
                TapHandler {
                    gesturePolicy: TapHandler.WithinBounds
                    onTapped: {
                        root.showModelSelector = false
                        root.showBackendEditor = false
                        root.showQuickPromptEditor = false
                        root.showSettings = !root.showSettings
                    }
                }
            }
        }

        // Permanent Turbo Mode warning banner
        Rectangle {
            id: turboWarningBanner
            Layout.fillWidth: true
            visible: copilotService.commandMode === "turbo"
            radius: Math.round(4 * root.scaleFactor)
            color: ColorUtils.applyAlpha(Appearance.colors.colWarning, 0.15)
            border.width: 1
            border.color: Appearance.colors.colWarning
            implicitHeight: turboBannerRow.implicitHeight + Math.round(8 * root.scaleFactor)

            RowLayout {
                id: turboBannerRow
                anchors.fill: parent
                anchors.leftMargin: Math.round(8 * root.scaleFactor)
                anchors.rightMargin: Math.round(8 * root.scaleFactor)
                spacing: Math.round(6 * root.scaleFactor)

                MaterialSymbol {
                    text: "bolt"
                    iconSize: 13
                    color: Appearance.colors.colWarning
                }

                StyledText {
                    Layout.fillWidth: true
                    text: Translation.tr("In Turbo mode, only whitelisted read commands execute without confirmation. Privilege elevation (sudo, doas, pkexec, su…) and all other commands require confirmation.")
                    font.pixelSize: Math.max(8, Math.round(9 * root.scaleFactor))
                    font.weight: Font.DemiBold
                    wrapMode: Text.WordWrap
                    color: Appearance.colors.colWarning
                }
            }
        }

        // 2. Central Area for the Animation + Answer Bubble + Overlays
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            StyledText {
                anchors.centerIn: parent
                visible: !copilotService.isGenerating && copilotService.lastAnswer.length === 0 && root.aiState !== "collapsed" && !root.showModelSelector && !root.showSettings && !root.showBackendEditor && !root.showQuickPromptEditor
                text: Translation.tr("Type your prompt below")
                color: ColorUtils.applyAlpha(root.surfaceInk, 0.32)
                font.pixelSize: Math.round(Appearance.font.pixelSize.smaller * 0.88 * root.scaleFactor)
            }

            // BACKEND MANAGEMENT OVERLAY
            BackendEditor {
                id: backendEditorView
                copilotService: root.copilotService
                anchors.fill: parent
                visible: root.showBackendEditor
                scaleFactor: root.scaleFactor
                surfaceInk: root.surfaceInk
                colAccent: root.colAccent
                overlayBackground: ColorUtils.applyAlpha(root.overlayBackground, 0.95)
                z: 70
                onClosed: root.showBackendEditor = false
            }

            // QUICK PROMPT MANAGEMENT OVERLAY
            QuickPromptEditor {
                id: quickPromptEditorView
                copilotService: root.copilotService
                anchors.fill: parent
                visible: root.showQuickPromptEditor
                scaleFactor: root.scaleFactor
                surfaceInk: root.surfaceInk
                colAccent: root.colAccent
                overlayBackground: ColorUtils.applyAlpha(root.overlayBackground, 0.95)
                z: 70
                onClosed: root.showQuickPromptEditor = false
            }

            // GLOBAL SETTINGS OVERLAY
            Rectangle {
                id: settingsOverlay
                anchors.fill: parent
                visible: root.showSettings
                radius: Math.round(8 * root.scaleFactor)
                color: ColorUtils.applyAlpha(root.overlayBackground, 0.25)
                border.width: 1
                border.color: ColorUtils.applyAlpha(root.colAccent, 0.45)
                z: 60
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(10 * root.scaleFactor)
                    anchors.rightMargin: anchors.leftMargin
                    anchors.topMargin: Math.round(10 * root.scaleFactor)
                    anchors.bottomMargin: Math.round(10 * root.scaleFactor)
                    spacing: Math.round(8 * root.scaleFactor)

                    // Settings header with environment adaptation badge
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        MaterialSymbol { text: "settings"; iconSize: 16; color: root.colAccent }
                        StyledText {
                            text: Translation.tr("AI Copilot Settings")
                            font.weight: Font.Bold
                            font.pixelSize: Math.round(Appearance.font.pixelSize.smaller * 0.95 * root.scaleFactor)
                            color: root.surfaceInk
                        }

                        // Badge showing the iNiR environment adaptation strategy
                        Rectangle {
                            radius: 4
                            color: ColorUtils.applyAlpha(root.colAccent, 0.15)
                            border.width: 1
                            border.color: ColorUtils.applyAlpha(root.colAccent, 0.3)
                            implicitHeight: 18
                            implicitWidth: envTagRow.implicitWidth + 8
                            RowLayout {
                                id: envTagRow
                                anchors.centerIn: parent
                                spacing: 3
                                MaterialSymbol {
                                    text: "swap_horiz"
                                    iconSize: 11
                                    color: root.colAccent
                                }
                                StyledText {
                                    text: Translation.tr("Replacement (restricted space)")
                                    font.pixelSize: 8
                                    font.weight: Font.DemiBold
                                    color: root.colAccent
                                }
                            }
                        }

                        Item { Layout.fillWidth: true }
                        Rectangle {
                            implicitWidth: 22
                            implicitHeight: 22
                            radius: 4
                            color: ColorUtils.applyAlpha(root.surfaceInk, closeStHov.hovered ? 0.22 : 0.1)
                            MaterialSymbol { anchors.centerIn: parent; text: "close"; iconSize: 13; color: root.surfaceInk }
                            HoverHandler { id: closeStHov; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                gesturePolicy: TapHandler.WithinBounds
                                onTapped: root.showSettings = false
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: ColorUtils.applyAlpha(root.surfaceInk, 0.12) }

                    // Scrollable content
                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: settingsScrollCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; implicitWidth: 4 }

                        ColumnLayout {
                            id: settingsScrollCol
                            width: parent.width
                            spacing: Math.round(8 * root.scaleFactor)

                            // CATEGORY 1: MODEL & REASONING
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: modelSettingsCol.implicitHeight + Math.round(16 * root.scaleFactor)
                                radius: 6
                                color: ColorUtils.applyAlpha(root.surfaceInk, 0.06)
                                border.width: 1
                                border.color: ColorUtils.applyAlpha(root.surfaceInk, 0.15)

                                ColumnLayout {
                                    id: modelSettingsCol
                                    anchors.fill: parent
                                    anchors.margins: Math.round(8 * root.scaleFactor)
                                    spacing: Math.round(6 * root.scaleFactor)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        MaterialSymbol {
                                            text: "psychology"
                                            iconSize: 15
                                            color: copilotService.modelSupportsReasoning ? root.colThinking : ColorUtils.applyAlpha(root.surfaceInk, 0.4)
                                        }
                                        StyledText {
                                            text: Translation.tr("Model & Reasoning")
                                            font.weight: Font.DemiBold
                                            font.pixelSize: 11
                                            color: root.surfaceInk
                                        }
                                        Item { Layout.fillWidth: true }
                                        Rectangle {
                                            radius: 4
                                            color: copilotService.modelSupportsReasoning
                                                ? (copilotService.reasoningActive ? ColorUtils.applyAlpha(root.colThinking, 0.22) : ColorUtils.applyAlpha(root.surfaceInk, 0.08))
                                                : ColorUtils.applyAlpha(root.surfaceInk, 0.06)
                                            border.width: 1
                                            border.color: copilotService.modelSupportsReasoning
                                                 ? (copilotService.reasoningActive ? root.colThinking : ColorUtils.applyAlpha(root.surfaceInk, 0.20))
                                                 : ColorUtils.applyAlpha(root.surfaceInk, 0.12)
                                            implicitHeight: 20
                                            implicitWidth: reasonBadgeTxt.implicitWidth + 12
                                            StyledText {
                                                id: reasonBadgeTxt
                                                anchors.centerIn: parent
                                                text: !copilotService.modelSupportsReasoning
                                                    ? Translation.tr("NOT SUPPORTED")
                                                    : (copilotService.reasoningActive ? Translation.tr("ACTIVE") : Translation.tr("INACTIVE"))
                                                font.pixelSize: 9
                                                font.weight: Font.Bold
                                                color: copilotService.modelSupportsReasoning
                                                    ? (copilotService.reasoningActive ? root.colThinking : root.surfaceInk)
                                                    : ColorUtils.applyAlpha(root.surfaceInk, 0.5)
                                            }
                                        }
                                    }

                                    // AI Reasoning Toggle (make the AI reason OR NOT)
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        MaterialSymbol {
                                            text: "bolt"
                                            iconSize: 15
                                            color: (copilotService.modelSupportsReasoning && copilotService.reasoningActive) ? root.colThinking : ColorUtils.applyAlpha(root.surfaceInk, 0.4)
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            StyledText {
                                                text: Translation.tr("Enable model reasoning (<think>)")
                                                font.weight: Font.DemiBold
                                                font.pixelSize: 10
                                                color: root.surfaceInk
                                            }
                                            StyledText {
                                                text: !copilotService.modelSupportsReasoning
                                                    ? Translation.tr("Reasoning is not supported by the selected model")
                                                    : Translation.tr("Instructs model to reason step-by-step before answering")
                                                font.pixelSize: 9
                                                color: ColorUtils.applyAlpha(root.surfaceInk, 0.6)
                                            }
                                        }
                                        Switch {
                                            checked: copilotService.modelSupportsReasoning && copilotService.reasoningActive
                                            enabled: copilotService.modelSupportsReasoning
                                            onToggled: copilotService.reasoningActive = checked
                                        }
                                    }

                                    // Show reasoning text toggle
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        MaterialSymbol {
                                            text: "visibility"
                                            iconSize: 15
                                            color: copilotService.showReasoningText ? root.colThinking : ColorUtils.applyAlpha(root.surfaceInk, 0.4)
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            StyledText {
                                                text: Translation.tr("Show reasoning text")
                                                font.weight: Font.DemiBold
                                                font.pixelSize: 10
                                                color: root.surfaceInk
                                            }
                                            StyledText {
                                                text: Translation.tr("Display the model's thought process above the answer")
                                                font.pixelSize: 9
                                                color: ColorUtils.applyAlpha(root.surfaceInk, 0.6)
                                            }
                                        }
                                        Switch {
                                            checked: copilotService.showReasoningText
                                            onToggled: copilotService.showReasoningText = checked
                                        }
                                    }

                                    // Show neural animation toggle
                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 8
                                        MaterialSymbol {
                                            text: "hub"
                                            iconSize: 15
                                            color: copilotService.showNeuralViz ? root.colAccent : ColorUtils.applyAlpha(root.surfaceInk, 0.4)
                                        }
                                        ColumnLayout {
                                            Layout.fillWidth: true
                                            spacing: 1
                                            StyledText {
                                                text: Translation.tr("Show neural animation")
                                                font.weight: Font.DemiBold
                                                font.pixelSize: 10
                                                color: root.surfaceInk
                                            }
                                            StyledText {
                                                text: Translation.tr("Display the live synaptic network canvas during activity")
                                                font.pixelSize: 9
                                                color: ColorUtils.applyAlpha(root.surfaceInk, 0.6)
                                            }
                                        }
                                        Switch {
                                            checked: copilotService.showNeuralViz
                                            onToggled: copilotService.showNeuralViz = checked
                                        }
                                    }
                                }
                            }

                            // 2. Button to the Backend Editor
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: Math.round(34 * root.scaleFactor)
                                radius: 6
                                color: ColorUtils.applyAlpha(root.surfaceInk, beCardHov.hovered ? 0.12 : 0.06)
                                border.width: 1
                                border.color: beCardHov.hovered ? root.colAccent : ColorUtils.applyAlpha(root.surfaceInk, 0.15)
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    MaterialSymbol { text: "dns"; iconSize: 15; color: root.colAccent }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        StyledText { text: Translation.tr("Backend Management"); font.weight: Font.DemiBold; font.pixelSize: 11; color: root.surfaceInk }
                                        StyledText {
                                            text: Translation.tr("Active: %1 (%2 configured)").arg(copilotService.activeBackend ? copilotService.activeBackend.name : Translation.tr("None")).arg(copilotService.backends.length)
                                            font.pixelSize: 9; color: ColorUtils.applyAlpha(root.surfaceInk, 0.6)
                                        }
                                    }
                                    MaterialSymbol { text: "chevron_right"; iconSize: 16; color: root.surfaceInk }
                                }
                                HoverHandler { id: beCardHov; cursorShape: Qt.PointingHandCursor }
                                TapHandler {
                                    gesturePolicy: TapHandler.WithinBounds
                                    onTapped: {
                                        root.showSettings = false
                                        root.showBackendEditor = true
                                    }
                                }
                            }

                            // 4. Button to the Quick Prompt Editor
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: Math.round(34 * root.scaleFactor)
                                radius: 6
                                color: ColorUtils.applyAlpha(root.surfaceInk, qpCardHov.hovered ? 0.12 : 0.06)
                                border.width: 1
                                border.color: qpCardHov.hovered ? root.colThinking : ColorUtils.applyAlpha(root.surfaceInk, 0.15)
                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    MaterialSymbol { text: "bolt"; iconSize: 15; color: root.colThinking }
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 1
                                        StyledText { text: Translation.tr("Quick Prompts"); font.weight: Font.DemiBold; font.pixelSize: 11; color: root.surfaceInk }
                                        StyledText {
                                            text: Translation.tr("%1 prompts available").arg(copilotService.quickPrompts.length)
                                            font.pixelSize: 9; color: ColorUtils.applyAlpha(root.surfaceInk, 0.6)
                                        }
                                    }
                                    MaterialSymbol { text: "chevron_right"; iconSize: 16; color: root.surfaceInk }
                                }
                                HoverHandler { id: qpCardHov; cursorShape: Qt.PointingHandCursor }
                                TapHandler {
                                    gesturePolicy: TapHandler.WithinBounds
                                    onTapped: {
                                        root.showSettings = false
                                        root.showQuickPromptEditor = true
                                    }
                                }
                            }

                            // CATEGORY 4: PRIVACY & CONTEXT
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: privacyCol.implicitHeight + Math.round(16 * root.scaleFactor)
                                radius: 6
                                color: ColorUtils.applyAlpha(root.surfaceInk, 0.06)
                                border.width: 1
                                border.color: ColorUtils.applyAlpha(root.surfaceInk, 0.15)

                                ColumnLayout {
                                    id: privacyCol
                                    anchors.fill: parent
                                    anchors.margins: Math.round(8 * root.scaleFactor)
                                    spacing: Math.round(6 * root.scaleFactor)

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        MaterialSymbol { text: "security"; iconSize: 15; color: root.colAccent }
                                        StyledText {
                                            text: Translation.tr("Privacy & Context")
                                            font.weight: Font.DemiBold
                                            font.pixelSize: 11
                                            color: root.surfaceInk
                                        }
                                    }

                                    // Clear context button (Trash)
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: Math.round(30 * root.scaleFactor)
                                        radius: 4
                                        color: ColorUtils.applyAlpha(Appearance.colors.colError, clearAllHover.hovered ? 0.25 : 0.10)
                                        border.width: 1
                                        border.color: ColorUtils.applyAlpha(Appearance.colors.colError, 0.35)

                                        RowLayout {
                                            anchors.centerIn: parent
                                            spacing: 6
                                            MaterialSymbol { text: "delete_sweep"; iconSize: 13; color: Appearance.colors.colError }
                                            StyledText {
                                                text: Translation.tr("Clear all context and history")
                                                font.pixelSize: 10
                                                font.weight: Font.DemiBold
                                                color: Appearance.colors.colError
                                            }
                                        }
                                        HoverHandler { id: clearAllHover; cursorShape: Qt.PointingHandCursor }
                                        TapHandler {
                                            gesturePolicy: TapHandler.WithinBounds
                                            onTapped: {
                                                copilotService.clearConversation()
                                            }
                                        }
                                    }

                                    // Command Mode selector (commandMode)
                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 6

                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 8
                                            MaterialSymbol {
                                                text: copilotService.commandMode === "turbo" ? "bolt" : (copilotService.commandMode === "full" ? "terminal" : "shield")
                                                iconSize: 15
                                                color: copilotService.commandMode === "turbo"
                                                    ? (Appearance.colors.colWarning)
                                                    : (copilotService.commandMode === "full" ? root.colAccent : ColorUtils.applyAlpha(root.surfaceInk, 0.5))
                                            }
                                            ColumnLayout {
                                                Layout.fillWidth: true
                                                spacing: 1
                                                StyledText {
                                                    text: Translation.tr("Command mode")
                                                    font.weight: Font.DemiBold
                                                    font.pixelSize: 10
                                                    color: root.surfaceInk
                                                }
                                                StyledText {
                                                    text: copilotService.commandMode === "turbo"
                                                        ? Translation.tr("In Turbo mode, only whitelisted read commands execute without confirmation. Privilege elevation (sudo, doas, pkexec, su…) and all other commands require confirmation.")
                                                        : (copilotService.commandMode === "full"
                                                            ? Translation.tr("Full: confirmation required for each command.")
                                                            : Translation.tr("Restricted: only secure read commands are allowed."))
                                                    font.pixelSize: 9
                                                    color: ColorUtils.applyAlpha(root.surfaceInk, 0.6)
                                                    wrapMode: Text.WordWrap
                                                    Layout.fillWidth: true
                                                }
                                            }
                                        }

                                        // Selection buttons: restricted | full | (turbo only if full is active)
                                        RowLayout {
                                            Layout.fillWidth: true
                                            spacing: 4

                                            Repeater {
                                                model: {
                                                    const isFullOrTurbo = (copilotService.commandMode === "full" || copilotService.commandMode === "turbo")
                                                    const items = [
                                                        { id: "restricted", label: Translation.tr("Restricted"), icon: "shield" },
                                                        { id: "full", label: Translation.tr("Full"), icon: "terminal" }
                                                    ]
                                                    if (isFullOrTurbo) {
                                                        items.push({ id: "turbo", label: Translation.tr("Turbo"), icon: "bolt" })
                                                    }
                                                    return items
                                                }
                                                delegate: Rectangle {
                                                    required property var modelData
                                                    readonly property bool isCur: copilotService.commandMode === modelData.id
                                                    implicitHeight: 22
                                                    implicitWidth: optRow.implicitWidth + 12
                                                    radius: 4
                                                    color: isCur
                                                        ? (modelData.id === "turbo"
                                                            ? ColorUtils.applyAlpha(Appearance.colors.colWarning, 0.25)
                                                            : ColorUtils.applyAlpha(root.colAccent, 0.25))
                                                        : ColorUtils.applyAlpha(root.surfaceInk, 0.08)
                                                    border.width: isCur ? 1 : 0
                                                    border.color: modelData.id === "turbo"
                                                        ? (Appearance.colors.colWarning)
                                                        : root.colAccent

                                                    RowLayout {
                                                        id: optRow
                                                        anchors.centerIn: parent
                                                        spacing: 4
                                                        MaterialSymbol {
                                                            text: modelData.icon
                                                            iconSize: 11
                                                            color: isCur
                                                                ? (modelData.id === "turbo" ? (Appearance.colors.colWarning) : root.colAccent)
                                                                : root.surfaceInk
                                                        }
                                                        StyledText {
                                                            text: modelData.label
                                                            font.pixelSize: 9
                                                            font.weight: isCur ? Font.Bold : Font.Normal
                                                            color: isCur
                                                                ? (modelData.id === "turbo" ? (Appearance.colors.colWarning) : root.colAccent)
                                                                : root.surfaceInk
                                                        }
                                                    }

                                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                                    TapHandler {
                                                        onTapped: {
                                                            if (modelData.id === copilotService.commandMode) return
                                                            if (modelData.id === "restricted") {
                                                                root.showFullWarning = false
                                                                root.showTurboWarning = false
                                                                copilotService.setCommandMode("restricted")
                                                            } else if (modelData.id === "full") {
                                                                root.showTurboWarning = false
                                                                if (copilotService.commandMode === "restricted") {
                                                                    root.showFullWarning = true
                                                                } else {
                                                                    copilotService.setCommandMode("full")
                                                                }
                                                            } else if (modelData.id === "turbo") {
                                                                root.showFullWarning = false
                                                                root.showTurboWarning = true
                                                            }
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Warning and confirmation before enabling full mode
                                    Rectangle {
                                        id: fullWarnBox
                                        Layout.fillWidth: true
                                        visible: root.showFullWarning
                                        radius: 4
                                        color: ColorUtils.applyAlpha(Appearance.colors.colWarning, 0.12)
                                        border.width: 1
                                        border.color: Appearance.colors.colWarning
                                        implicitHeight: fullWarnCol.implicitHeight + 16

                                        ColumnLayout {
                                            id: fullWarnCol
                                            anchors.fill: parent
                                            anchors.margins: 8
                                            spacing: 6

                                            RowLayout {
                                                spacing: 6
                                                MaterialSymbol {
                                                    text: "warning"
                                                    iconSize: 14
                                                    color: Appearance.colors.colWarning
                                                }
                                                StyledText {
                                                    text: Translation.tr("Full Mode Activation")
                                                    font.weight: Font.Bold
                                                    font.pixelSize: 10
                                                    color: Appearance.colors.colWarning
                                                }
                                            }

                                            StyledText {
                                                Layout.fillWidth: true
                                                text: Translation.tr("Full mode allows the AI to propose executing system commands. Every command will always require your prior manual confirmation. Do you want to enable it?")
                                                font.pixelSize: 9
                                                wrapMode: Text.WordWrap
                                                color: root.surfaceInk
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 8
                                                Item { Layout.fillWidth: true }

                                                Rectangle {
                                                    implicitWidth: Math.round(70 * root.scaleFactor)
                                                    implicitHeight: Math.round(22 * root.scaleFactor)
                                                    radius: 4
                                                    color: ColorUtils.applyAlpha(root.surfaceInk, cancelFullHov.hovered ? 0.20 : 0.10)
                                                    StyledText {
                                                        anchors.centerIn: parent
                                                        text: Translation.tr("Cancel")
                                                        font.pixelSize: 9
                                                        color: root.surfaceInk
                                                    }
                                                    HoverHandler { id: cancelFullHov; cursorShape: Qt.PointingHandCursor }
                                                    TapHandler {
                                                        gesturePolicy: TapHandler.WithinBounds
                                                        onTapped: root.showFullWarning = false
                                                    }
                                                }

                                                Rectangle {
                                                    implicitWidth: Math.round(70 * root.scaleFactor)
                                                    implicitHeight: Math.round(22 * root.scaleFactor)
                                                    radius: 4
                                                    color: ColorUtils.applyAlpha(Appearance.colors.colWarning, confirmFullHov.hovered ? 0.40 : 0.25)
                                                    border.width: 1
                                                    border.color: Appearance.colors.colWarning
                                                    StyledText {
                                                        anchors.centerIn: parent
                                                        text: Translation.tr("Enable")
                                                        font.pixelSize: 9
                                                        font.weight: Font.Bold
                                                        color: Appearance.colors.colWarning
                                                    }
                                                    HoverHandler { id: confirmFullHov; cursorShape: Qt.PointingHandCursor }
                                                    TapHandler {
                                                        gesturePolicy: TapHandler.WithinBounds
                                                        onTapped: {
                                                            root.showFullWarning = false
                                                            copilotService.setCommandMode("full")
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Warning and confirmation before enabling turbo mode
                                    Rectangle {
                                        id: turboWarnBox
                                        Layout.fillWidth: true
                                        visible: root.showTurboWarning
                                        radius: 4
                                        color: ColorUtils.applyAlpha(Appearance.colors.colWarning, 0.12)
                                        border.width: 1
                                        border.color: Appearance.colors.colWarning
                                        implicitHeight: turboWarnCol.implicitHeight + 16

                                        ColumnLayout {
                                            id: turboWarnCol
                                            anchors.fill: parent
                                            anchors.margins: 8
                                            spacing: 6

                                            RowLayout {
                                                spacing: 6
                                                MaterialSymbol {
                                                    text: "bolt"
                                                    iconSize: 14
                                                    color: Appearance.colors.colWarning
                                                }
                                                StyledText {
                                                    text: Translation.tr("Turbo Mode Activation")
                                                    font.weight: Font.Bold
                                                    font.pixelSize: 10
                                                    color: Appearance.colors.colWarning
                                                }
                                            }

                                            StyledText {
                                                Layout.fillWidth: true
                                                text: Translation.tr("Warning: In Turbo mode, only whitelisted read commands execute without confirmation. Privilege elevation (sudo, doas, pkexec, su…) and all other commands require confirmation. Do you really want to enable Turbo mode?")
                                                font.pixelSize: 9
                                                wrapMode: Text.WordWrap
                                                color: root.surfaceInk
                                            }

                                            RowLayout {
                                                Layout.fillWidth: true
                                                spacing: 8
                                                Item { Layout.fillWidth: true }

                                                Rectangle {
                                                    implicitWidth: Math.round(70 * root.scaleFactor)
                                                    implicitHeight: Math.round(22 * root.scaleFactor)
                                                    radius: 4
                                                    color: ColorUtils.applyAlpha(root.surfaceInk, cancelTurboHov.hovered ? 0.20 : 0.10)
                                                    StyledText {
                                                        anchors.centerIn: parent
                                                        text: Translation.tr("Cancel")
                                                        font.pixelSize: 9
                                                        color: root.surfaceInk
                                                    }
                                                    HoverHandler { id: cancelTurboHov; cursorShape: Qt.PointingHandCursor }
                                                    TapHandler {
                                                        gesturePolicy: TapHandler.WithinBounds
                                                        onTapped: root.showTurboWarning = false
                                                    }
                                                }

                                                Rectangle {
                                                    implicitWidth: Math.round(70 * root.scaleFactor)
                                                    implicitHeight: Math.round(22 * root.scaleFactor)
                                                    radius: 4
                                                    color: ColorUtils.applyAlpha(Appearance.colors.colWarning, confirmTurboHov.hovered ? 0.40 : 0.25)
                                                    border.width: 1
                                                    border.color: Appearance.colors.colWarning
                                                    StyledText {
                                                        anchors.centerIn: parent
                                                        text: Translation.tr("Enable")
                                                        font.pixelSize: 9
                                                        font.weight: Font.Bold
                                                        color: Appearance.colors.colWarning
                                                    }
                                                    HoverHandler { id: confirmTurboHov; cursorShape: Qt.PointingHandCursor }
                                                    TapHandler {
                                                        gesturePolicy: TapHandler.WithinBounds
                                                        onTapped: {
                                                            root.showTurboWarning = false
                                                            copilotService.setCommandMode("turbo")
                                                        }
                                                    }
                                                }
                                            }
                                        }
                                    }

                                    // Export session button
                                    Rectangle {
                                        Layout.fillWidth: true
                                        implicitHeight: Math.round(30 * root.scaleFactor)
                                        radius: 4
                                        color: ColorUtils.applyAlpha(root.surfaceInk, expHover.hovered ? 0.18 : 0.08)
                                        border.width: 1
                                        border.color: ColorUtils.applyAlpha(root.surfaceInk, 0.15)

                                        RowLayout {
                                            anchors.centerIn: parent
                                            spacing: 6
                                            MaterialSymbol { text: "save"; iconSize: 13; color: root.surfaceInk }
                                            StyledText {
                                                text: Translation.tr("Export conversation to Markdown")
                                                font.pixelSize: 10
                                                color: root.surfaceInk
                                            }
                                        }
                                        HoverHandler { id: expHover; cursorShape: Qt.PointingHandCursor }
                                        TapHandler {
                                            gesturePolicy: TapHandler.WithinBounds
                                            onTapped: copilotService.exportConversation()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // LM STUDIO-STYLE MODEL SELECTOR OVERLAY
            Rectangle {
                id: modelSelectorOverlay
                anchors.fill: parent
                visible: root.showModelSelector
                radius: Math.round(8 * root.scaleFactor)
                color: ColorUtils.applyAlpha(root.overlayBackground, 0.96)
                border.width: 1
                border.color: ColorUtils.applyAlpha(root.colAccent, 0.45)
                z: 50
                clip: true

                property string candidateModel: copilotService.currentModel || (copilotService.availableModels.length > 0 ? copilotService.availableModels[0] : "")
                property int candidateContext: copilotService.activeContextLength || 4096

                Connections {
                    target: root
                    function onShowModelSelectorChanged() {
                        if (root.showModelSelector) {
                            modelSelectorOverlay.candidateModel = copilotService.currentModel || (copilotService.availableModels.length > 0 ? copilotService.availableModels[0] : "")
                            modelSelectorOverlay.candidateContext = copilotService.activeContextLength || 4096
                        }
                    }
                }

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(8 * root.scaleFactor)
                    spacing: Math.round(6 * root.scaleFactor)

                    // 1. Header
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        MaterialSymbol { text: "smart_toy"; iconSize: 15; color: root.colAccent }
                        StyledText {
                            text: Translation.tr("Model Selection & Loading")
                            font.weight: Font.Bold
                            font.pixelSize: Math.round(Appearance.font.pixelSize.smaller * 0.88 * root.scaleFactor)
                            color: root.surfaceInk
                        }
                        Item { Layout.fillWidth: true }
                        Rectangle {
                            implicitWidth: 22
                            implicitHeight: 22
                            radius: 4
                            color: ColorUtils.applyAlpha(root.surfaceInk, closeMshHov.hovered ? 0.22 : 0.08)
                            MaterialSymbol { anchors.centerIn: parent; text: "close"; iconSize: 13; color: root.surfaceInk }
                            HoverHandler { id: closeMshHov; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                gesturePolicy: TapHandler.WithinBounds
                                onTapped: root.showModelSelector = false
                            }
                        }
                    }

                    Rectangle { Layout.fillWidth: true; implicitHeight: 1; color: ColorUtils.applyAlpha(root.surfaceInk, 0.12) }

                    // 2. STEP 1: List of available models (Flickable)
                    StyledText {
                        text: Translation.tr("1. Choose a model:")
                        font.pixelSize: 9
                        font.weight: Font.DemiBold
                        color: ColorUtils.applyAlpha(root.surfaceInk, 0.7)
                    }

                    Flickable {
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: modelListCol.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; implicitWidth: 4 }

                        ColumnLayout {
                            id: modelListCol
                            width: parent.width
                            spacing: Math.round(4 * root.scaleFactor)

                            Repeater {
                                model: copilotService.availableModels
                                delegate: Rectangle {
                                    id: modelRowItem
                                    required property string modelData
                                    Layout.fillWidth: true
                                    implicitHeight: Math.round(36 * root.scaleFactor)
                                    radius: 6
                                    readonly property bool isSelected: modelSelectorOverlay.candidateModel === modelData
                                    readonly property bool isLoaded: copilotService.isModelLoaded(modelData)
                                    color: isSelected
                                        ? ColorUtils.applyAlpha(root.colAccent, 0.20)
                                        : ColorUtils.applyAlpha(root.surfaceInk, rowHov.hovered ? 0.10 : 0.04)
                                    border.width: isSelected ? 1.5 : 1
                                    border.color: isSelected ? root.colAccent : ColorUtils.applyAlpha(root.surfaceInk, 0.12)

                                    HoverHandler { id: rowHov; cursorShape: Qt.PointingHandCursor }

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.margins: 6
                                        spacing: 6

                                        // Selection click area (Radio + Name)
                                        Item {
                                            Layout.fillWidth: true
                                            Layout.fillHeight: true

                                            RowLayout {
                                                anchors.fill: parent
                                                spacing: 6

                                                MaterialSymbol {
                                                    text: modelRowItem.isSelected ? "radio_button_checked" : "radio_button_unchecked"
                                                    iconSize: 15
                                                    color: modelRowItem.isSelected ? root.colAccent : ColorUtils.applyAlpha(root.surfaceInk, 0.4)
                                                }

                                                StyledText {
                                                    Layout.fillWidth: true
                                                    text: copilotService.formatModelName(modelRowItem.modelData)
                                                    font.weight: modelRowItem.isSelected ? Font.Bold : Font.Normal
                                                    font.pixelSize: 11
                                                    color: modelRowItem.isSelected ? root.colAccent : root.surfaceInk
                                                    elide: Text.ElideRight
                                                }
                                            }

                                            TapHandler {
                                                gesturePolicy: TapHandler.WithinBounds
                                                onTapped: {
                                                    modelSelectorOverlay.candidateModel = modelRowItem.modelData
                                                }
                                            }
                                        }

                                        // Status dot
                                        Rectangle {
                                            implicitHeight: 18
                                            implicitWidth: statusPillTxt.implicitWidth + 8
                                            radius: 3
                                            color: modelRowItem.isLoaded
                                                ? ColorUtils.applyAlpha(Appearance.colors.colSuccess, 0.18)
                                                : ColorUtils.applyAlpha(root.surfaceInk, 0.08)
                                            border.width: 1
                                            border.color: modelRowItem.isLoaded
                                                ? ColorUtils.applyAlpha(Appearance.colors.colSuccess, 0.4)
                                                : ColorUtils.applyAlpha(root.surfaceInk, 0.15)

                                            StyledText {
                                                id: statusPillTxt
                                                anchors.centerIn: parent
                                                text: modelRowItem.isLoaded ? Translation.tr("Loaded") : Translation.tr("Not loaded")
                                                font.pixelSize: 8
                                                font.weight: Font.DemiBold
                                                color: modelRowItem.isLoaded ? Appearance.colors.colSuccess : ColorUtils.applyAlpha(root.surfaceInk, 0.6)
                                            }
                                        }

                                        // Unload button (ONLY IF THE MODEL IS LOADED!)
                                        Rectangle {
                                            visible: modelRowItem.isLoaded && (copilotService.activeBackendType === "lmstudio" || copilotService.activeBackendType === "ollama")
                                            implicitWidth: unloadRow.implicitWidth + 8
                                            implicitHeight: 20
                                            radius: 4
                                            color: ColorUtils.applyAlpha(Appearance.colors.colError, unlHov.hovered ? 0.3 : 0.15)
                                            border.width: 1
                                            border.color: ColorUtils.applyAlpha(Appearance.colors.colError, 0.4)

                                            RowLayout {
                                                id: unloadRow
                                                anchors.centerIn: parent
                                                spacing: 4
                                                MaterialSymbol { text: "eject"; iconSize: 11; color: Appearance.colors.colError }
                                                StyledText { text: Translation.tr("Unload"); font.pixelSize: 9; color: Appearance.colors.colError }
                                            }
                                            HoverHandler { id: unlHov; cursorShape: Qt.PointingHandCursor }
                                            TapHandler {
                                                gesturePolicy: TapHandler.WithinBounds
                                                onTapped: {
                                                    copilotService.unloadModel(modelRowItem.modelData)
                                                }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 3. STEP 2: Context selection bar (adapted to candidateModel)
                    Rectangle {
                        visible: copilotService.supportsContextLength
                        Layout.fillWidth: true
                        implicitHeight: visible ? (ctxBarCol.implicitHeight + Math.round(10 * root.scaleFactor)) : 0
                        radius: 6
                        color: ColorUtils.applyAlpha(root.surfaceInk, 0.06)
                        border.width: 1
                        border.color: ColorUtils.applyAlpha(root.surfaceInk, 0.15)

                        ColumnLayout {
                            id: ctxBarCol
                            anchors.fill: parent
                            anchors.margins: Math.round(6 * root.scaleFactor)
                            spacing: Math.round(4 * root.scaleFactor)

                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 4
                                MaterialSymbol { text: "tune"; iconSize: 13; color: root.colAccent }
                                StyledText {
                                    text: Translation.tr("2. Context for %1:").arg(copilotService.formatModelName(modelSelectorOverlay.candidateModel))
                                    font.weight: Font.DemiBold
                                    font.pixelSize: 10
                                    color: root.surfaceInk
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                                Rectangle {
                                    radius: 3
                                    color: ColorUtils.applyAlpha(copilotService.estimateVramColor(copilotService.estimateVramRatio(modelSelectorOverlay.candidateModel, modelSelectorOverlay.candidateContext)), 0.20)
                                    border.width: 1
                                    border.color: copilotService.estimateVramColor(copilotService.estimateVramRatio(modelSelectorOverlay.candidateModel, modelSelectorOverlay.candidateContext))
                                    implicitHeight: 18
                                    implicitWidth: vramTxt.implicitWidth + 8
                                    StyledText {
                                        id: vramTxt
                                        anchors.centerIn: parent
                                        text: Translation.tr("%1K tokens (%2)").arg(Math.round(modelSelectorOverlay.candidateContext / 1024)).arg(copilotService.estimateVramText(modelSelectorOverlay.candidateModel, modelSelectorOverlay.candidateContext))
                                        font.pixelSize: 8
                                        font.weight: Font.Bold
                                        color: copilotService.estimateVramColor(copilotService.estimateVramRatio(modelSelectorOverlay.candidateModel, modelSelectorOverlay.candidateContext))
                                    }
                                }
                            }

                            // VRAM gauge bar
                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 3
                                radius: 1.5
                                color: ColorUtils.applyAlpha(root.surfaceInk, 0.12)
                                clip: true

                                Rectangle {
                                    anchors.left: parent.left
                                    anchors.top: parent.top
                                    anchors.bottom: parent.bottom
                                    width: parent.width * Math.min(1.0, copilotService.estimateVramRatio(modelSelectorOverlay.candidateModel, modelSelectorOverlay.candidateContext))
                                    radius: 1.5
                                    color: copilotService.estimateVramColor(copilotService.estimateVramRatio(modelSelectorOverlay.candidateModel, modelSelectorOverlay.candidateContext))
                                }
                            }

                            // Context steps (scalable according to the max capacity of candidateModel)
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: 3

                                Repeater {
                                    model: copilotService.getContextOptionsForModel(modelSelectorOverlay.candidateModel)
                                    delegate: Rectangle {
                                        required property var modelData
                                        readonly property bool isCurrent: modelSelectorOverlay.candidateContext === modelData.value
                                        Layout.fillWidth: true
                                        implicitHeight: 20
                                        radius: 3
                                        color: isCurrent ? ColorUtils.applyAlpha(root.colAccent, 0.3) : ColorUtils.applyAlpha(root.surfaceInk, 0.08)
                                        border.width: isCurrent ? 1 : 0
                                        border.color: root.colAccent

                                        StyledText {
                                            anchors.centerIn: parent
                                            text: modelData.label
                                            font.pixelSize: 8
                                            font.weight: isCurrent ? Font.Bold : Font.Normal
                                            color: isCurrent ? root.colAccent : root.surfaceInk
                                        }
                                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                                        TapHandler {
                                            gesturePolicy: TapHandler.WithinBounds
                                            onTapped: {
                                                modelSelectorOverlay.candidateContext = modelData.value
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }

                    // 4. STEP 3: Action / Validation Buttons
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        // Cancel / Close button
                        Rectangle {
                            implicitWidth: Math.round(70 * root.scaleFactor)
                            implicitHeight: Math.round(28 * root.scaleFactor)
                            radius: 4
                            color: ColorUtils.applyAlpha(root.surfaceInk, cancelHov.hovered ? 0.18 : 0.08)
                            StyledText {
                                anchors.centerIn: parent
                                text: Translation.tr("Close")
                                font.pixelSize: 10
                                color: root.surfaceInk
                            }
                            HoverHandler { id: cancelHov; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                gesturePolicy: TapHandler.WithinBounds
                                onTapped: root.showModelSelector = false
                            }
                        }

                        // Primary button: Apply & Load
                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: Math.round(28 * root.scaleFactor)
                            radius: 4
                            color: ColorUtils.applyAlpha(root.colAccent, applyHov.hovered ? 0.35 : 0.22)
                            border.width: 1
                            border.color: root.colAccent

                            RowLayout {
                                anchors.centerIn: parent
                                spacing: 4
                                MaterialSymbol {
                                    text: copilotService.isLoadingModel ? "hourglass_top" : "bolt"
                                    iconSize: 13
                                    color: root.colAccent
                                }
                                StyledText {
                                    text: copilotService.isLoadingModel
                                        ? Translation.tr("Loading model…")
                                        : (!copilotService.supportsContextLength || copilotService.isModelLoaded(modelSelectorOverlay.candidateModel)
                                            ? Translation.tr("Select (%1)").arg(copilotService.formatModelName(modelSelectorOverlay.candidateModel))
                                            : Translation.tr("⚡ Apply & Load (%1K tokens)").arg(Math.round(modelSelectorOverlay.candidateContext / 1024)))
                                    font.weight: Font.Bold
                                    font.pixelSize: 10
                                    color: root.colAccent
                                    elide: Text.ElideRight
                                }
                            }
                            HoverHandler { id: applyHov; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                gesturePolicy: TapHandler.WithinBounds
                                onTapped: {
                                    if (!copilotService.supportsContextLength) {
                                        copilotService.currentModel = modelSelectorOverlay.candidateModel
                                    } else if (copilotService.isModelLoaded(modelSelectorOverlay.candidateModel)
                                        && copilotService.loadedContextOf(modelSelectorOverlay.candidateModel) === modelSelectorOverlay.candidateContext) {
                                        copilotService.currentModel = modelSelectorOverlay.candidateModel
                                        copilotService.activeContextLength = modelSelectorOverlay.candidateContext
                                    } else {
                                        copilotService.loadModel(modelSelectorOverlay.candidateModel, modelSelectorOverlay.candidateContext)
                                    }
                                    root.showModelSelector = false
                                }
                            }
                        }
                    }
                }
            }

            // ANSWER BUBBLE & CHAT
            Rectangle {
                anchors.fill: parent
                visible: !root.isSettingsActive && (copilotService.lastAnswer.length > 0 || copilotService.isGenerating)
                radius: Math.round(8 * root.scaleFactor)
                color: ColorUtils.applyAlpha(root.surfaceInk, 0.08)
                border.width: 1
                border.color: copilotService.isReasoning ? ColorUtils.applyAlpha(root.colThinking, 0.45) : ColorUtils.applyAlpha(root.surfaceInk, 0.12)
                clip: true

                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: Math.round(8 * root.scaleFactor)
                    spacing: Math.round(4 * root.scaleFactor)

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6
                        MaterialSymbol {
                            text: copilotService.isReasoning ? "bolt" : (copilotService.isGenerating ? "hourglass_top" : "chat_bubble")
                            iconSize: Math.round(14 * root.scaleFactor)
                            color: copilotService.isReasoning ? root.colThinking : root.colAccent
                        }
                        StyledText {
                            Layout.fillWidth: true
                            text: copilotService.isGenerating
                                ? (copilotService.isReasoning ? Translation.tr("Thinking…") : Translation.tr("Generating…"))
                                : Translation.tr("Response")
                            font.weight: Font.DemiBold
                            font.pixelSize: Math.round(Appearance.font.pixelSize.smaller * 0.9 * root.scaleFactor)
                            color: copilotService.isReasoning ? root.colThinking : root.surfaceInk
                            elide: Text.ElideRight
                        }


                        // Copy button
                        Rectangle {
                            implicitWidth: Math.round(20 * root.scaleFactor)
                            implicitHeight: Math.round(20 * root.scaleFactor)
                            radius: 4
                            color: ColorUtils.applyAlpha(root.surfaceInk, copyHov.hovered ? 0.22 : 0.08)
                            MaterialSymbol { anchors.centerIn: parent; text: "content_copy"; iconSize: 12; color: root.surfaceInk }
                            HoverHandler { id: copyHov; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                gesturePolicy: TapHandler.WithinBounds
                                onTapped: copilotService.copyToClipboard(copilotService.lastAnswer)
                            }
                        }

                        // Export / Save button
                        Rectangle {
                            implicitWidth: Math.round(20 * root.scaleFactor)
                            implicitHeight: Math.round(20 * root.scaleFactor)
                            radius: 4
                            color: ColorUtils.applyAlpha(root.surfaceInk, saveHov.hovered ? 0.22 : 0.08)
                            MaterialSymbol { anchors.centerIn: parent; text: "save"; iconSize: 12; color: root.surfaceInk }
                            HoverHandler { id: saveHov; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                gesturePolicy: TapHandler.WithinBounds
                                onTapped: copilotService.exportConversation()
                            }
                        }

                        // Trash button to clear the context
                        Rectangle {
                            implicitWidth: Math.round(20 * root.scaleFactor)
                            implicitHeight: Math.round(20 * root.scaleFactor)
                            radius: 4
                            color: ColorUtils.applyAlpha(Appearance.colors.colError, trashHov.hovered ? 0.25 : 0.08)
                            border.width: 1
                            border.color: ColorUtils.applyAlpha(Appearance.colors.colError, trashHov.hovered ? 0.5 : 0.15)
                            MaterialSymbol {
                                anchors.centerIn: parent
                                text: "delete_sweep"
                                iconSize: 12
                                color: Appearance.colors.colError
                            }
                            HoverHandler { id: trashHov; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                gesturePolicy: TapHandler.WithinBounds
                                onTapped: copilotService.clearConversation()
                            }
                        }

                        // Close answer button
                        Rectangle {
                            implicitWidth: Math.round(20 * root.scaleFactor)
                            implicitHeight: Math.round(20 * root.scaleFactor)
                            radius: 4
                            color: ColorUtils.applyAlpha(root.surfaceInk, closeAnsHov.hovered ? 0.22 : 0.08)
                            MaterialSymbol { anchors.centerIn: parent; text: "close"; iconSize: 12; color: root.surfaceInk }
                            HoverHandler { id: closeAnsHov; cursorShape: Qt.PointingHandCursor }
                            TapHandler {
                                gesturePolicy: TapHandler.WithinBounds
                                onTapped: {
                                    copilotService.lastAnswer = ""
                                    copilotService.reasoningText = ""
                                }
                            }
                        }
                    }

                    Flickable {
                        id: answerFlick
                        Layout.fillWidth: true
                        Layout.fillHeight: true
                        contentWidth: width
                        contentHeight: answerColContent.implicitHeight
                        clip: true
                        boundsBehavior: Flickable.StopAtBounds
                        ScrollBar.vertical: ScrollBar { policy: ScrollBar.AsNeeded; implicitWidth: 5 }

                        property bool userScrolledUp: false

                        WheelHandler {
                            target: null
                            acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                            onWheel: event => {
                                if (event.angleDelta.y > 0) {
                                    answerFlick.userScrolledUp = true
                                }
                            }
                        }

                        onContentYChanged: {
                            if (contentHeight > height) {
                                if (contentY >= (contentHeight - height - 6)) {
                                    userScrolledUp = false
                                } else if (moving || flicking) {
                                    userScrolledUp = true
                                }
                            } else {
                                userScrolledUp = false
                            }
                        }

                        Connections {
                            target: copilotService
                            function onIsGeneratingChanged() {
                                if (copilotService.isGenerating) {
                                    answerFlick.userScrolledUp = false
                                    answerFlick.contentY = Math.max(0, answerFlick.contentHeight - answerFlick.height)
                                }
                            }
                            function onLastAnswerChanged() {
                                if (copilotService.isGenerating && !answerFlick.userScrolledUp) {
                                    answerFlick.contentY = Math.max(0, answerFlick.contentHeight - answerFlick.height)
                                }
                            }
                            function onReasoningTextChanged() {
                                if (copilotService.isGenerating && !answerFlick.userScrolledUp) {
                                    answerFlick.contentY = Math.max(0, answerFlick.contentHeight - answerFlick.height)
                                }
                            }
                        }

                        ColumnLayout {
                            id: answerColContent
                            width: parent.width
                            spacing: Math.round(4 * root.scaleFactor)

                            Rectangle {
                                Layout.fillWidth: true
                                visible: root.thinkingShown && copilotService.reasoningText.length > 0
                                radius: 4
                                color: ColorUtils.applyAlpha(root.colThinking, 0.10)
                                border.width: 1
                                border.color: ColorUtils.applyAlpha(root.colThinking, 0.3)
                                implicitHeight: thinkTextItem.implicitHeight + 8

                                StyledText {
                                    id: thinkTextItem
                                    anchors.fill: parent
                                    anchors.margins: 4
                                    text: copilotService.reasoningText
                                    wrapMode: Text.WordWrap
                                    font.pixelSize: Math.round(Appearance.font.pixelSize.smaller * 0.8 * root.scaleFactor)
                                    color: root.colThinking
                                }
                            }

                            StyledText {
                                Layout.fillWidth: true
                                visible: copilotService.statusText.length > 0
                                text: copilotService.statusText
                                font.pixelSize: Math.round(Appearance.font.pixelSize.smaller * 0.8 * root.scaleFactor)
                                color: ColorUtils.applyAlpha(root.surfaceInk, 0.6)
                                wrapMode: Text.WordWrap
                            }

                            // Feedback banner for saving actions
                            Rectangle {
                                Layout.fillWidth: true
                                visible: copilotService.allowedActionFeedback.length > 0 || copilotService.commandModeSaveError
                                radius: 4
                                color: copilotService.commandModeSaveError
                                    ? ColorUtils.applyAlpha(Appearance.colors.colError, 0.15)
                                    : ColorUtils.applyAlpha(root.colAccent, 0.15)
                                border.width: 1
                                border.color: copilotService.commandModeSaveError
                                    ? (Appearance.colors.colError)
                                    : root.colAccent
                                implicitHeight: feedbackTxt.implicitHeight + 10
                                StyledText {
                                    id: feedbackTxt
                                    anchors.fill: parent
                                    anchors.margins: 5
                                    text: copilotService.allowedActionFeedback
                                    font.pixelSize: 9
                                    wrapMode: Text.WordWrap
                                    color: copilotService.commandModeSaveError
                                        ? (Appearance.colors.colError)
                                        : root.surfaceInk
                                }
                            }

                            // Bash execution confirmation card
                            Rectangle {
                                id: confirmCard
                                Layout.fillWidth: true
                                visible: copilotService.pendingConfirmation !== null
                                radius: 6
                                readonly property bool isExpired: copilotService.confirmationExpired || copilotService.confirmationSecondsLeft <= 0
                                color: isExpired
                                    ? ColorUtils.applyAlpha(Appearance.colors.colError, 0.10)
                                    : ColorUtils.applyAlpha(Appearance.colors.colWarning, 0.12)
                                border.width: 1
                                border.color: isExpired
                                    ? (Appearance.colors.colError)
                                    : (Appearance.colors.colWarning)
                                implicitHeight: confirmCol.implicitHeight + 16

                                ColumnLayout {
                                    id: confirmCol
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    spacing: 6

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        MaterialSymbol {
                                            text: confirmCard.isExpired ? "timer_off" : "security"
                                            iconSize: 14
                                            color: confirmCard.isExpired ? (Appearance.colors.colError) : (Appearance.colors.colWarning)
                                        }
                                        StyledText {
                                            Layout.fillWidth: true
                                            text: confirmCard.isExpired
                                                ? Translation.tr("Request expired")
                                                : Translation.tr("Command confirmation required (%1s)").arg(copilotService.confirmationSecondsLeft)
                                            font.weight: Font.Bold
                                            font.pixelSize: 10
                                            color: confirmCard.isExpired ? (Appearance.colors.colError) : (Appearance.colors.colWarning)
                                        }
                                        Rectangle {
                                            implicitWidth: 18
                                            implicitHeight: 18
                                            radius: 3
                                            color: ColorUtils.applyAlpha(root.surfaceInk, closeCardHov.hovered ? 0.22 : 0.08)
                                            MaterialSymbol { anchors.centerIn: parent; text: "close"; iconSize: 11; color: root.surfaceInk }
                                            HoverHandler { id: closeCardHov; cursorShape: Qt.PointingHandCursor }
                                            TapHandler {
                                                gesturePolicy: TapHandler.WithinBounds
                                                onTapped: {
                                                    const reqId = copilotService.pendingConfirmation?.request_id || ""
                                                    copilotService.clearPendingConfirmation(reqId)
                                                }
                                            }
                                        }
                                    }

                                    Rectangle {
                                        Layout.fillWidth: true
                                        radius: 4
                                        color: ColorUtils.applyAlpha(root.surfaceInk, 0.08)
                                        implicitHeight: cmdLabel.implicitHeight + 10
                                        StyledText {
                                            id: cmdLabel
                                            anchors.fill: parent
                                            anchors.margins: 5
                                            text: copilotService.pendingConfirmation ? copilotService.pendingConfirmation.command : ""
                                            font.family: "monospace"
                                            font.pixelSize: 9
                                            wrapMode: Text.WrapAnywhere
                                            color: root.surfaceInk
                                        }
                                    }

                                    StyledText {
                                        Layout.fillWidth: true
                                        visible: confirmCard.isExpired
                                        text: Translation.tr("⚠️ Timeout on runner side. The command was not executed.")
                                        font.pixelSize: 9
                                        color: Appearance.colors.colError
                                        wrapMode: Text.WordWrap
                                    }

                                    RowLayout {
                                        Layout.fillWidth: true
                                        spacing: 6
                                        visible: !confirmCard.isExpired

                                        Rectangle {
                                            implicitWidth: Math.round(110 * root.scaleFactor)
                                            implicitHeight: Math.round(22 * root.scaleFactor)
                                            radius: 4
                                            color: ColorUtils.applyAlpha(root.colAccent, allowOnceHov.hovered ? 0.35 : 0.20)
                                            border.width: 1
                                            border.color: root.colAccent
                                            StyledText { anchors.centerIn: parent; text: Translation.tr("Allow once"); font.pixelSize: 9; font.weight: Font.DemiBold; color: root.colAccent }
                                            HoverHandler { id: allowOnceHov; cursorShape: Qt.PointingHandCursor }
                                            TapHandler {
                                                gesturePolicy: TapHandler.WithinBounds
                                                onTapped: {
                                                    const reqId = copilotService.pendingConfirmation?.request_id || ""
                                                    copilotService.confirmPendingCommand(reqId)
                                                }
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: Math.round(65 * root.scaleFactor)
                                            implicitHeight: Math.round(22 * root.scaleFactor)
                                            radius: 4
                                            color: ColorUtils.applyAlpha(Appearance.colors.colError, denyHov.hovered ? 0.25 : 0.12)
                                            border.width: 1
                                            border.color: Appearance.colors.colError
                                            StyledText { anchors.centerIn: parent; text: Translation.tr("Deny"); font.pixelSize: 9; color: Appearance.colors.colError }
                                            HoverHandler { id: denyHov; cursorShape: Qt.PointingHandCursor }
                                            TapHandler {
                                                gesturePolicy: TapHandler.WithinBounds
                                                onTapped: {
                                                    const reqId = copilotService.pendingConfirmation?.request_id || ""
                                                    copilotService.denyPendingCommand(reqId)
                                                }
                                            }
                                        }

                                        Rectangle {
                                            implicitWidth: Math.round(115 * root.scaleFactor)
                                            implicitHeight: Math.round(22 * root.scaleFactor)
                                            visible: copilotService.pendingConfirmation?.can_remember ?? false
                                            enabled: !copilotService.isSavingAllowedAction
                                            opacity: enabled ? 1.0 : 0.4
                                            radius: 4
                                            color: ColorUtils.applyAlpha(Appearance.colors.colWarning, rememberHov.hovered && enabled ? 0.35 : 0.18)
                                            border.width: 1
                                            border.color: Appearance.colors.colWarning
                                            StyledText { anchors.centerIn: parent; text: Translation.tr("Always allow"); font.pixelSize: 9; font.weight: Font.DemiBold; color: Appearance.colors.colWarning }
                                            HoverHandler { id: rememberHov; cursorShape: parent.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
                                            TapHandler {
                                                gesturePolicy: TapHandler.WithinBounds
                                                enabled: !copilotService.isSavingAllowedAction
                                                onTapped: {
                                                    if (copilotService.isSavingAllowedAction) return
                                                    const reqId = copilotService.pendingConfirmation?.request_id || ""
                                                    const cmd = copilotService.pendingConfirmation?.command || ""
                                                    copilotService.saveAndConfirmAction(cmd, reqId)
                                                }
                                            }
                                        }
                                    }

                                    StyledText {
                                        Layout.fillWidth: true
                                        visible: !confirmCard.isExpired
                                        text: Translation.tr("Allow executes the command for this request. 'Always allow' saves it for future turns.")
                                        font.pixelSize: 8
                                        color: ColorUtils.applyAlpha(root.surfaceInk, 0.55)
                                        wrapMode: Text.WordWrap
                                    }
                                }
                            }

                            MarkdownBlock {
                                Layout.fillWidth: true
                                markdownText: copilotService.lastAnswer || (copilotService.isGenerating ? Translation.tr("Waiting…") : "")
                                textColor: root.surfaceInk
                                textMutedColor: ColorUtils.applyAlpha(root.surfaceInk, 0.75)
                                accentColor: root.colAccent
                                bgBlockColor: ColorUtils.applyAlpha(root.surfaceInk, 0.08)
                                borderBlockColor: ColorUtils.applyAlpha(root.surfaceInk, 0.18)
                                scaleFactor: root.scaleFactor
                                baseFontSize: Math.max(12, Math.round((Appearance.font?.pixelSize?.smaller || 11) * 1.05))
                                onCopyRequested: text => copilotService.copyToClipboard(text) // copyRequested
                            }
                        }
                    }
                }

                // Floating "Scroll to bottom" button (visible when the text overflows and the user is not at the bottom)
                Rectangle {
                    anchors.right: parent.right
                    anchors.bottom: parent.bottom
                    anchors.margins: Math.round(8 * root.scaleFactor)
                    visible: answerFlick.userScrolledUp && (answerFlick.contentHeight > answerFlick.height)
                    implicitWidth: toBottomRow.implicitWidth + 12
                    implicitHeight: Math.round(22 * root.scaleFactor)
                    radius: height / 2
                    color: ColorUtils.applyAlpha(root.colAccent, toBottomHov.hovered ? 0.35 : 0.20)
                    border.width: 1
                    border.color: root.colAccent
                    z: 25

                    RowLayout {
                        id: toBottomRow
                        anchors.centerIn: parent
                        spacing: 3
                        MaterialSymbol {
                            text: "arrow_downward"
                            iconSize: 11
                            color: root.colAccent
                        }
                        StyledText {
                            text: Translation.tr("Bottom")
                            font.pixelSize: 8
                            font.weight: Font.Bold
                            color: root.colAccent
                        }
                    }
                    HoverHandler { id: toBottomHov; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        onTapped: {
                            answerFlick.contentY = Math.max(0, answerFlick.contentHeight - answerFlick.height)
                            answerFlick.userScrolledUp = false
                        }
                    }
                }
            }
        }

        // 3. Quick Prompts Bar (Chips above the input)
        Flickable {
            Layout.fillWidth: true
            visible: !root.isSettingsActive
            implicitHeight: visible ? Math.round(24 * root.scaleFactor) : 0
            contentWidth: quickPromptRow.implicitWidth
            contentHeight: height
            clip: true
            boundsBehavior: Flickable.StopAtBounds

            RowLayout {
                id: quickPromptRow
                spacing: Math.round(4 * root.scaleFactor)

                Repeater {
                    model: copilotService.quickPromptsSorted
                    delegate: Rectangle {
                        required property var modelData
                        readonly property bool isSelected: copilotService.selectedQuickPromptId === modelData.id
                        implicitHeight: Math.round(22 * root.scaleFactor)
                        implicitWidth: chipContent.implicitWidth + 12
                        radius: 11
                        color: isSelected
                            ? ColorUtils.applyAlpha(root.colAccent, 0.35)
                            : ColorUtils.applyAlpha(root.surfaceInk, qpChipHover.hovered ? 0.15 : 0.08)
                        border.width: 1
                        border.color: isSelected ? root.colAccent : ColorUtils.applyAlpha(root.surfaceInk, 0.15)

                        RowLayout {
                            id: chipContent
                            anchors.centerIn: parent
                            spacing: 4
                            MaterialSymbol {
                                text: modelData.icon || "chat_bubble"
                                iconSize: 11
                                color: isSelected ? root.colAccent : root.surfaceInk
                            }
                            StyledText {
                                text: modelData.label || "Prompt"
                                font.pixelSize: 9
                                font.weight: isSelected ? Font.Bold : Font.Normal
                                color: isSelected ? root.colAccent : root.surfaceInk
                            }
                            MaterialSymbol {
                                visible: isSelected
                                text: "close"
                                iconSize: 10
                                color: root.colAccent
                            }
                        }
                        HoverHandler { id: qpChipHover; cursorShape: Qt.PointingHandCursor }
                        TapHandler { onTapped: copilotService.toggleQuickPrompt(modelData.id) }
                    }
                }
            }
        }

        // 4. Direct Input Bar on the Desktop
        Rectangle {
            id: promptBar
            Layout.fillWidth: true
            visible: !root.isSettingsActive
            implicitHeight: visible ? Math.round(36 * root.scaleFactor) : 0
            radius: Math.round(8 * root.scaleFactor)
            color: ColorUtils.applyAlpha(
                promptInput.activeFocus ? (copilotService.isReasoning ? root.colThinking : root.colAccent) : root.surfaceInk,
                promptInput.activeFocus ? 0.16 : 0.08
            )
            border.width: 1
            border.color: ColorUtils.applyAlpha(
                promptInput.activeFocus ? (copilotService.isReasoning ? root.colThinking : root.colAccent) : root.surfaceInk,
                promptInput.activeFocus ? 0.55 : 0.15
            )

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: Math.round(10 * root.scaleFactor)
                anchors.rightMargin: Math.round(6 * root.scaleFactor)
                spacing: Math.round(8 * root.scaleFactor)

                MaterialSymbol {
                    text: copilotService.isReasoning ? "bolt" : (copilotService.isGenerating ? "hourglass_top" : "terminal")
                    iconSize: Math.round(16 * root.scaleFactor)
                    color: copilotService.isReasoning ? root.colThinking : (promptInput.activeFocus ? root.colAccent : ColorUtils.applyAlpha(root.surfaceInk, 0.5))
                }

                // Trash button to clear the context directly from the input
                Rectangle {
                    visible: copilotService.conversationHistory.length > 0 || copilotService.lastAnswer.length > 0
                    implicitWidth: Math.round(22 * root.scaleFactor)
                    implicitHeight: Math.round(22 * root.scaleFactor)
                    radius: 4
                    color: ColorUtils.applyAlpha(Appearance.colors.colError, barTrashHov.hovered ? 0.25 : 0.08)
                    border.width: 1
                    border.color: ColorUtils.applyAlpha(Appearance.colors.colError, barTrashHov.hovered ? 0.45 : 0.15)
                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: "delete_sweep"
                        iconSize: 12
                        color: Appearance.colors.colError
                    }
                    HoverHandler { id: barTrashHov; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        gesturePolicy: TapHandler.WithinBounds
                        onTapped: copilotService.clearConversation()
                    }
                }

                // Selected quick prompt badge
                Rectangle {
                    visible: copilotService.selectedQuickPrompt !== null
                    implicitHeight: 20
                    implicitWidth: selQpTxt.implicitWidth + 16
                    radius: 4
                    color: ColorUtils.applyAlpha(root.colAccent, closeQpHov.hovered ? 0.35 : 0.25)
                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 2
                        StyledText {
                            id: selQpTxt
                            text: (copilotService.selectedQuickPrompt?.label ?? "") + " :"
                            font.pixelSize: 9
                            font.weight: Font.Bold
                            color: root.colAccent
                        }
                        MaterialSymbol {
                            text: "close"
                            iconSize: 10
                            color: root.colAccent
                        }
                    }
                    HoverHandler { id: closeQpHov; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        gesturePolicy: TapHandler.WithinBounds
                        onTapped: copilotService.selectedQuickPromptId = ""
                    }
                }

                TextField {
                    id: promptInput
                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    verticalAlignment: TextInput.AlignVCenter
                    color: root.surfaceInk
                    font.pixelSize: Math.round(Appearance.font.pixelSize.normal * 0.95 * root.scaleFactor)
                    font.family: root.widgetBodyFamily
                    selectByMouse: true
                    selectionColor: root.colAccent
                    selectedTextColor: "#ffffff"
                    placeholderText: Translation.tr("Ask a question or type a system command…")
                    placeholderTextColor: ColorUtils.applyAlpha(root.surfaceInk, 0.40)
                    background: null
                    clip: true
                    activeFocusOnTab: true

                    function submit(): void {
                        const q = promptInput.text.trim()
                        if (q.length === 0 || copilotService.isGenerating) return
                        promptInput.text = ""
                        neuralCanvas.triggerBurst(neuralCanvas.width / 2, neuralCanvas.height / 2)
                        if (!birthAnimation.running) birthAnimation.restart()
                        copilotService.sendUserMessage(q)
                    }

                    onAccepted: submit()
                    Keys.onEscapePressed: promptInput.focus = false
                }

                Rectangle {
                    implicitWidth: Math.round(26 * root.scaleFactor)
                    implicitHeight: Math.round(26 * root.scaleFactor)
                    radius: Math.round(6 * root.scaleFactor)
                    color: ColorUtils.applyAlpha(
                        sendHover.hovered ? (copilotService.isGenerating ? (Appearance.colors.colError) : root.colAccent) : root.surfaceInk,
                        sendHover.hovered ? 0.28 : 0.10
                    )

                    MaterialSymbol {
                        anchors.centerIn: parent
                        text: copilotService.isGenerating ? "stop" : "arrow_upward"
                        iconSize: Math.round(15 * root.scaleFactor)
                        color: copilotService.isGenerating ? (Appearance.colors.colError) : (promptInput.text.trim().length > 0 ? root.colAccent : root.surfaceInk)
                    }

                    HoverHandler { id: sendHover; cursorShape: Qt.PointingHandCursor }
                    TapHandler {
                        gesturePolicy: TapHandler.WithinBounds
                        onTapped: {
                            if (copilotService.isGenerating) copilotService.stopGeneration()
                            else promptInput.submit()
                        }
                    }
                }
            }
        }
    }

    // ── Stop Lines & Preview Frame (Widget stop lines & Ghost Preview) ──
    Item {
        id: resizePreviewContainer
        z: 99999
        x: 0
        y: 0
        width: Math.round((root.isSizingActive ? root.previewTargetWidth : root.normalWidth) * root.scaleFactor)
        height: Math.round((root.isSizingActive ? root.previewTargetHeight : root.normalHeight) * root.scaleFactor)

        opacity: (root.isSizingActive || root._showSizeFeedback) ? 1.0 : 0.0
        visible: opacity > 0
        Behavior on opacity {
            NumberAnimation { duration: 220; easing.type: Easing.OutCubic }
        }

        // Projection ghost frame
        Rectangle {
            anchors.fill: parent
            radius: root.effectiveCornerRadius
            color: ColorUtils.applyAlpha(root.colAccent, root.isSizingActive ? 0.07 : 0.03)
            border.width: root.isSizingActive ? 1.5 : 1.0
            border.color: ColorUtils.applyAlpha(root.colAccent, root.isSizingActive ? 0.60 : 0.35)
        }

        // ── Right vertical stop line (Where the widget width will stop) ──
        Item {
            id: widthStopLine
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.topMargin: -12
            anchors.bottomMargin: -12
            width: 14
            x: parent.width - 7
            visible: root.isSizingActive && ((root._resizePreviewValues && root._resizePreviewValues.freeWidth !== undefined) || root._isResizing)

            // Accent glow
            Rectangle {
                anchors.centerIn: parent
                width: 8
                height: parent.height
                radius: 4
                color: ColorUtils.applyAlpha(root.colAccent, 0.25)
            }
            // Sharp stop line
            Rectangle {
                anchors.centerIn: parent
                width: 3
                height: parent.height
                radius: 1.5
                color: root.colAccent
            }
            // Indicator dot at the top of the stop line
            Rectangle {
                anchors.top: parent.top
                anchors.horizontalCenter: parent.horizontalCenter
                width: widthPillRow.implicitWidth + 14
                height: 20
                radius: 10
                color: ColorUtils.applyAlpha(Appearance.colors.colLayer0, 0.94)
                border.width: 1.5
                border.color: root._isSnappedW ? Appearance.colors.colSecondary : root.colAccent
                RowLayout {
                    id: widthPillRow
                    anchors.centerIn: parent
                    spacing: 4
                    MaterialSymbol {
                        text: root._isSnappedW ? "magnet" : "straighten"
                        iconSize: 11
                        color: root._isSnappedW ? Appearance.colors.colSecondary : root.colAccent
                    }
                    StyledText {
                        text: Math.round(root.previewTargetWidth) + " px"
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        color: root._isSnappedW ? Appearance.colors.colSecondary : root.surfaceInk
                    }
                }
            }
        }

        // ── Bottom horizontal stop line (Where the widget height will stop) ──
        Item {
            id: heightStopLine
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.leftMargin: -12
            anchors.rightMargin: -12
            height: 14
            y: parent.height - 7
            visible: root.isSizingActive && ((root._resizePreviewValues && root._resizePreviewValues.freeHeight !== undefined) || root._isResizing)

            // Accent glow
            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: 8
                radius: 4
                color: ColorUtils.applyAlpha(root._isSnappedH ? Appearance.colors.colSecondary : root.colAccent, 0.25)
            }
            // Sharp stop line
            Rectangle {
                anchors.centerIn: parent
                width: parent.width
                height: 3
                radius: 1.5
                color: root._isSnappedH ? Appearance.colors.colSecondary : root.colAccent
            }
            // Indicator dot to the left of the stop line
            Rectangle {
                anchors.bottom: parent.bottom
                anchors.left: parent.left
                anchors.leftMargin: 12
                width: heightPillRow.implicitWidth + 14
                height: 20
                radius: 10
                color: ColorUtils.applyAlpha(Appearance.colors.colLayer0, 0.94)
                border.width: 1.5
                border.color: root._isSnappedH ? Appearance.colors.colSecondary : root.colAccent
                RowLayout {
                    id: heightPillRow
                    anchors.centerIn: parent
                    spacing: 4
                    MaterialSymbol {
                        text: root._isSnappedH ? "magnet" : "straighten"
                        iconSize: 11
                        color: root._isSnappedH ? Appearance.colors.colSecondary : root.colAccent
                    }
                    StyledText {
                        text: Math.round(root.previewTargetHeight) + " px"
                        font.pixelSize: 9
                        font.weight: Font.Bold
                        color: root._isSnappedH ? Appearance.colors.colSecondary : root.surfaceInk
                    }
                }
            }
        }

        // Central dimensions indicator badge
        Rectangle {
            anchors.centerIn: parent
            width: previewBadgeRow.implicitWidth + 24
            height: Math.round(28 * root.scaleFactor)
            radius: height / 2
            color: ColorUtils.applyAlpha(Appearance.colors.colLayer0, 0.92)
            border.width: 1
            border.color: ColorUtils.applyAlpha(root.colAccent, 0.6)

            RowLayout {
                id: previewBadgeRow
                anchors.centerIn: parent
                spacing: 6
                MaterialSymbol {
                    text: root.isSizingActive ? "aspect_ratio" : "check"
                    iconSize: 14
                    color: root.colAccent
                }
                StyledText {
                    text: Math.round(root.isSizingActive ? root.previewTargetWidth : root.normalWidth) + " × " +
                          Math.round(root.isSizingActive ? root.previewTargetHeight : root.normalHeight) + " px"
                    font.weight: Font.Bold
                    font.pixelSize: 11
                    color: root.surfaceInk
                }
            }
        }
    }

    Component.onCompleted: {
        root._syncCommittedSizes()
    }
}

