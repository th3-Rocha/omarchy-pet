// The trailer, one scene per run, drawn frame by frame with the pet's own code on a made-up
// desktop: qml6 tools/trailer.qml -- SCENE FOLDER. tools/trailer.sh puts the scenes together.
import QtQuick
import QtQuick.Window
import ".." as Pet

Window {
  id: film
  width: 1920; height: 1080; visible: true; color: "#0b0d12"
  readonly property var args: Qt.application.arguments.slice(-2)
  readonly property string scene: args[0]
  readonly property string folder: args[1]
  readonly property real dt: 1 / 30
  property int n: 0
  readonly property real t: n * dt
  readonly property var lengths: ({ appear: 7, talk: 8.4, eyes: 7, throwing: 6.5, monitors: 8, mask: 10, end: 6 })
  readonly property var titles: ({ appear: "He was always there.", talk: "Ten languages. No two balloons alike.", eyes: "Every eye has a mind of its own.", throwing: "Throw him. He bends.",
    monitors: "He lives on all of your monitors.", mask: "Don't take off the mask.", end: "" })
  readonly property bool wide: scene === "monitors"
  readonly property var monitors: wide
    ? [{ name: "a", x: 0, y: 0, width: 1920, height: 1080 }, { name: "b", x: 1920, y: 0, width: 1920, height: 1080 }]
    : [{ name: "a", x: 0, y: 0, width: 1920, height: 1080 }]
  readonly property real zoom: wide ? 0.47 : scene === "eyes" ? 1.55 : scene === "talk" ? 1.25 : 1

  // --- the pointer: [time, x, y], eased between ---
  readonly property var paths: ({
    appear: [[0, 1300, 300], [2, 1240, 380], [7, 1240, 380]],
    talk: [[0, 1500, 800], [8.4, 1500, 800]],
    eyes: [[0, 420, 270], [1.2, 420, 270], [2, 1500, 280], [2.8, 1500, 280], [3.6, 1450, 800], [4.3, 1450, 800], [5.2, 420, 780], [6, 420, 780], [7, 900, 230]],
    throwing: [[0, 1300, 900], [0.9, 760, 560], [1.3, 760, 560], [1.9, 560, 640], [2.25, 1050, 400], [7, 1200, 420]],
    monitors: [[0, 900, 900], [8, 900, 900]],
    mask: [[0, 1400, 860], [1.6, -1, -1], [2.1, -1, -1], [3.3, 1330, 330], [4.3, 1380, 300], [4.6, 1440, 330], [10, 1500, 380]],
    end: [[0, 1500, 380], [6, 1500, 380]] })
  property real cx: 0
  property real cy: 0
  function pointer() {
    var p = paths[scene], i = 0
    while (i < p.length - 2 && t > p[i + 1][0]) i++
    var f = Math.max(0, Math.min(1, (t - p[i][0]) / (p[i + 1][0] - p[i][0])))
    f = scene === "throwing" && i === 3 ? f * f : f * f * (3 - 2 * f)
    function at(k) { return k[1] < 0 ? [flight.faceX, flight.faceY] : [k[1], k[2]] }
    var a = at(p[i]), b = at(p[i + 1])
    if (scene === "mask" && t > 2.1 && t < 3.4) a = start || (start = a)
    cx = a[0] + (b[0] - a[0]) * f
    cy = a[1] + (b[1] - a[1]) * f
  }
  readonly property var hellos: ["Click me and talk.", "Clica em mim e fala.", "Haz clic en mí y habla.", "Нажми на меня и говори.", "Klick mich an und sprich.", "Bana tıkla ve konuş."]
  property bool was: false
  property var start: null
  property var grip: null

  function direct() {
    pointer()
    flight.seen({ e: "mouse", x: cx, y: cy })
    if (n === 1) flight.seen({ e: "things", output: "a", boxes: [[0.05, 0.1, 0.1, 0.1, 1], [0.75, 0.75, 0.1, 0.1, 0.8], [0.8, 0.1, 0.1, 0.1, 0.6]] })
    if (scene === "throwing") {
      if (t > 1.3 && t < 2.25) {
        grip = grip || [flight.px - cx, flight.py - cy]
        flight.dragged = true
        flight.px = cx + grip[0]
        flight.py = cy + grip[1]
      } else if (flight.dragged) { flight.dragged = false; flight.vx = 2700; flight.vy = -1500; flight.drop() }
    }
    if (scene === "monitors") {
      if (n === 12) { flight.settled = true; flight.goTo(2900, 420) }
      if (n === 130) flight.goTo(1000, 640)
    }
    if (scene === "mask") {
      if (t > 2.1 && t < 4.55) flight.pull(cx, cy)
      else if (flight.mask === "held") { flight.mvx = 420; flight.mvy = -500; flight.letGo() }
    }
  }

  Item {
    id: desk
    width: film.wide ? 3840 : 1920
    height: 1080
    anchors.centerIn: parent
    anchors.verticalCenterOffset: film.wide ? -30 : 0
    scale: film.zoom

    Repeater {
      model: film.monitors
      Rectangle {
        id: monitor
        required property var modelData
        required property int index
        x: modelData.x + (film.wide ? (index ? 14 : -14) : 0); y: modelData.y; width: modelData.width; height: modelData.height
        radius: film.wide ? 18 : 0
        clip: true
        gradient: Gradient {
          GradientStop { position: 0; color: monitor.index ? "#3b3357" : "#2b3350" }
          GradientStop { position: 1; color: monitor.index ? "#805a72" : "#5d5a86" }
        }
        Rectangle {
          width: parent.width; height: 34; color: "#12141c"
          Row { anchors.verticalCenter: parent.verticalCenter; x: 18; spacing: 16
            Repeater { model: 5; Text { required property int index; text: index + 1; color: index ? "#6b7089" : "#e8e6f0"; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" } } }
          Text { anchors.centerIn: parent; text: "Wednesday 20:54"; color: "#c9c7d6"; font.pixelSize: 16; font.family: "JetBrainsMono Nerd Font" }
          Image { source: "../art/face.svg"; sourceSize: Qt.size(66, 66); width: 22; height: 22; anchors.verticalCenter: parent.verticalCenter; x: parent.width - 70; mipmap: true
            opacity: film.scene === "appear" ? (film.t < 0.9 ? 1 : 0.4) : film.scene === "end" ? (film.t < 0.6 ? 0.4 : 1) : 0.4 }
        }
        // Windows with nothing in them but lines: no one's screen is in this film.
        Repeater {
          model: monitor.index ? [[14, 48, 1892, 1018]] : [[14, 48, 1130, 1018], [1158, 48, 748, 500], [1158, 562, 748, 504]]
          Rectangle {
            id: pane
            required property var modelData
            required property int index
            x: modelData[0]; y: modelData[1]; width: modelData[2]; height: modelData[3]
            color: "#d0161924"; border.color: index ? "#3a3f58" : "#9d8cff"; border.width: 2; radius: 6
            Column { x: 26; y: 26; spacing: 15
              Repeater { model: Math.floor(pane.height / 27) - 1
                Rectangle { required property int index; height: 11; radius: 5
                  x: [0, 34, 34, 68, 68, 34, 0, 0][(index + pane.index * 3) % 8]
                  width: (index * 7 + pane.index) % 9 === 6 ? 0 : (pane.width - 140) * (0.18 + 0.55 * Math.abs(Math.sin(index * 2.3 + pane.index * 1.7)))
                  color: ["#5a6085", "#7f77b8", "#4c7f8a", "#5a6085", "#8a6a86"][index % 5]; opacity: 0.55 } } }
          }
        }
      }
    }
  }

  Pet.PetFlight {
    id: flight
    live: false
    screens: film.monitors
    petWidth: film.wide ? 560 : 620
    roam: false
    door: Qt.point(1850, 17)
    out: film.scene === "appear" ? true : film.scene === "end" ? film.t < 1 : true
  }
  Pet.PetMind { id: mind; active: false; world: flight; mood: flight.bare ? "bare" : "idle"; speed: flight.flying }

  Item {
    parent: desk
    width: desk.width; height: desk.height
    Item {
      width: flight.petWidth; height: flight.petHeight
      x: flight.px - width / 2
      y: flight.py - height / 2 + 7 * Math.sin(flight.clock * 1.9)
      opacity: film.scene === "appear" && film.t < 1.2 ? 0 : flight.shown
      rotation: flight.lean + 1.6 * Math.sin(flight.clock * 1.3)
      Pet.PetFluid { id: fluid; anchors.fill: parent; mind: mind; renderTarget: Canvas.Image; renderStrategy: Canvas.Immediate
        transform: Scale { origin.x: fluid.width / 2; xScale: Math.abs(flight.facing) < 0.06 ? 0.06 : flight.facing } }
    }
    // What it says when it comes out, straight from the translations.
    Pet.PetBalloon {
      id: balloon
      readonly property int turn: Math.min(film.hellos.length - 1, Math.floor((film.t - 0.5) / 1.25))
      visible: film.scene === "talk" && film.t > 0.5
      words: film.hellos[Math.max(0, turn)]
      onTurnChanged: seed = [5, 21, 34, 8, 55, 13][Math.max(0, turn)]
      size: 34; widest: 520
      language: turn === 5 ? "tr" : ""
      x: flight.faceX - width + flight.petWidth * 0.1; y: flight.faceY - flight.petHeight * 0.24 - height
      tip: Qt.point(flight.faceX - x, flight.faceY - y - flight.petHeight * 0.09)
    }
    Image {
      visible: flight.bare; source: "../art/face.svg"; sourceSize: Qt.size(328, 352)
      width: 164 * flight.unit; height: 176 * flight.unit; x: flight.mx - width / 2; y: flight.my - height / 2; rotation: flight.maskTurn; mipmap: true
    }
    Canvas {
      x: film.cx; y: film.cy; width: 40; height: 48; visible: film.scene !== "monitors"
      onPaint: { var c = getContext("2d"); c.beginPath(); c.moveTo(3, 3); c.lineTo(3, 32); c.lineTo(10, 26); c.lineTo(15, 38); c.lineTo(20, 36); c.lineTo(15, 24); c.lineTo(25, 24); c.closePath()
        c.fillStyle = "#101010"; c.fill(); c.strokeStyle = "#ffffff"; c.lineWidth = 2; c.stroke() }
    }
  }

  // Captions, and black between scenes.
  Rectangle {
    readonly property real from: film.scene === "appear" ? 3.4 : 0.5
    readonly property real till: film.lengths[film.scene] - 0.7
    visible: film.titles[film.scene] !== ""
    opacity: Math.max(0, Math.min(1, (film.t - from) / 0.5, (till - film.t) / 0.4))
    color: "#e60b0d12"; radius: 14; width: words.implicitWidth + 64; height: words.implicitHeight + 30
    anchors.horizontalCenter: parent.horizontalCenter; y: 925
    Text { id: words; anchors.centerIn: parent; text: film.titles[film.scene]; color: "#f3f0e6"; font.pixelSize: 46; font.family: "JetBrainsMono Nerd Font"; font.bold: true }
  }
  Rectangle {
    anchors.fill: parent; color: "#0b0d12"
    opacity: film.scene === "end" ? Math.max(0, Math.min(1, (film.t - 2.4) / 0.6)) : Math.max(0, 1 - film.t / 0.25, 1 - (film.lengths[film.scene] - film.t) / 0.25)
  }
  Column {
    visible: film.scene === "end"; opacity: Math.max(0, Math.min(1, (film.t - 3) / 0.6)); anchors.centerIn: parent; spacing: 26
    Image { source: "../art/face.svg"; sourceSize: Qt.size(328, 352); width: 164; height: 176; anchors.horizontalCenter: parent.horizontalCenter }
    Text { text: "omarchy-pet"; color: "#f3f0e6"; font.pixelSize: 76; font.bold: true; font.family: "JetBrainsMono Nerd Font"; anchors.horizontalCenter: parent.horizontalCenter }
    Text { text: "github.com/th3-Rocha/omarchy-pet"; color: "#a7a3c4"; font.pixelSize: 34; font.family: "JetBrainsMono Nerd Font"; anchors.horizontalCenter: parent.horizontalCenter }
  }

  function begin() {
    var warm = scene === "appear" ? 0 : 90
    flight.step(dt)
    var spots = { appear: [760, 560], talk: [1050, 640], eyes: [930, 560], throwing: [760, 560], monitors: [900, 560], mask: [820, 560], end: [820, 560] }
    flight.px = flight.lastX = spots[scene][0]
    flight.py = flight.lastY = spots[scene][1]
    flight.grown = 0
    for (var i = 0; i < warm; i++) { flight.step(dt); mind.advance(dt / 2); mind.advance(dt / 2) }
    next()
  }
  function next() {
    if (scene === "mask" && flight.bare !== was) { was = flight.bare; console.warn("bare " + was + " at " + t.toFixed(2)) }
    if (n >= lengths[scene] * 30) { Qt.quit(); return }
    n++
    direct()
    if (scene !== "appear" || t > 1.2) flight.step(dt)
    mind.advance(dt / 2)
    mind.advance(dt / 2)
    fluid.requestPaint()
    settle.start()
  }
  Timer { id: settle; interval: 1
    onTriggered: film.contentItem.grabToImage(function(shot) { shot.saveToFile(film.folder + "/" + film.scene + String(film.n).padStart(4, "0") + ".jpg"); film.next() }) }
  Timer { running: true; interval: 200; onTriggered: film.begin() }
}
