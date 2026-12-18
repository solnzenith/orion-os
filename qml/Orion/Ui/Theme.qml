pragma Singleton
import QtQuick
import Orion.Core

QtObject {
    readonly property var s: Sys.settings
    readonly property bool dark: s.dark === undefined ? true : s.dark
    readonly property bool motion: s.animations === undefined ? true : s.animations

    // Accents are named after Orion's stars.
    readonly property var accents: [
        { id: "rigel",      name: "Rigel",      color: "#4cb4ff" },
        { id: "betelgeuse", name: "Betelgeuse", color: "#ff8552" },
                { id: "nebula",     name: "Nebula",     color: "#ec7fb4" },
        { id: "bellatrix",  name: "Bellatrix",  color: "#5fcdbd" },
        { id: "saiph",      name: "Saiph",      color: "#b29bff" },
        { id: "meissa",     name: "Meissa",     color: "#e9c46a" }
    ]
    readonly property color accent: {
        for (let i = 0; i < accents.length; i++) if (accents[i].id === s.accent) return accents[i].color
        return accents[0].color
    }
    readonly property color accentInk: "#0b1320"
    readonly property color accentText: dark ? Qt.lighter(accent, 1.12) : Qt.darker(accent, 1.65)

    readonly property color bg:      dark ? "#15171c" : "#f3f4f6"
    readonly property color side:    dark ? "#1b1e24" : "#e8eaed"
    readonly property color surface: dark ? "#1f2229" : "#ffffff"
    readonly property color raised:  dark ? "#292d36" : "#ffffff"
    readonly property color glass:   dark ? "#f21a1d23" : "#f7f6f7f9"
    readonly property color field:   dark ? "#101216" : "#ffffff"
    readonly property color hover:   dark ? "#12ffffff" : "#0d000000"
    readonly property color press:   dark ? "#1fffffff" : "#17000000"
    readonly property color line:    dark ? "#17ffffff" : "#1a000000"
    readonly property color edge:    dark ? "#2bffffff" : "#24000000"
    readonly property color text:    dark ? "#eceef2" : "#1a1d24"
    readonly property color dim:     dark ? "#a0a7b4" : "#59606d"
    readonly property color faint:   dark ? "#7c8390" : "#737a87"
    readonly property color good:    dark ? "#6fd08c" : "#1f8a4c"
    readonly property color warn:    dark ? "#f2c14e" : "#a86a00"
    readonly property color bad:     dark ? "#ff6b6b" : "#c93434"

    readonly property string font: "Inter"
    readonly property string mono: "JetBrains Mono"
    readonly property int radius: 12
    readonly property int small: 8

    readonly property int fast: motion ? 120 : 0
    readonly property int normal: motion ? 210 : 0
    readonly property int slow: motion ? 360 : 0

    function tint(c, a) { return Qt.rgba(c.r, c.g, c.b, a) }
    function clock(d) { return s.clock24 ? Qt.formatTime(d, "HH:mm") : (d.getHours() + 11) % 12 + 1 + Qt.formatTime(d, ":mm") }
    function size(b) {
        if (!b) return "0 B"
        const u = ["B", "KB", "MB", "GB", "TB"]
        const i = Math.min(4, Math.floor(Math.log(b) / Math.log(1024)))
        const v = b / Math.pow(1024, i)
        return (v >= 100 || i === 0 ? Math.round(v) : v.toFixed(1)) + " " + u[i]
    }
}
