pragma Singleton

import QtQuick
import qs.services

// Where the scripts and the shaders are. iNiR loads a widget through a folder of links that it makes again at each reload,
// and its Settings window, another process, can delete the one in use: they are read from the widget's own folder.
QtObject {
    id: files
    readonly property string _here: Qt.resolvedUrl(".").toString()
    readonly property string root: {
        const id = files._here.match(/\/widget-loads\/[^\/]+\/([^\/]+)\//)?.[1]
        return id ? "file://" + CustomWidgets.widgetsDir + "/" + id + "/" : files._here
    }
    function url(file: string): string { return files.root + file }
    function path(file: string): string { return decodeURIComponent(files.url(file).replace(/^file:\/\//, "")) }
}
