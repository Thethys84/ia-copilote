import QtQuick
import Quickshell
import Quickshell.Io

// What the model borrows from the user's servers: web search, the tools of MCP servers, and the skills of the active
// Open WebUI backend. Kept in one private file; asked through scripts/ai/iris_ai_web.py.
Item {
    id: tools

    property var backend: null              // the active backend
    property string saveScript: ""
    readonly property string _file: Quickshell.env("HOME") + "/.config/inir/iris-ai-web.json"
    readonly property string _script: Qt.resolvedUrl("scripts/ai/iris_ai_web.py").toString().replace(/^file:\/\//, "")

    // { id, name, url, key, on, kind, tools }. kind, from the last test that worked: "tools" (searches and reads pages),
    // "searxng", "mcp", "openapi" (these two bring their own `tools`).
    property var servers: []
    property bool skillsOn: true
    // The ids the widget leaves aside, for each backend (two may have a skill of the same name); the server keeps them on.
    property var skillsOffBy: ({})
    readonly property var skillsOff: tools.skillsOffBy[tools.backend?.id ?? ""] ?? []

    readonly property bool hasSkills: tools.backend?.type === "openwebui"
    property var skills: []
    property string skillsError: ""
    property var errors: ({})               // server id -> what went wrong at the last test
    readonly property bool checking: check.running
    signal skillAdded(error: string)

    function saveServer(id: string, name: string, url: string, key: string): void {
        const clean = url.trim().replace(/\/+$/, "")
        const old = tools.servers.find(s => s.id === id)
        const same = old && old.url === clean && old.key === key.trim()
        const entry = {
            id: old?.id ?? "srv_" + Date.now().toString(36), name: name.trim() || clean.replace(/^https?:\/\//, ""), url: clean, key: key.trim(),
            on: old?.on ?? true, kind: same ? old.kind : "", tools: same ? old.tools : []
        }
        tools.servers = old ? tools.servers.map(s => s.id === id ? entry : s) : [...tools.servers, entry]
        tools._save()
        tools.refresh()
    }
    function removeServer(id: string): void {
        tools.servers = tools.servers.filter(s => s.id !== id)
        tools._save()
    }
    function setServerOn(id: string, on: bool): void {
        tools.servers = tools.servers.map(s => s.id === id ? Object.assign({}, s, { on: on }) : s)
        tools._save()
    }
    function setSkillsOn(on: bool): void {
        tools.skillsOn = on
        tools._save()
    }
    function setSkillOn(id: string, on: bool): void {
        if (!tools.backend) return
        const others = tools.skillsOff.filter(s => s !== id)
        tools.skillsOffBy = Object.assign({}, tools.skillsOffBy, { [tools.backend.id]: on ? others : [...others, id] })
        tools._save()
    }
    function addSkill(name: string, description: string, content: string): void {
        tools._newSkill = { name: name, description: description, content: content }
        tools.refresh()
    }
    function _save(): void {
        saver.save(["python3", "-c", tools.saveScript, tools._file],
            JSON.stringify({ servers: tools.servers, skills: tools.skillsOn, skillsOff: tools.skillsOffBy }))
    }

    // Asks every server what it offers. One asked meanwhile goes next.
    property var _newSkill: null
    property bool _again: false
    function refresh(): void {
        if (check.running) { tools._again = true; return }
        if (!tools.hasSkills) tools.skills = []
        check.skill = tools.hasSkills ? tools._newSkill : null
        tools._newSkill = null
        if (tools.servers.length === 0 && !tools.hasSkills) return
        check.asked = tools.servers.map(s => s.id + "\n" + s.url + "\n" + s.key)
        check.askedBackend = tools.backend?.id ?? ""
        check.save(["python3", "-B", tools._script], JSON.stringify({
            servers: tools.servers.map(s => ({ id: s.id, url: s.url, key: s.key })),
            backend: tools.hasSkills ? { url: tools.backend.url, key: tools.backend.apiKey } : null,
            skill: check.skill
        }))
    }
    function _take(state: var): void {
        const errors = {}
        let changed = false
        const next = tools.servers.map(s => {
            const found = state.servers.find(f => f.id === s.id)
            // Changed since it was asked, or off for now: it keeps what it was.
            if (!found || !check.asked.includes(s.id + "\n" + s.url + "\n" + s.key)) return s
            if (found.error.length > 0) { errors[s.id] = found.error; return s }
            if (found.kind === s.kind && JSON.stringify(found.tools) === JSON.stringify(s.tools)) return s
            changed = true
            return Object.assign({}, s, { kind: found.kind, tools: found.tools })
        })
        tools.errors = errors
        if (changed) {
            tools.servers = next
            tools._save()
        }
        if (state.skills && check.askedBackend === (tools.backend?.id ?? "")) {
            tools.skills = state.skills.items
            tools.skillsError = state.skills.error
        }
    }

    SaveProcess { id: saver }
    SaveProcess {
        id: check
        property var asked: []
        property string askedBackend: ""
        property var skill: null
        stdout: StdioCollector {
            onStreamFinished: {
                let state = null
                try { state = JSON.parse(this.text) } catch (e) {}
                if (state) tools._take(state)
                if (check.skill) tools.skillAdded(state ? state.skillError : "?")
                check.skill = null
            }
        }
        onRunningChanged: if (!check.running && tools._again) {
            tools._again = false
            Qt.callLater(tools.refresh)
        }
    }
    // Watched: the widget of another screen writes it too.
    FileView {
        path: tools._file
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            if (saver.running) return
            try {
                const kept = JSON.parse(text())
                const list = kept.servers ?? (kept.url ? [{ id: "web", name: "Web", url: kept.url, key: kept.key ?? "", on: true, kind: kept.kind ?? "", tools: [] }] : [])
                if (JSON.stringify(list) !== JSON.stringify(tools.servers)) tools.servers = list
                tools.skillsOn = kept.skills !== false
                tools.skillsOffBy = kept.skillsOff && !Array.isArray(kept.skillsOff) ? kept.skillsOff : {}
            } catch (e) {}
        }
    }
}
