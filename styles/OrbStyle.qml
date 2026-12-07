pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import qs.services
import qs.modules.common
import qs.modules.common.functions
import qs.modules.common.widgets
import ".."

// Orbe: a voice assistant. A ball of glass and plasma in a sphere of fine points, turning faster with the tokens, with
// the question inside; under it the answer, large; a pill to ask the next one. Once the answer is there the points
// circle the ball for a while, then it shrinks to a point of light and they line up around it. iRiS: the answer on a
// tonal card; Prism: a small orb beside the question set as a bold heading, the answer under a line of light.
Item {
    id: style
    required property var w
    readonly property var copilotService: w.copilotService
    // How the shared pages (settings, models, backends, quick prompts) dress in this style.
    readonly property var skin: ({ family: style.w.effectiveFontFamily, round: 1.0, caps: false, prefix: "" })
    readonly property color ink: style.w.surfaceInk
    readonly property real k: style.w.scaleFactor
    readonly property bool busy: style.w.widgetBusy || copilotService.isGenerating
    readonly property bool iris: style.w.designIris
    readonly property bool prism: style.w.designPrism
    // A short answer is said large; a long one reads at body size.
    function burst(): void { orb.impact(-Math.PI / 2) }
    readonly property bool shortAnswer: copilotService.lastAnswer.length > 0 && copilotService.lastAnswer.length <= 160
        && !copilotService.lastAnswer.includes("```")

    // After an answer: the points circle the bubble for `restSeconds`, then it shrinks to a tenth and they line up
    // around it. The pointer over the orb opens it again, to read the question.
    readonly property int restSeconds: Math.max(0, Math.min(300, Math.round(Number(style.w._readConfigKey("orbRest") ?? 40))))
    readonly property bool settled: !style.busy && !style.w.conversationEmpty && !demo.on
    // A look just picked shows itself at work, large, then goes back to rest.
    readonly property string picked: orb.look + orb.light
    property bool ready: false
    Timer { interval: 1500; running: true; onTriggered: style.ready = true }
    onPickedChanged: if (style.ready && !style.busy) demo.play()
    OrbDemo { id: demo }
    readonly property bool docked: style.settled && !rest.running && !orbHover.hovered
    // At rest the orb only needs its small rings: the answer takes the room it leaves.
    readonly property real restBox: 2 * (Math.max(orbBox.held * 0.075, 18 * style.k) + (Math.ceil(orb.nodeCount / 24) - 1) * 7 * style.k) + 18 * style.k
    readonly property real restRoom: style.height - pill.height - 16 * style.k - (style.prism ? Math.max(orbBox.held, style.restBox) : style.restBox)
        - (orbBox.lifts ? 0 : top.height)
    function withRest(open: real, gap: real): real { return style.dock === 0 ? open : open + (Math.max(open, style.restRoom - gap) - open) * style.dock }
    property real halo: style.settled ? 1 : 0
    property real dock: style.docked ? 1 : 0
    Behavior on halo { enabled: !style.w.animationDisabled && style.w.motionMove > 0; NumberAnimation { duration: 1100; easing.type: Easing.InOutCubic } }
    Behavior on dock { enabled: !style.w.animationDisabled && style.w.motionMove > 0; NumberAnimation { duration: style.docked ? 1400 : 500; easing.type: Easing.InOutCubic } }
    onBusyChanged: {
        demo.stop()
        wait.stop()
        style.timeLeft = 1
        if (style.busy || style.restSeconds === 0) rest.stop()
        else if (copilotService.lastAnswer.length > 0) {
            rest.restart()
            if (!style.w.animationDisabled) wait.restart()
        }
    }
    Timer { id: rest; interval: Math.max(1, style.restSeconds) * 1000; onTriggered: style.timeLeft = 1 }
    property real timeLeft: 1
    NumberAnimation { id: wait; target: style; property: "timeLeft"; from: 1; to: 0; duration: rest.interval }
    // The question goes inside the bubble when the widget is tall enough for it to be read there (from the widget's
    // own size, never the orb's: the words under the orb decide how large it is).
    readonly property bool questionInside: !style.prism
        && Math.min(style.width, style.height * 0.5 - 84 * style.k) * 0.62 >= 96 * style.k

    // The settings, and the model when the face has no room for it on its head.
    Item {
        id: top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: parent.top
        height: settingsButton.implicitHeight
        IconButton { id: settingsButton; anchors.right: parent.right; w: style.w; glyph: "settings"; tip: Translation.tr("Settings"); size: Math.round(24 * style.k); run: () => style.w.togglePanel("Settings") }
    }
    // The model, quiet: on the face's head, between the title and the status, else on the settings' row. Prism's own
    // head writes it; here it only takes the click.
    Item {
        id: model
        readonly property var head: style.w.faceHolds ? style.w.faceHead : null
        readonly property bool raised: model.head !== null && model.head.right - model.head.left >= 80 * style.k
        readonly property bool written: model.raised && model.head.fact === true
        readonly property real from: model.raised ? model.head.left - style.w.faceBodyLeft : style.prism ? 0 : settingsButton.width + 6 * style.k
        readonly property real to: model.raised ? model.head.right - style.w.faceBodyLeft : style.width - settingsButton.width - 6 * style.k
        readonly property real pad: style.iris ? Math.round(20 * style.k) : 0
        width: Math.max(0, style.prism ? model.to - model.from : Math.min(model.to - model.from, modelText.implicitWidth + model.pad))
        height: modelText.implicitHeight + Math.round(6 * style.k)
        x: Math.round(Math.max(model.from, Math.min((style.width - width) / 2, model.to - width)))
        y: Math.round((model.raised ? model.head.y - style.w.faceBodyTop : top.height / 2) - height / 2)
        // iRiS: in a tonal pill of the accent.
        Rectangle {
            visible: style.iris
            anchors.fill: parent
            radius: height / 2
            color: ColorUtils.applyAlpha(copilotService.serverOnline ? style.w.colAccent : style.w.colError, 0.16)
        }
        StyledText {
            id: modelText
            visible: !style.prism
            anchors.centerIn: parent
            width: Math.max(0, parent.width - model.pad)
            horizontalAlignment: Text.AlignHCenter
            text: (copilotService.serverOnline ? "● " : "○ ") + style.w.modelLabel
            font.pixelSize: Math.round(style.w.typeFootnote * style.k)
            font.weight: style.iris ? Font.DemiBold : Font.Normal
            color: style.iris ? (copilotService.serverOnline ? style.w.colAccent : style.w.colError)
                : modelHover.hovered ? style.w.colAccent : ColorUtils.applyAlpha(style.ink, 0.55)
            elide: Text.ElideMiddle
        }
        Caps {
            visible: style.prism && !model.written
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            w: style.w
            text: (copilotService.serverOnline ? "● " : "○ ") + style.w.modelLabel
            color: modelHover.hovered ? style.w.colAccent : ColorUtils.applyAlpha(style.ink, 0.5)
        }
        HoverHandler { id: modelHover; cursorShape: Qt.PointingHandCursor }
        TapHandler { onTapped: style.w.togglePanel("ModelSelector") }
    }

    // The orb: it fills what the words leave, never larger than half the widget.
    Item {
        id: orbBox
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: top.bottom
        // With the model on the head, the small orb goes up beside the settings key.
        readonly property bool lifts: model.raised && !style.prism
        // In a tall widget it is always there, its empty margin under the face's head: more room for the answer.
        readonly property bool high: orbBox.lifts && style.questionInside
        anchors.topMargin: orbBox.high ? -top.height - 14 * style.k * (1 - style.dock) : orbBox.lifts ? -top.height * style.dock : 0
        anchors.bottom: words.top
        anchors.bottomMargin: Math.round(6 * style.k)
        // The orb keeps its size while the box closes on it (so it does not shrink twice).
        property real held: 0
        readonly property real side: style.settled && style.dock > 0 && orbBox.held > 0 ? Math.min(orbBox.held, style.width, style.height * 0.5) : orbBox.openSide
        onOpenSideChanged: if (style.dock === 0) orbBox.held = orbBox.openSide
        readonly property real openSide: style.prism ? Math.min(Math.round(96 * style.k), Math.max(Math.round(56 * style.k), height))
            : Math.max(Math.round(70 * style.k), Math.min(width, height, style.height * 0.5))

        // Prism: the question beside the lens, as a bold heading.
        StyledText {
            visible: style.prism && copilotService.lastQuestion.length > 0
            anchors.left: orb.right
            anchors.leftMargin: Math.round(14 * style.k)
            anchors.right: parent.right
            anchors.verticalCenter: orb.verticalCenter
            textFormat: Text.PlainText
            text: copilotService.lastQuestion
            font.pixelSize: Math.round(style.w.typeTitle * style.k)
            font.weight: Font.Bold
            lineHeight: 1.1
            color: style.ink
            wrapMode: Text.Wrap
            maximumLineCount: 3
            elide: Text.ElideRight
        }

        Orb {
            id: orb
            anchors.verticalCenter: parent.verticalCenter
            anchors.horizontalCenter: style.prism ? undefined : parent.horizontalCenter
            anchors.left: style.prism ? parent.left : undefined
            width: orbBox.side
            height: orbBox.side
            k: style.k
            w: style.w
            busy: style.busy || demo.on
            demo: demo.on
            look: String(style.w._readConfigKey("orbLook") ?? "plasma")
            // The shaders need a graphics card: without one, always the light version.
            light: style.w.lowEnd || GraphicsInfo.api === GraphicsInfo.Software
            reaches: rays.reaches
            timeLeft: style.timeLeft
            z: style.prism ? -1 : 0         // a scene is as wide as the widget: behind Prism's question
            activity: demo.on ? 1 : style.busy ? Math.max(0.35, style.w.activityFactor) : style.w.activityFactor
            thinking: style.w.aiState === "thinking"
            tokensPerSecond: demo.on ? 30 : copilotService.isExternalGenerating && !copilotService.isGenerating ? 22 : copilotService.tokensPerSecond
            assemble: style.w.assemble
            halo: style.halo
            dock: style.dock
            anchored: rays.active
            hollow: style.questionInside && copilotService.lastQuestion.length > 0 ? 1 : 0
            // At rest nothing moves (one frame, no cost): only while the model works, and until the points are in place.
            running: !style.w.animationDisabled && style.visible && (style.w.neuralActive || rays.active || demo.on
                || (style.settled && !style.docked) || (style.halo > 0 && style.halo < 1) || (style.dock > 0 && style.dock < 1))
            nodeCount: Math.max(24, Math.min(style.w.lowEnd ? 24 : 96, Math.round(Number(style.w._readConfigKey("nodeCount") ?? 36))))
            colorA: style.w.aiState === "thinking" ? style.w.colThinking : style.w.colAccent
            colorB: style.w.colEdge
            ink: style.ink
            opacity: style.w.alive ? 1 : 0.45
            Behavior on colorA { enabled: !style.w.animationDisabled; ColorAnimation { duration: 600 } }
            // The question, inside the sphere: the far points pass behind it, the near ones in front.
            core: StyledText {
                visible: style.questionInside && copilotService.lastQuestion.length > 0 && opacity > 0.01
                // In the Singularity: in the shadow, over the band of light.
                readonly property bool shadowed: orb.look === "singularity"
                anchors.centerIn: parent
                anchors.verticalCenterOffset: shadowed ? -orb.width * 0.055 : 0
                width: orb.ballRadius * (shadowed ? 1.34 : 1.52)
                height: orb.ballRadius * (shadowed ? 0.70 : 1.10)
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                textFormat: Text.PlainText
                text: "« " + copilotService.lastQuestion + " »"
                font.pixelSize: Math.round(style.w.typeLabel * style.k)
                fontSizeMode: Text.Fit
                minimumPixelSize: Math.round(style.w.typeFootnote * style.k)
                font.weight: style.iris ? Font.DemiBold : Font.Medium
                color: orb.darkInside ? "white"     // literal: these orbs are dark inside, whatever the theme
                    : style.iris ? style.w.colAccent : ColorUtils.applyAlpha(style.ink, 0.9)
                wrapMode: Text.Wrap
                elide: Text.ElideRight
                // Softer while the points pass in front of it, plain once they circle outside.
                opacity: Math.max(0, 1 - 2 * style.dock) * (orb.network ? 0.62 + 0.38 * style.halo : 0.85 + 0.15 * style.halo)
                scale: 1 - 0.5 * style.dock
            }
            nudge: kick.x
            transform: Translate { x: kick.x; y: kick.y }
        }
        Item {
            anchors.centerIn: orb
            width: orb.width + (Math.min(orb.width, style.restBox) - orb.width) * style.dock
            height: width
            HoverHandler { id: orbHover }
        }
        // The web searches: the points stop, each beam leaves from its anchor and comes back to strike; the orb gives
        // under the blow.
        WebRays {
            id: rays
            z: -1
            w: style.w
            orb: orb
            x: orb.x + orb.width / 2
            y: orb.y + orb.height / 2
            searches: Math.max(demo.searches, copilotService.webSearches)
            onHit: angle => {
                orb.impact(angle)
                kick.angle = angle
                if (!style.w.animationDisabled) recoil.restart()
            }
        }
        // The answer pours out of the orb: a beam down to its frame.
        AnswerBeam {
            id: pour
            z: -1
            readonly property real start: orb.network || !orb.ownRays ? 0.31 : orb.look === "nihil" ? 0.29 : orb.synapse ? 0.385 : 0.30
            w: style.w
            flat: orb.light
            x: orb.x + orb.width / 2
            y: orb.y + orb.height / 2 + orb.width * start
            span: Math.max(0, orbBox.height + orbBox.anchors.bottomMargin - y)
            // Inside the card's round corners.
            readonly property real inset: style.iris ? 10 * style.k : 0
            frameLeft: inset - x
            frameRight: orbBox.width - inset - x
            pouring: (copilotService.isGenerating && flow.running) || (demo.pouring && copilotService.lastAnswer.length > 0)
            tokensPerSecond: copilotService.tokensPerSecond
            onLeaves: {
                orb.impact(Math.PI / 2)
                kick.angle = Math.PI / 2
                if (!style.w.animationDisabled) recoil.restart()
            }
        }
        // The text is arriving until it stops for two seconds (a search, a command).
        Timer { id: flow; interval: 2000 }
        Connections {
            target: copilotService
            function onLastAnswerChanged(): void { if (copilotService.isGenerating && copilotService.lastAnswer.length > 0) flow.restart() }
        }
        QtObject {
            id: kick
            property real angle: 0
            property real push: 0
            readonly property real x: -Math.cos(kick.angle) * kick.push
            readonly property real y: -Math.sin(kick.angle) * kick.push
        }
        SequentialAnimation {
            id: recoil
            NumberAnimation { target: kick; property: "push"; to: 7 * style.k; duration: 70; easing.type: Easing.OutQuad }
            NumberAnimation { target: kick; property: "push"; to: 0; duration: 620; easing.type: Easing.OutElastic }
        }
    }

    // The words: the question in quotes, then the answer.
    ColumnLayout {
        id: words
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: pill.top
        anchors.bottomMargin: Math.round(10 * style.k)
        spacing: Math.round(4 * style.k)
        height: Math.min(implicitHeight, style.withRest(style.height * (orbBox.high ? 0.58 : 0.5), 0))

        StyledText {
            Layout.fillWidth: true
            visible: style.w.conversationEmpty
            horizontalAlignment: style.prism ? Text.AlignLeft : Text.AlignHCenter
            text: style.w.alive ? Translation.tr("Ask me anything") : Translation.tr("No model loaded")
            font.pixelSize: Math.round(style.w.typeTitle * style.k)
            font.family: style.w.widgetTitleFamily
            font.weight: Font.DemiBold
            color: style.ink
        }
        StyledText {
            id: questionUnder
            Layout.fillWidth: true
            visible: copilotService.lastQuestion.length > 0 && !style.prism && !style.questionInside
            horizontalAlignment: Text.AlignHCenter
            textFormat: Text.PlainText
            text: "« " + copilotService.lastQuestion + " »"
            font.pixelSize: Math.round(style.w.typeMeta * style.k)
            font.weight: style.iris ? Font.DemiBold : Font.Normal
            color: style.iris ? style.w.colAccent : ColorUtils.applyAlpha(style.ink, 0.55)
            elide: Text.ElideRight
            maximumLineCount: 2
            wrapMode: Text.Wrap
        }
        StyledText {
            Layout.fillWidth: true
            visible: style.shortAnswer
            horizontalAlignment: style.prism ? Text.AlignLeft : Text.AlignHCenter
            text: copilotService.lastAnswer
            font.pixelSize: Math.round(style.w.typeTitle * style.k)
            font.family: style.w.widgetTitleFamily
            font.weight: Font.DemiBold
            color: style.ink
            wrapMode: Text.Wrap
        }
        // A long answer: on a tonal card in iRiS, under a line of light in Prism.
        Rectangle {
            id: answerCard
            readonly property real padX: style.iris ? Math.round(12 * style.k) : 0
            readonly property real padLeft: style.prism ? Math.round(12 * style.k) : answerCard.padX
            readonly property real padY: style.iris ? Math.round(10 * style.k) : 0
            Layout.fillWidth: true
            Layout.preferredHeight: Math.min(longText.implicitHeight, style.withRest(style.height * (orbBox.high ? 0.5 : 0.42),
                2 * answerCard.padY + (questionUnder.visible ? questionUnder.implicitHeight + words.spacing : 0))) + 2 * answerCard.padY
            visible: !style.shortAnswer && copilotService.lastAnswer.length > 0
            radius: Math.round(18 * style.k)
            color: style.iris ? ColorUtils.applyAlpha(style.ink, 0.05) : "transparent"
            Beam {
                visible: style.prism
                w: style.w
                anchors.left: parent.left
                anchors.top: parent.top
                anchors.bottom: parent.bottom
            }
            Flickable {
                id: longAnswer
                anchors.fill: parent
                anchors.leftMargin: answerCard.padLeft
                anchors.rightMargin: answerCard.padX
                anchors.topMargin: answerCard.padY
                anchors.bottomMargin: answerCard.padY
                clip: true
                contentWidth: width
                contentHeight: longText.implicitHeight
                boundsBehavior: Flickable.StopAtBounds
                // Text scrolled past an edge melts away there instead of being cut; a layer only while it overflows.
                layer.enabled: contentHeight > height + 1
                layer.smooth: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: edgeMask
                    maskThresholdMin: 0.5
                    maskSpreadAtMin: 1
                }
                // As the card grows or closes, the last line shown stays where it is: the text before it comes into view.
                property real shownHeight: 0
                onHeightChanged: {
                    contentY = Math.max(0, Math.min(contentHeight - height, contentY + shownHeight - height))
                    shownHeight = height
                }
                onContentHeightChanged: if (copilotService.isGenerating) contentY = Math.max(0, contentHeight - height)
                AnswerText {
                    id: longText
                    w: style.w
                    width: longAnswer.width
                    markdownText: copilotService.lastAnswer
                }
            }
            // What the mask keeps: everything but the edges that have more text behind them.
            Item {
                id: edgeMask
                anchors.fill: longAnswer
                visible: false
                layer.enabled: longAnswer.layer.enabled
                readonly property real reach: Math.min(0.4, 44 * style.k / Math.max(1, height))
                property real above: longAnswer.contentY > 2 ? 1 : 0
                property real below: longAnswer.contentY < longAnswer.contentHeight - longAnswer.height - 2 ? 1 : 0
                Behavior on above { NumberAnimation { duration: style.w.motionFast } }
                Behavior on below { NumberAnimation { duration: style.w.motionFast } }
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0; color: Qt.rgba(0, 0, 0, 1 - edgeMask.above) } // literal: a mask, only its alpha counts
                        GradientStop { position: edgeMask.reach; color: "black" }
                        GradientStop { position: 1 - edgeMask.reach; color: "black" }
                        GradientStop { position: 1; color: Qt.rgba(0, 0, 0, 1 - edgeMask.below) } // literal: a mask, only its alpha counts
                    }
                }
            }
        }
        WaitingLabel {
            Layout.alignment: style.prism ? Qt.AlignLeft : Qt.AlignHCenter
            visible: style.w.awaitingAnswer
            w: style.w
            family: style.w.widgetTitleFamily
            pixelSize: Math.round(style.w.typeTitle * style.k)
        }
        CommandNotices { w: style.w; Layout.fillWidth: true }
    }

    // The pill.
    Rectangle {
        id: pill
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: Math.round((style.w.designed ? 40 : 38) * style.k)
        radius: style.prism ? 0 : height / 2
        color: style.prism ? "transparent" : ColorUtils.applyAlpha(style.ink, style.iris ? 0.06 : 0.07)
        border.width: style.w.designed ? 0 : 1
        border.color: ColorUtils.applyAlpha(field.field.activeFocus ? style.w.colAccent : style.ink, field.field.activeFocus ? 0.55 : 0.12)
        Rectangle {
            visible: style.prism
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 1
            color: field.field.activeFocus ? ColorUtils.applyAlpha(style.w.colAccent, 0.7) : ColorUtils.applyAlpha(style.ink, 0.16)
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: style.prism ? 0 : Math.round(16 * style.k)
            anchors.rightMargin: style.prism ? 0 : Math.round((style.iris ? 3 : 6) * style.k)
            anchors.bottomMargin: style.prism ? Math.round(4 * style.k) : 0
            spacing: Math.round(8 * style.k)
            PromptField {
                id: field
                w: style.w
                Layout.fillWidth: true
                Layout.fillHeight: true
                placeholder: Translation.tr("Ask something…")
            }
            SendKey {
                visible: style.w.designed
                w: style.w
                ready: !field.empty
                send: () => field.submit()
            }
            Rectangle {
                visible: !style.w.designed
                Layout.preferredWidth: Math.round(28 * style.k)
                Layout.preferredHeight: Layout.preferredWidth
                radius: width / 2
                color: copilotService.isGenerating ? ColorUtils.applyAlpha(style.w.colError, 0.85)
                    : field.empty ? ColorUtils.applyAlpha(style.ink, 0.10) : style.w.colAccent
                MaterialSymbol {
                    anchors.centerIn: parent
                    text: copilotService.isGenerating ? "stop" : "arrow_upward"
                    iconSize: Math.round(16 * style.k)
                    color: copilotService.isGenerating || !field.empty
                        ? ColorUtils.ensureReadable(Appearance.colors.colOnPrimary, copilotService.isGenerating ? style.w.colError : style.w.colAccent, 4.5)
                        : ColorUtils.applyAlpha(style.ink, 0.5)
                }
                HoverHandler { cursorShape: Qt.PointingHandCursor }
                TapHandler { onTapped: copilotService.isGenerating ? copilotService.stopGeneration() : field.submit() }
            }
        }
    }
}
