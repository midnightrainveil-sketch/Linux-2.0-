import QtQuick
import Quickshell
import qs.components
import qs.services

// The control deck (art/ControlDeck.png): the machine's settings on one
// gadget. Comes up over the taskbar's readouts (click Wi-Fi, volume or the
// battery there; Super + S), stays over the windows, nothing behind blurred.
//
//   screen        the battery (its charge, watts in or out, time left) and
//                 Wi-Fi, Bluetooth, power mode, refresh rate, graphics mode
//                 (Hybrid / Integrated: switched by logging out and in),
//                 colour profile:
//                 each row lights up under the pointer; a click toggles or
//                 steps it on
//   WI-FI, BT     switches: click or drag
//   POWER         Quiet / Balanced / Performance
//   REFRESH RATE  60 Hz / 120 Hz / Auto (120 plugged in, 60 on battery)
//   LOCK AFTER    2, 5, 10, 30 min or never: click a mark or drag the tab
//   VOLUME, BRIGHTNESS   faders: drag, click the track, or the wheel
//
// Keys: W and B the switches, 1 2 3 the power mode, R the refresh rate, G the
// graphics mode, L the
// lock time, Up / Down the volume, Left / Right the brightness, M mute, Esc.
//
// Its pictures (deck.png and the parts that move) are made from the mock-up
// by tools/make_controldeck.py; everything here is placed in the mock-up's
// own pixels (deck.png starts at its 50, 28) and the whole deck scaled once.
Widget {
    id: self
    widgetId: "controls"

    readonly property real k: 0.62                    // the mock-up at this size
    preferredWidth: 1562 * k
    preferredHeight: 920 * k
    // deck.png's body ends at the mock-up's 1592 x 916; past it, its shadow
    airRight: (1612 - 1592) * k
    airBottom: (948 - 916) * k

    // ---- the look
    readonly property color lcdInk: "#2a2c2a"
    readonly property color lcdGhost: Qt.rgba(0.16, 0.17, 0.16, 0.07)
    readonly property color glass: "#c6c7c3"          // the screen's own grey, for inverted text
    readonly property color plateInk: "#3b3b3d"
    readonly property color indigo: "#565aa6"
    readonly property string lcdFace: "VT323"
    readonly property string plateFace: "Barlow"

    // ---- what the deck shows and sets
    readonly property var modes: [
        { id: "power-saver", word: "QUIET" },
        { id: "balanced", word: "BALANCED" },
        { id: "performance", word: "PERFORMANCE" }
    ]
    readonly property var rates: [
        { id: "60", word: "60 Hz" }, { id: "120", word: "120 Hz" }, { id: "auto", word: "AUTO" }
    ]
    readonly property var locks: [
        { id: "2", word: "2m", x: 850 }, { id: "5", word: "5m", x: 994 }, { id: "10", word: "10m", x: 1144 },
        { id: "30", word: "30m", x: 1293 }, { id: "never", word: "NEVER", x: 1438 }
    ]
    function lockIndex(): int {
        const i = locks.findIndex(l => l.id === Machine.lockAfter);
        if (i >= 0) return i;
        // a time set elsewhere: the nearest mark
        const m = parseInt(Machine.lockAfter);
        if (isNaN(m)) return 4;
        let best = 0;
        locks.forEach((l, j) => { if (l.id !== "never" && Math.abs(parseInt(l.id) - m) < Math.abs(parseInt(locks[best].id) - m)) best = j; });
        return best;
    }
    function nextMode(d: int): void {
        const i = modes.findIndex(m => m.id === Power.profile);
        Power.setProfile(modes[(i + d + modes.length) % modes.length].id);
    }

    Keys.onPressed: e => {
        switch (e.key) {
        case Qt.Key_W: Net.setWifi(!Net.wifiOn); break;
        case Qt.Key_B: if (Net.bluetoothAvailable) Net.setBluetooth(!Net.bluetoothOn); break;
        case Qt.Key_1: case Qt.Key_2: case Qt.Key_3: Power.setProfile(modes[e.key - Qt.Key_1].id); break;
        case Qt.Key_R: {
            const i = rates.findIndex(r => r.id === Machine.refresh);
            Machine.setRefresh(rates[(i + 1) % rates.length].id); break;
        }
        case Qt.Key_G: if (Machine.gpu === "hybrid" || Machine.gpu === "integrated") Machine.toggleGpu(); break;
        case Qt.Key_L: Machine.setLockAfter(locks[(lockIndex() + 1) % locks.length].id); break;
        case Qt.Key_Up: Audio.setVolume(Math.min(1, Audio.volume + 0.05)); break;
        case Qt.Key_Down: Audio.setVolume(Math.max(0, Audio.volume - 0.05)); break;
        case Qt.Key_Right: Brightness.set(Math.min(100, Brightness.percent + 5)); break;
        case Qt.Key_Left: Brightness.set(Math.max(1, Brightness.percent - 5)); break;
        case Qt.Key_M: Audio.toggleMute(); break;
        default: return;
        }
        e.accepted = true;
    }

    onOpened: { Machine.readColour(); Brightness.refresh(); Machine.readHz(); Machine.readGpu(); }
    // (the rate follows the charger when auto: read again while it is up)
    Timer { interval: 3000; running: self.shown; repeat: true; onTriggered: Machine.readHz() }

    // ======================================================================
    // the deck, in the mock-up's pixels
    Item {
        id: deck
        width: 1562; height: 920
        scale: self.k
        transformOrigin: Item.TopLeft
        function ax(x) { return x - 50; }               // a point of the mock-up
        function ay(y) { return y - 28; }

        Image {
            anchors.fill: parent
            source: self.art("deck.png")
            smooth: true; mipmap: true
        }

        // ---- the screen (glass 212-959 x 176-497) ---------------------------
        Item {
            id: lcd
            x: deck.ax(212); y: deck.ay(176); width: 747; height: 321
            component Lcd: Text {
                color: "#2a2c2a"
                font.family: "VT323"
                font.pixelSize: 40
                style: Text.Raised; styleColor: Qt.rgba(0.16, 0.17, 0.16, 0.07)      // the faint shadow of LCD ink
            }
            // header
            Row {
                x: 30; y: 8; spacing: 22
                Repeater {
                    model: 3
                    Rectangle {
                        width: 13; height: 30; y: 6; color: self.lcdInk
                        transform: Matrix4x4 { matrix: Qt.matrix4x4(1, -0.55, 0, 16, 0, 1, 0, 0, 0, 0, 1, 0, 0, 0, 0, 1) }
                    }
                }
            }
            Lcd { x: 148; y: 0; text: "SYSTEM CONTROL"; font.pixelSize: 50; font.letterSpacing: 2 }
            Rectangle { x: 22; y: 54; width: 693; height: 2.5; color: self.lcdInk }

            // ---- left: the battery
            readonly property string remaining: Power.remaining === "" ? ""
                : Power.remaining.replace(" h ", ":").replace(" min", "").replace(/:(\d)$/, ":0$1")
            Lcd {
                x: 22; y: 64; width: 260; horizontalAlignment: Text.AlignHCenter
                text: Power.present ? "BATTERY" : "POWER"; font.pixelSize: 34; font.letterSpacing: 2
            }
            Row {
                // the figure, centred over the gauge
                x: 22 + (260 - width) / 2; y: 88
                Lcd { text: Power.present ? Power.percent : "AC"; font.pixelSize: 104 }
                Lcd { y: 42; text: Power.present ? "%" : ""; font.pixelSize: 50 }
            }
            Item {
                // the gauge: a case, the charge filling it smoothly, the
                // unlit part faintly there as on a real LCD; a bolt while
                // charging; the fill blinks when low
                id: gauge
                x: 36; y: 204; width: 232; height: 48
                visible: Power.present
                readonly property real level: Math.max(0, Math.min(1, Power.percent / 100))
                Rectangle {
                    width: 216; height: 48; radius: 3
                    color: "transparent"; border.width: 4; border.color: self.lcdInk
                    Rectangle {          // the unlit cells
                        x: 8; y: 8; width: parent.width - 16; height: parent.height - 16
                        color: self.lcdInk; opacity: 0.07
                    }
                    Rectangle {          // the charge
                        id: charge
                        x: 8; y: 8; height: parent.height - 16
                        width: Math.max(4, (parent.width - 16) * gauge.level)
                        color: self.lcdInk
                        Behavior on width { NumberAnimation { duration: 500; easing.type: Easing.OutCubic } }
                        SequentialAnimation on opacity {
                            running: Power.low && self.shown
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.25; duration: 500 }
                            NumberAnimation { to: 1; duration: 500 }
                            onRunningChanged: if (!running) charge.opacity = 1
                        }
                    }
                    Repeater {          // quarter marks along the top edge
                        model: 3
                        Rectangle {
                            required property int index
                            x: 8 + (parent.width - 16) * (index + 1) / 4 - 1; y: 4
                            width: 2; height: 6; color: self.lcdInk
                        }
                    }
                }
                Rectangle { x: 216; y: 14; width: 10; height: 20; color: self.lcdInk }   // the tip
                Canvas {
                    // the bolt, cut out of the charge (in the glass's colour), ink round it
                    anchors.centerIn: parent; anchors.horizontalCenterOffset: -8
                    width: 28; height: 34
                    visible: Power.charging
                    onPaint: {
                        const c = getContext("2d"); c.reset();
                        c.beginPath();
                        c.moveTo(16, 1); c.lineTo(5, 19); c.lineTo(13, 19); c.lineTo(10, 33); c.lineTo(23, 13); c.lineTo(15, 13); c.closePath();
                        c.fillStyle = self.glass; c.fill();
                        c.lineWidth = 2.5; c.strokeStyle = self.lcdInk; c.stroke();
                    }
                }
            }
            Lcd {
                x: 22; y: 262; width: 260; horizontalAlignment: Text.AlignHCenter
                font.pixelSize: 32
                text: !Power.present ? ""
                    : Power.stateWord === "Full" ? "FULL"
                    : lcd.remaining === "" ? "" : lcd.remaining + (Power.charging ? " TO FULL" : " LEFT")
            }
            Rectangle { x: 296; y: 76; width: 2.5; height: 230; color: self.lcdInk }

            // ---- right: the state of things. Each row lights up (inverted)
            // under the pointer, and a click does the obvious thing.
            Column {
                x: 326; y: 62; spacing: 0
                Lcd {
                    x: 10
                    // charging with its watts in, or on battery with its watts out
                    text: !Power.present ? "ON MAINS"
                        : Power.stateWord === "Full" ? "FULLY CHARGED"
                        : (Power.charging ? "CHARGING" : "ON BATTERY")
                          + (Power.rate >= 0.1 ? "  " + (Power.charging ? "+" : "-")
                             + (Power.rate < 10 ? Power.rate.toFixed(1) : Math.round(Power.rate)) + "W" : "")
                    font.pixelSize: 40
                }
                Item { width: 1; height: 4 }
                Repeater {
                    model: [
                        { label: "WI-FI",
                          value: !Net.wifiOn ? "OFF" : Net.wired ? "WIRED" : Net.ssid !== "" ? Net.ssid.toUpperCase() : "ON",
                          act: () => Widgets.open("wifi") },          // the networks (widgets/wifi)
                        { label: "BLUETOOTH",
                          value: !Net.bluetoothAvailable ? "NONE" : !Net.bluetoothOn ? "OFF"
                              : Net.bluetoothConnected > 0 ? Net.bluetoothConnected + " ON" : "ON",
                          act: Net.bluetoothAvailable ? () => Widgets.open("bluetooth") : null },   // the devices
                        { label: "POWER",
                          value: (self.modes.find(m => m.id === Power.profile) ?? { word: "-" }).word.slice(0, 8),
                          act: () => self.nextMode(1) },
                        { label: "DISPLAY",
                          // the rate the screen is running at now (auto or not)
                          value: Machine.hz > 0 ? Machine.hz + " HZ" : Machine.refresh === "auto" ? "AUTO" : Machine.refresh + " HZ",
                          act: () => {
                              const i = self.rates.findIndex(r => r.id === Machine.refresh);
                              Machine.setRefresh(self.rates[(i + 1) % self.rates.length].id);
                          } },
                        { label: "GPU",
                          value: Machine.gpuPending ? "AT RESTART"
                              : Machine.gpuSwitched ? "LOG OUT"
                              : ({ hybrid: "HYBRID", integrated: "INTEGRATED", ultimate: "ULTIMATE" })[Machine.gpu] ?? "NONE",
                          // (pointed at: where a click switches it to; waiting for a restart: calling it off)
                          hint: Machine.gpuPending ? "» KEEP HYBRID"
                              : Machine.gpu === "hybrid" ? "» INTEGRATED" : Machine.gpu === "integrated" ? "» HYBRID" : "",
                          act: Machine.gpu === "hybrid" || Machine.gpu === "integrated" ? () => Machine.toggleGpu() : null },
                        { label: "COLOUR", value: Machine.colourName.toUpperCase(), act: null }
                    ]
                    Item {
                        id: row
                        required property var modelData
                        readonly property bool lit: rowArea.containsMouse
                        width: 400; height: 34
                        Rectangle {
                            // the inverted bar
                            anchors.fill: parent; anchors.topMargin: 1; anchors.bottomMargin: 1
                            color: self.lcdInk
                            opacity: row.lit ? 1 : 0
                            Behavior on opacity { NumberAnimation { duration: 90 } }
                        }
                        Lcd {
                            x: 10; text: row.modelData.label; font.pixelSize: 34
                            color: row.lit ? self.glass : self.lcdInk
                        }
                        Lcd {
                            x: 206; width: 186; elide: Text.ElideRight
                            text: row.lit && row.modelData.hint ? row.modelData.hint : row.modelData.value; font.pixelSize: 34
                            color: row.lit ? self.glass : self.lcdInk
                        }
                        MouseArea {
                            id: rowArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: row.modelData.act ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: if (row.modelData.act) row.modelData.act()
                        }
                    }
                }
            }
        }

        // ---- WI-FI and BT: switches (slots 1100-1243 and 1372-1511, y 203-257)
        component Switch: Item {
            // (what it reaches for: the widget and the deck, handed in)
            property var w: null
            property var dk: null
            id: sw
            required property real sx                  // the slot's left edge
            property bool on: false
            property bool usable: true
            signal flipped(bool to)
            x: sw.dk.ax(sx - 30); y: sw.dk.ay(200)
            width: 176; height: 100
            opacity: usable ? 1 : 0.5
            // the lamp beside it
            Rectangle {
                x: 6; y: 14; width: 8; height: 32; radius: 2
                color: sw.on ? "#5459a8" : "#9a9aa0"          // (the mock-up's lamp)
                Behavior on color { ColorAnimation { duration: 160 } }
                Rectangle {
                    anchors.centerIn: parent; width: 14; height: 38; radius: 5
                    color: "#7077d8"; opacity: sw.on ? 0.10 : 0
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                }
            }
            // the blue the knob uncovers as it goes over to ON (on the right):
            // the mock-up's own, its rounded end and a column of its middle
            // stretched to the knob (it runs on under it)
            Item {
                id: fill
                readonly property real onness: Math.max(0, Math.min(1, (knob.x - knob.offX) / (knob.onX - knob.offX)))
                opacity: Math.min(1, onness * 6)
                visible: opacity > 0
                Image {
                    x: 34; y: 7
                    source: sw.w.art("fill-end.png")
                    smooth: true
                }
                Image {
                    x: 48; y: 7
                    width: Math.max(0, knob.x + knob.width / 2 - 48); height: 44
                    source: sw.w.art("fill-mid.png")
                    fillMode: Image.Stretch
                    smooth: true
                }
            }
            // the knob's shadow on the bare slot to its right
            Rectangle {
                x: knob.x + knob.width - 4; y: 9
                width: Math.max(0, Math.min(18, 166 - x)); height: 40
                visible: width > 1
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0.0; color: Qt.rgba(0, 0, 0, 0.30) }
                    GradientStop { position: 1.0; color: Qt.rgba(0, 0, 0, 0) }
                }
            }
            Image {
                id: knob
                source: sw.w.art("knob.png")
                y: 6
                // the slot's inside runs from 36 to 166: the knob goes end to end
                readonly property real offX: 37
                readonly property real onX: 166 - 1 - width
                x: area.dragging ? area.dragX : (sw.on ? onX : offX)
                Behavior on x { enabled: !area.dragging; NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
                smooth: true; mipmap: true
            }
            // ON / OFF under it, the one in force darker
            Row {
                anchors.horizontalCenter: parent.horizontalCenter; anchors.horizontalCenterOffset: 14
                y: 66; spacing: 12
                Text { text: "ON"; color: sw.w.plateInk; opacity: sw.on ? 1 : 0.35; font.family: sw.w.plateFace; font.weight: Font.Bold; font.pixelSize: 26 }
                Text { text: "/"; color: sw.w.plateInk; opacity: 0.35; font.family: sw.w.plateFace; font.weight: Font.Bold; font.pixelSize: 26 }
                Text { text: "OFF"; color: sw.w.plateInk; opacity: sw.on ? 0.35 : 1; font.family: sw.w.plateFace; font.weight: Font.Bold; font.pixelSize: 26 }
            }
            // click to flip; or slide the knob over and let go
            MouseArea {
                id: area
                x: 30; width: 146; height: 60
                enabled: sw.usable
                cursorShape: Qt.PointingHandCursor
                property bool dragging: false
                property real dragX: 0
                property real pressX: 0
                property real startKnob: 0
                onPressed: e => { pressX = e.x; startKnob = knob.x; dragging = false; }
                onPositionChanged: e => {
                    if (!pressed) return;
                    if (!dragging && Math.abs(e.x - pressX) > 4) dragging = true;
                    if (dragging) dragX = Math.max(knob.offX, Math.min(knob.onX, startKnob + e.x - pressX));
                }
                onReleased: {
                    if (dragging) {
                        const to = dragX > (knob.onX + knob.offX) / 2;
                        dragging = false;
                        if (to !== sw.on) sw.flipped(to);
                    } else {
                        sw.flipped(!sw.on);
                    }
                }
                onCanceled: dragging = false
            }
        }
        Switch { w: self; dk: deck; sx: 1100; on: Net.wifiOn; onFlipped: to => Net.setWifi(to) }
        Switch { w: self; dk: deck; sx: 1372; on: Net.bluetoothOn; usable: Net.bluetoothAvailable; onFlipped: to => Net.setBluetooth(to) }

        // ---- a round button, as the mock-up's. The one in force is latched
        // in: sunk a little into the plate and in its shadow, as a pressed
        // mechanical button stays; pressed, any goes in a little more
        component Key: Item {
            property var w: null
            id: key
            property bool lit: false
            property string up: "key-up.png"
            property string label: ""
            property bool labelOn: false                // the label on the button (refresh) or under it (power)
            signal hit()
            Item {
                id: cap
                anchors.fill: parent
                readonly property real sink: keyArea.pressed ? 1 : key.lit ? 0.7 : 0
                scale: 1 - 0.035 * sink
                y: 3 * sink
                Behavior on scale { NumberAnimation { duration: 90 } }
                Behavior on y { NumberAnimation { duration: 90 } }
                Image {
                    anchors.fill: parent
                    source: key.w.art(key.up)
                    smooth: true; mipmap: true
                }
                // in its well: shaded, darkest at the top where the plate overhangs it
                Rectangle {
                    anchors.fill: parent; anchors.margins: 5
                    radius: height / 2
                    opacity: Math.min(1, cap.sink / 0.7)
                    Behavior on opacity { NumberAnimation { duration: 90 } }
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: Qt.rgba(0.08, 0.08, 0.10, 0.42) }
                        GradientStop { position: 0.35; color: Qt.rgba(0.08, 0.08, 0.10, 0.18) }
                        GradientStop { position: 1.0; color: Qt.rgba(0.08, 0.08, 0.10, 0.10) }
                    }
                }
                Text {
                    visible: key.labelOn
                    anchors.centerIn: parent; anchors.verticalCenterOffset: -2
                    text: key.label
                    color: "#2f3033"
                    style: Text.Raised; styleColor: Qt.rgba(1, 1, 1, key.lit ? 0.25 : 0.55)
                    font.family: key.w.plateFace; font.weight: Font.Bold; font.pixelSize: 30
                }
            }
            MouseArea { id: keyArea; anchors.fill: parent; anchors.margins: 4; cursorShape: Qt.PointingHandCursor; onClicked: key.hit() }
        }

        // ---- POWER: the three modes (buttons 1065-1547 x 379-441)
        Text {
            x: deck.ax(1305) - width / 2; y: deck.ay(347) - height / 2
            text: "POWER"; color: self.plateInk
            font.family: self.plateFace; font.weight: Font.Bold; font.pixelSize: 30; font.letterSpacing: 1.5
        }
        Repeater {
            model: self.modes
            Item {
                id: mode
                required property var modelData
                required property int index
                readonly property real cx: [1134, 1308, 1480][index]
                readonly property bool lit: Power.profile === modelData.id
                Key {
                    w: self
                    x: deck.ax(mode.cx - 73); y: deck.ay(376)
                    width: 146; height: 69
                    lit: mode.lit
                    onHit: Power.setProfile(mode.modelData.id)
                }
                Text {
                    x: deck.ax(mode.cx) - width / 2; y: deck.ay(464) - height / 2
                    text: mode.modelData.word
                    color: self.plateInk
                    font.family: self.plateFace; font.weight: Font.Bold
                    font.pixelSize: mode.index === 2 ? 23 : 26
                }
                Rectangle {
                    x: deck.ax(mode.cx - 30); y: deck.ay(485)
                    width: 60; height: 4; radius: 2; color: self.indigo
                    opacity: mode.lit ? 1 : 0
                    Behavior on opacity { NumberAnimation { duration: 160 } }
                }
            }
        }

        // ---- REFRESH RATE (buttons 161-663 x 607-674)
        Text {
            x: deck.ax(168); y: deck.ay(582) - height / 2
            text: "REFRESH RATE"; color: self.plateInk
            font.family: self.plateFace; font.weight: Font.Bold; font.pixelSize: 30; font.letterSpacing: 1.5
        }
        Repeater {
            model: self.rates
            Key {
                w: self
                required property var modelData
                required property int index
                x: deck.ax([158, 333, 510][index]); y: deck.ay(604)
                width: 156; height: 73
                up: "rate-up.png"
                label: modelData.word; labelOn: true
                lit: Machine.refresh === modelData.id
                onHit: Machine.setRefresh(modelData.id)
            }
        }

        // ---- LOCK AFTER (track 846-1458, y 625; marks at 2m ... never)
        Text {
            x: deck.ax(840); y: deck.ay(582) - height / 2
            text: "LOCK AFTER"; color: self.plateInk
            font.family: self.plateFace; font.weight: Font.Bold; font.pixelSize: 30; font.letterSpacing: 1.5
        }
        Item {
            id: lockBar
            x: deck.ax(836); y: deck.ay(596); width: 632; height: 80
            readonly property int at: self.lockIndex()
            function nearest(px) {               // px within this item
                let best = 0;
                self.locks.forEach((l, j) => { if (Math.abs(l.x - 836 - px) < Math.abs(self.locks[best].x - 836 - px)) best = j; });
                return best;
            }
            Image {
                id: tab
                source: self.art("tab.png")
                y: 8
                x: lockArea.pressed ? Math.max(0, Math.min(lockBar.width - width, lockArea.mouseX - width / 2))
                                    : self.locks[lockBar.at].x - 836 - width / 2
                Behavior on x { enabled: !lockArea.pressed; NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }
                smooth: true; mipmap: true
            }
            MouseArea {
                id: lockArea
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onReleased: Machine.setLockAfter(self.locks[lockBar.nearest(mouseX)].id)
            }
        }

        // ---- VOLUME and BRIGHTNESS: faders (tracks 222-682 and 943-1393)
        component Fader: Item {
            property var w: null
            property var dk: null
            id: fader
            required property real track0                   // the track's left end, in the mock-up
            property real value: 0                           // 0..1
            property bool muted: false
            property real readoutX: 0
            signal moved(real v)
            readonly property real lo: track0 + 38           // where the thumb's middle can go
            readonly property real hi: track0 + 422
            x: fader.dk.ax(track0); y: fader.dk.ay(752); width: 470; height: 100
            // while it is held it follows the hand, whatever the machine
            // answers meanwhile (brightness answers late)
            property real held: 0
            readonly property real shown: faderArea.pressed ? held : value
            Image {
                source: fader.w.art("fader.png")
                y: 9
                x: (fader.lo + (fader.hi - fader.lo) * Math.max(0, Math.min(1, fader.shown))) - fader.track0 - width / 2
                Behavior on x { enabled: !faderArea.pressed; NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                smooth: true; mipmap: true
            }
            MouseArea {
                id: faderArea
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                function at(mx) { return Math.max(0, Math.min(1, (mx + fader.track0 - fader.lo) / (fader.hi - fader.lo))); }
                onPressed: e => { fader.held = at(e.x); fader.moved(fader.held); }
                onPositionChanged: e => { if (pressed) { fader.held = at(e.x); fader.moved(fader.held); } }
                onWheel: e => fader.moved(Math.max(0, Math.min(1, fader.value + (e.angleDelta.y > 0 ? 0.05 : -0.05))))
            }
            // its read-out: the figure, glowing white
            Text {
                x: fader.readoutX - fader.track0 - width / 2 + 0; y: 50 - height / 2
                text: fader.muted ? "--" : Math.round(Math.max(0, Math.min(1, fader.shown)) * 100)
                color: "#f4f6f8"
                style: Text.Outline; styleColor: Qt.rgba(0.8, 0.9, 1, 0.18)
                font.family: fader.w.lcdFace; font.pixelSize: 58
            }
        }
        Fader {
            w: self; dk: deck
            track0: 222; readoutX: 746
            value: Audio.volume; muted: Audio.muted
            onMoved: v => { if (Audio.muted) Audio.toggleMute(); Audio.setVolume(v); }
        }
        Fader {
            w: self; dk: deck
            track0: 943; readoutX: 1478
            value: Brightness.percent / 100
            onMoved: v => Brightness.set(Math.max(1, Math.round(v * 100)))
        }
        Text {
            x: deck.ax(1203) - width / 2; y: deck.ay(736) - height / 2
            text: "BRIGHTNESS"; color: self.plateInk
            font.family: self.plateFace; font.weight: Font.Bold; font.pixelSize: 28; font.letterSpacing: 0.5
        }
    }
}
