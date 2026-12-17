import QtQuick
import QtQuick.Shapes

Item {
    id: root
    property string name: ""
    property color color: Theme.text
    property real stroke: 1.8
    property real size: 18
    implicitWidth: size
    implicitHeight: size

    readonly property var paths: ({
        search: "M11 4a7 7 0 1 0 0 14a7 7 0 1 0 0-14M16 16l4.5 4.5",
        close: "M6 6l12 12M18 6L6 18",
        minus: "M5 12h14",
        plus: "M12 5v14M5 12h14",
        square: "M7 5h10a2 2 0 0 1 2 2v10a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2V7a2 2 0 0 1 2-2z",
        circle: "M12 4.5a7.5 7.5 0 1 0 0 15a7.5 7.5 0 1 0 0-15",
        check: "M5 12.5l4.5 4.5L19 7.5",
        left: "M14.5 6l-6 6l6 6", right: "M9.5 6l6 6l-6 6",
        up: "M6 14.5l6-6l6 6", down: "M6 9.5l6 6l6-6",
        arrowup: "M12 19V5M6 11l6-6l6 6",
        wifi: "M3 9.5a13 13 0 0 1 18 0M6.2 13a8.5 8.5 0 0 1 11.6 0M9.3 16.3a4 4 0 0 1 5.4 0M12 19.5v.01",
        wifi0: "M3 9.5a13 13 0 0 1 18 0M6.2 13a8.5 8.5 0 0 1 11.6 0M12 19.5v.01M4 4l16 16",
        ethernet: "M5 5h14v10h-3v4H8v-4H5zM9 5v4M12 5v4M15 5v4",
        bluetooth: "M7 7.5l10 9L12 21V3l5 4.5l-10 9",
        volume: "M4 9.5v5h3.5L12 18.5v-13L7.5 9.5zM15.5 9a4.2 4.2 0 0 1 0 6M18 6.2a8 8 0 0 1 0 11.6",
        volume1: "M4 9.5v5h3.5L12 18.5v-13L7.5 9.5zM15.5 9a4.2 4.2 0 0 1 0 6",
        mute: "M4 9.5v5h3.5L12 18.5v-13L7.5 9.5zM16 9.5l5 5M21 9.5l-5 5",
        sun: "M12 8a4 4 0 1 0 0 8a4 4 0 1 0 0-8M12 2.5v2M12 19.5v2M2.5 12h2M19.5 12h2M5.3 5.3l1.4 1.4M17.3 17.3l1.4 1.4M5.3 18.7l1.4-1.4M17.3 6.7l1.4-1.4",
        moon: "M20 14.5A8.5 8.5 0 0 1 9.5 4a8.5 8.5 0 1 0 10.5 10.5z",
        night: "M12 3a9 9 0 1 0 0 18a9 9 0 1 0 0-18M12 3v18M12 8h8M12 12h9M12 16h8",
        bell: "M6 10a6 6 0 0 1 12 0c0 5 2 6.5 2 6.5H4S6 15 6 10M10 20a2.2 2.2 0 0 0 4 0",
        belloff: "M8 5.5A6 6 0 0 1 18 10c0 2.2.4 3.8.9 4.9M16 16.5H4S6 15 6 10c0-.6.1-1.2.2-1.7M10 20a2.2 2.2 0 0 0 4 0M4 4l16 16",
        power: "M12 3v8M7 6.5a8 8 0 1 0 10 0",
        restart: "M19.5 12a7.5 7.5 0 1 1-2.2-5.3L20 9.4M20 4.5v5h-5",
        lock: "M6 11h12v9H6zM8.5 11V8a3.5 3.5 0 0 1 7 0v3",
        logout: "M14 4h4a2 2 0 0 1 2 2v12a2 2 0 0 1-2 2h-4M10 8l-4 4l4 4M6 12h9",
        sleep: "M4 6h7l-7 8h7M14 12h6l-6 7h6",
        user: "M12 4a4 4 0 1 0 0 8a4 4 0 1 0 0-8M4.5 20.5c.8-4 4-6 7.5-6s6.7 2 7.5 6",
        gear: "M12 9a3 3 0 1 0 0 6a3 3 0 1 0 0-6M10.3 3h3.4l.5 2.5l1.9 1.1l2.4-.9l1.7 2.9l-1.9 1.7v2.3l1.9 1.7l-1.7 2.9l-2.4-.9l-1.9 1.1l-.5 2.6h-3.4l-.5-2.6l-1.9-1.1l-2.4.9l-1.7-2.9l1.9-1.7v-2.3L3.8 8.6l1.7-2.9l2.4.9l1.9-1.1z",
        folder: "M3.5 7a2 2 0 0 1 2-2h4l2 2.5h7a2 2 0 0 1 2 2V17a2 2 0 0 1-2 2h-13a2 2 0 0 1-2-2z",
        file: "M7 3.5h7L18.5 8v10.5a2 2 0 0 1-2 2H7a2 2 0 0 1-2-2v-13a2 2 0 0 1 2-2zM13.5 3.5V8.5h5",
        home: "M4 11l8-7l8 7v8a1.5 1.5 0 0 1-1.5 1.5H15v-6H9v6H5.5A1.5 1.5 0 0 1 4 19z",
        download: "M12 4v11M7 10.5l5 5l5-5M5 20h14",
        desktop: "M4 5h16v11H4zM9 20h6M12 16v4",
        image: "M5 4.5h14a1.5 1.5 0 0 1 1.5 1.5v12a1.5 1.5 0 0 1-1.5 1.5H5A1.5 1.5 0 0 1 3.5 18V6A1.5 1.5 0 0 1 5 4.5zM8.5 8a1.5 1.5 0 1 0 0 3a1.5 1.5 0 1 0 0-3M4 17l5-4.5l3.5 3l3.5-3.5l4.5 4",
        music: "M9 18V6l11-2v12M6.5 15.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5M17.5 13.5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5",
        video: "M4 6.5h10.5a1.5 1.5 0 0 1 1.5 1.5v8a1.5 1.5 0 0 1-1.5 1.5H4A1.5 1.5 0 0 1 2.5 16V8A1.5 1.5 0 0 1 4 6.5zM16 10.5l5.5-3v9l-5.5-3",
        trash: "M4.5 7h15M9.5 7V4.5h5V7M6.5 7l.8 12.5h9.4L17.5 7M10 10.5v5.5M14 10.5v5.5",
        drive: "M4.5 14.5L7 5.5h10l2.5 9M4.5 14.5h15v4h-15zM16 16.5v.01",
        copy: "M9 9h9.5v10.5H9zM6 15H5V4.5h9.5V6",
        cut: "M6.5 5a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5M6.5 14a2.5 2.5 0 1 0 0 5a2.5 2.5 0 1 0 0-5M8.7 8.7L20 18M8.7 15.3L20 6",
        paste: "M8.5 5H6v15h12V5h-2.5M9 3.5h6v3H9z",
        edit: "M4.5 19.5l1-4.5L16 4.5l3.5 3.5L9 18.5z",
        grid: "M4.5 4.5h6v6h-6zM13.5 4.5h6v6h-6zM4.5 13.5h6v6h-6zM13.5 13.5h6v6h-6z",
        rows: "M4 6.5h16M4 12h16M4 17.5h16",
        more: "M6 12v.01M12 12v.01M18 12v.01",
        star: "M12 3.5l2.6 5.4l5.9.8l-4.3 4.1l1 5.9L12 16.9l-5.2 2.8l1-5.9L3.5 9.7l5.9-.8z",
        bag: "M5 8h14l1 12H4zM8.5 10.5V7a3.5 3.5 0 0 1 7 0v3.5",
        info: "M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17M12 11v5.5M12 7.8v.01",
        alert: "M12 4L2.8 19.5h18.4zM12 10v4.5M12 17v.01",
        globe: "M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17M3.5 12h17M12 3.5c-5 5-5 12 0 17M12 3.5c5 5 5 12 0 17",
        phone: "M8 3h8a1.5 1.5 0 0 1 1.5 1.5v15A1.5 1.5 0 0 1 16 21H8a1.5 1.5 0 0 1-1.5-1.5v-15A1.5 1.5 0 0 1 8 3zM11 18h2",
        window: "M4 5h16v14H4zM4 9h16",
        terminal: "M4 5h16v14H4zM7.5 9.5l3 2.5l-3 2.5M12.5 15h4",
        code: "M8.5 7l-5 5l5 5M15.5 7l5 5l-5 5M13.5 5l-3 14",
        cpu: "M7 7h10v10H7zM10 3.5V7M14 3.5V7M10 17v3.5M14 17v3.5M3.5 10H7M3.5 14H7M17 10h3.5M17 14h3.5",
        chart: "M4 19h16M6.5 16V11M11 16V6M15.5 16v-7M19.5 16V8",
        palette: "M12 3.5a8.5 8.5 0 1 0 0 17c1.5 0 2-1 1.6-2c-.6-1.6.4-2.5 1.9-2.5h2c2 0 3-1.5 3-4c0-5-4-8.5-8.5-8.5zM8 12v.01M9.5 8v.01M14.5 8v.01",
        keyboard: "M3 7h18v10H3zM6.5 10.5v.01M10 10.5v.01M14 10.5v.01M17.5 10.5v.01M8 14h8",
        mouse: "M12 3.5a5 5 0 0 1 5 5v7a5 5 0 0 1-10 0v-7a5 5 0 0 1 5-5zM12 7v3",
        update: "M4.5 12a7.5 7.5 0 0 1 13-5l2 2M19.5 4.5V9H15M19.5 12a7.5 7.5 0 0 1-13 5l-2-2M4.5 19.5V15H9",
        clock: "M12 3.5a8.5 8.5 0 1 0 0 17a8.5 8.5 0 1 0 0-17M12 7.5V12l3 2",
        calendar: "M4.5 6h15v14h-15zM4.5 10h15M8.5 3.5V7M15.5 3.5V7",
        play: "M7 4.5l12 7.5l-12 7.5z", pause: "M8 5v14M16 5v14",
        prev: "M18 5L8 12l10 7zM6 5v14", next: "M6 5l10 7l-10 7zM18 5v14",
        stop: "M6.5 6.5h11v11h-11z",
        undo: "M8 5L4 9l4 4M4 9h10a5.5 5.5 0 0 1 0 11h-3", redo: "M16 5l4 4l-4 4M20 9H10a5.5 5.5 0 0 0 0 11h3",
        save: "M5 4.5h11.5L19.5 8v11.5H5zM8.5 4.5v4.5H15V4.5M8.5 19.5v-6h7v6",
        pin: "M9 4h6l-.8 6l3.3 3.5h-11L9.8 10zM12 13.5V20.5",
        leaf: "M5 19C4 10 9 5 20 4.5C20 15 15 20 7.5 17M5 19.5c1-4.5 4-7.5 8.5-9.5",
        camera: "M4 8h3.5l1.5-2.5h6L16.5 8H20v11H4zM12 10a3.3 3.3 0 1 0 0 6.6a3.3 3.3 0 1 0 0-6.6",
        crop: "M7 3v14h14M3 7h14v14",
        rotate: "M19 9a7.5 7.5 0 1 0 .5 5M19.5 4v5h-5",
        zoomin: "M11 4a7 7 0 1 0 0 14a7 7 0 1 0 0-14M16 16l4.5 4.5M11 8v6M8 11h6",
        zoomout: "M11 4a7 7 0 1 0 0 14a7 7 0 1 0 0-14M16 16l4.5 4.5M8 11h6",
        brush: "M19.5 4.5c-5 2-9 6-10.5 9l1.5 1.5c3-1.5 7-5.5 9-10.5zM8.5 14.5c-3 0-2.5 4-5 5c3 1.5 7 .5 6.5-3.5",
        eraser: "M8 19.5L3.5 15L14 4.5l6 6l-9 9zM8 19.5h12M9 9.5l6 6"
    })

    Shape {
        width: 24; height: 24
        anchors.centerIn: parent
        scale: root.size / 24
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: root.color
            strokeWidth: root.stroke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: root.paths[root.name] || "" }
        }
    }
}
