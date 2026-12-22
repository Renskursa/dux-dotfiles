pragma Singleton

import QtQuick

// The AI tools that sessions.py can read and open.py can open.
QtObject {
    readonly property var all: [
        { key: "claude", name: "Claude", label: "Claude Code", on: true },
        { key: "codex", name: "Codex", label: "Codex", on: false },
        { key: "agy", name: "agy", label: "Antigravity (agy)", on: false },
        { key: "opencode", name: "OpenCode", label: "OpenCode", on: false },
        { key: "ollama", name: "Ollama", label: "Ollama", on: false, note: "Models that are loaded right now" }
    ]
}
