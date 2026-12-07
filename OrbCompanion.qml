import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import qs.modules.common
import qs.modules.shared.background.widgets

// "Orb on the desktop": shows or hides the second widget, kept in orb-widget/. iNiR finds one widget per folder, so the
// first time a link to it is added beside this widget's own folder. Shown or removed from the widget manager, the switch follows.
Item {
    id: companion

    readonly property string orbId: "ia-copilote-orb"
    readonly property bool wanted: {
        void Config.revision
        return CustomWidgets.getConfigValue("ia-copilote", "desktopOrb", false) === true
    }
    readonly property bool listed: CustomWidgets.ready && CustomWidgets.widgets.some(w => w.id === companion.orbId)
    readonly property bool shown: {
        void Config.revision
        return companion.listed && DesktopWidgetLayout.effectiveEnabled("custom." + companion.orbId, false)
    }
    property bool ready: false

    onWantedChanged: {
        if (!companion.ready || companion.wanted === companion.shown) return
        if (companion.listed) DesktopWidgetLayout.setGloballyEnabled("custom." + companion.orbId, companion.wanted)
        else if (companion.wanted && !link.running) link.running = true
    }
    onShownChanged: follow.restart()
    // Late enough for a reload of the widgets (none is listed for a moment) to have replaced this one.
    Timer {
        id: follow
        interval: 1500
        running: true
        onTriggered: {
            if (!CustomWidgets.ready || link.running) return
            companion.ready = true
            if (companion.wanted !== companion.shown) CustomWidgets.setConfigValue("ia-copilote", "desktopOrb", companion.shown)
        }
    }
    Process {
        id: link
        command: ["sh", "-c", 'cd "$1" && [ -f ia-copilote/orb-widget/widget.json ] && { [ ! -e "$2" ] || [ -L "$2" ]; } && ln -sfn ia-copilote/orb-widget "$2"',
            "sh", CustomWidgets.widgetsDir, companion.orbId]
        onExited: code => {
            if (code !== 0) { follow.restart(); return }
            DesktopWidgetLayout.setGloballyEnabled("custom." + companion.orbId, true)
            CustomWidgets.reload()
        }
    }
}
