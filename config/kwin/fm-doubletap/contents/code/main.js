// Meta+E einmal:  ein Nemo-Fenster mittig auf dem Hauptbildschirm
// Meta+E zweimal: zwei Nemo-Fenster nebeneinander (links / rechts)
//
// Das erste Fenster wird sofort geöffnet. Kommt der zweite Druck schnell genug,
// öffnet sich ein zweites und das erste rückt nach links.

const DOUBLE_TAP_MS = 500;      // Zeitfenster für den zweiten Druck
const WINDOW_TIMEOUT_MS = 5000; // so lange wird auf neue Fenster gewartet
const CENTER_WIDTH = 0.55;      // Größe des einzelnen Fensters (Anteil Bildschirm)
const CENTER_HEIGHT = 0.65;
const FM_CLASSES = ["nemo"];

let lastPress = 0;
let batch = null;

function launch() {
    // KWin-Skripte können keine Programme starten - das übernimmt systemd
    callDBus("org.freedesktop.systemd1", "/org/freedesktop/systemd1",
             "org.freedesktop.systemd1.Manager", "StartUnit",
             "fm-doubletap@" + Date.now() + ".service", "replace");
}

function targetArea() {
    // screenOrder[0] ist der Hauptbildschirm
    const order = workspace.screenOrder;
    const output = order && order.length ? order[0] : workspace.activeScreen;
    return workspace.clientArea(KWin.MaximizeArea, output, workspace.currentDesktop);
}

function place(window, x, y, width, height) {
    window.setMaximize(false, false);
    window.tile = null;
    window.frameGeometry = {
        x: Math.round(x), y: Math.round(y),
        width: Math.round(width), height: Math.round(height)
    };
}

function arrange() {
    const windows = batch.windows.filter(w => w && !w.deleted);
    if (windows.length === 0) return;
    const area = targetArea();

    if (batch.wanted === 1) {
        const width = area.width * CENTER_WIDTH;
        const height = area.height * CENTER_HEIGHT;
        place(windows[0], area.x + (area.width - width) / 2,
              area.y + (area.height - height) / 2, width, height);
        return;
    }

    const half = Math.floor(area.width / 2);
    place(windows[0], area.x, area.y, half, area.height);
    if (windows[1]) {
        place(windows[1], area.x + half, area.y, area.width - half, area.height);
    }
}

function onPress() {
    const now = Date.now();
    if (batch && batch.wanted === 1 && now - lastPress <= DOUBLE_TAP_MS) {
        batch.wanted = 2;
        lastPress = 0;
    } else {
        batch = { wanted: 1, windows: [] };
        lastPress = now;
    }
    batch.deadline = now + WINDOW_TIMEOUT_MS;
    launch();
    arrange();
}

workspace.windowAdded.connect(window => {
    if (!batch || batch.windows.length >= batch.wanted || Date.now() > batch.deadline) return;
    if (!window.normalWindow || window.transient) return;
    if (FM_CLASSES.indexOf(String(window.resourceClass).toLowerCase()) === -1) return;
    batch.windows.push(window);
    arrange();
    workspace.activeWindow = window;
});

registerShortcut("fm-doubletap", "Nemo: einmal mittig, zweimal nebeneinander", "Meta+E", onPress);
