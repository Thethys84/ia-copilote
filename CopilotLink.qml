pragma Singleton

import QtQuick

// What the widget in orb-widget/ follows: the IA Copilote at work, else the last one that was (there is one on each
// screen), else any.
QtObject {
    id: link
    property var widgets: []
    property var last: null
    readonly property var source: link.widgets.find(w => w.widgetBusy) ?? (link.widgets.includes(link.last) ? link.last : link.widgets[0] ?? null)
    function join(widget: var): void { link.widgets = link.widgets.concat([widget]) }
    function leave(widget: var): void {
        if (link.last === widget) link.last = null
        link.widgets = link.widgets.filter(w => w !== widget)
    }
}
