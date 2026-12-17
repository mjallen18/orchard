pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Io
import "bar"
import "lib/wallpaper.js" as W

// Desktop background: Bing picture of the day, refreshed every few hours.
// Until (or unless) it loads, the plain fallback colour shows. When
// ORCHARD_WALLPAPER names a file, that file is shown instead and nothing
// is fetched (home-manager's programs.orchard.wallpaper). A choice made in
// System Settings (desktopState.wallpaper) wins over both.
PanelWindow {
    id: root

    property url imageUrl: ""
    // Brightness of the wallpaper strip under the bar; -1 until measured.
    property real barLuminance: -1
    readonly property bool barTextDark: W.barTextDark(barLuminance)
    // How busy that strip is; -1 until measured. Busy: the bar gets a backdrop.
    property real barTexture: -1
    readonly property bool barBackdrop: W.barNeedsBackdrop(barTexture)
    // Same for the strip under the Dock (dots, divider go dark over it).
    property real dockLuminance: -1
    readonly property bool dockInkDark: W.barTextDark(dockLuminance)

    color: Tokens.wallpaperFallback
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "orchard-wallpaper"
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }

    // Right-click on the desktop: Change Wallpaper…, Open Desktop Folder.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.RightButton
        onClicked: mouse => desktopMenu.showAt(mouse.x, mouse.y)
    }
    DesktopMenu {
        id: desktopMenu
        screen: root.screen
    }

    readonly property string configured: Quickshell.env("ORCHARD_WALLPAPER") ?? ""
    property var desktopState: null
    // {bing, path}: what to show now.
    readonly property var shown: W.effective(root.desktopState ? root.desktopState.wallpaper : "", root.configured)

    function apply() {
        if (root.shown.bing) {
            // The last saved picture stands in until the fetch answers.
            root.imageUrl = "file://" + root.stateDir + "/wallpaper.jpg";
            root.fetch();
        } else {
            root.imageUrl = "file://" + root.shown.path;
        }
    }

    onShownChanged: apply()

    function fetch() {
        if (!root.shown.bing)
            return;
        const xhr = new XMLHttpRequest();
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE || xhr.status !== 200)
                return;
            const next = W.bingImageUrl(xhr.responseText);
            if (next)
                root.imageUrl = next;
        };
        xhr.open("GET", "https://www.bing.com/HPImageArchive.aspx?format=js&idx=0&n=1");
        xhr.send();
    }

    // The lock screen never fetches: it reads the last picture saved here.
    readonly property string stateDir: Quickshell.env("HOME") + "/.local/state/orchard"
    property url savedUrl: ""

    // Fetches the loaded picture's bytes and writes them atomically to
    // wallpaper.jpg. Every failure is silent: the lock shows its fallback.
    function save() {
        const url = root.imageUrl;
        if (!root.shown.bing || url === "" || url === root.savedUrl || String(url).indexOf("file:") === 0)
            return;
        const xhr = new XMLHttpRequest();
        xhr.responseType = "arraybuffer";
        xhr.onreadystatechange = () => {
            if (xhr.readyState !== XMLHttpRequest.DONE || xhr.status !== 200 || !xhr.response)
                return;
            if (url !== root.imageUrl)
                return;
            root.savedUrl = url;
            mkdir.pending = xhr.response;
            mkdir.running = true;
        };
        xhr.open("GET", url);
        xhr.send();
    }

    Process {
        id: mkdir
        property var pending: null
        command: ["mkdir", "-p", root.stateDir]
        onExited: if (pending) {
            file.setData(pending);
            pending = null;
        }
    }

    FileView {
        id: file
        path: root.stateDir + "/wallpaper.jpg"
        atomicWrites: true
        printErrors: false
    }

    Component.onCompleted: apply()

    Timer {
        interval: Tokens.wallpaperRefreshMs
        running: root.shown.bing
        repeat: true
        onTriggered: root.fetch()
    }

    // Draws the whole picture tiny (at its own aspect, taken from the decoded
    // Image) and averages the rows the bar covers (and how busy they are). It sits below the opaque
    // wallpaper image, so it is painted but never seen. Drawing the Image item
    // itself yields nothing, hence the URL.
    Canvas {
        id: probe
        z: -1
        width: Tokens.wallpaperProbeWidth
        height: picture.implicitWidth > 0 ? Math.max(1, Math.round(width * picture.implicitHeight / picture.implicitWidth)) : 1
        onImageLoaded: requestPaint()
        onPaint: {
            if (!isImageLoaded(root.imageUrl))
                return;
            const ctx = getContext("2d");
            ctx.clearRect(0, 0, width, height);
            ctx.drawImage(root.imageUrl, 0, 0, width, height);
            const r = W.barStrip(width, height, root.width, root.height, Tokens.barHeight);
            const rw = Math.max(1, Math.round(r.w));
            const data = ctx.getImageData(Math.floor(r.x), Math.floor(r.y),
                                          rw, Math.max(1, Math.ceil(r.h))).data;
            root.barLuminance = W.meanLuminance(data);
            root.barTexture = W.edgeContrast(data, rw);
            const b = W.bottomStrip(width, height, root.width, root.height, Tokens.dockProbeHeight);
            const bdata = ctx.getImageData(Math.floor(b.x), Math.floor(b.y),
                                           Math.max(1, Math.round(b.w)), Math.max(1, Math.ceil(b.h))).data;
            root.dockLuminance = W.meanLuminance(bdata);
            console.info("wallpaper: bar strip luminance", root.barLuminance.toFixed(3),
                         "texture", root.barTexture.toFixed(4),
                         "dock strip", root.dockLuminance.toFixed(3));
            // Free the full-size decode; the Image keeps its own copy.
            unloadImage(root.imageUrl);
        }
    }

    Image {
        id: picture
        anchors.fill: parent
        onStatusChanged: if (status === Image.Ready) {
            probe.loadImage(root.imageUrl);
            root.save();
        }
        source: root.imageUrl
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize.width: root.width * 2
        sourceSize.height: root.height * 2
    }
}
