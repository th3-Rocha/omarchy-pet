import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A see-through layer over one screen that lets every click by, except on the
// pet and its bubble. On the Top layer, so a fullscreen game or video covers it.
PanelWindow {
  id: window

  required property var pet
  signal ready()
  signal gone()

  screen: pet.screen
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  anchors { top: true; bottom: true; left: true; right: true }
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.namespace: "omarchy-pet"
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  mask: Region {
    Region { item: hit }
    Region { item: card.visible ? card : null }
  }

  readonly property bool busy: pet.mood !== "idle"
  readonly property real petWidth: pet.size
  readonly property real petHeight: pet.size * 1270 / 1420

  // Flight: a spring towards a goal, so every change of mind stays smooth.
  property real px: pet.door.x
  property real py: pet.door.y
  property real vx: 0
  property real vy: 0
  property real gx: 0
  property real gy: 0
  property real clock: 0
  property real nextTrip: 0
  property real grown: 0          // 0 on the bar, 1 out
  property real facing: 1         // 1 looks left, as drawn; -1 looks right
  property bool dragged: false
  property bool settled: false    // put somewhere by hand: stays there

  // What the body feels, for everything that hangs from it.
  property bool loose: false      // thrown, and still sailing
  property real ax: 0
  property real ay: 0
  property real lastVx: 0
  property real lastVy: 0
  property real lastX: 0
  property real lastY: 0
  property real lean: 0
  property real leanSpeed: 0
  property real squash: 0
  property real squashSpeed: 0

  // What the eyes can look at, in this window's pixels.
  property point mouse: Qt.point(0, 0)
  property real mouseAt: -9       // when it last moved
  property bool mouseRush: false
  readonly property bool mouseFresh: clock - mouseAt < 2.5
  property var things: []

  function seen(event) {
    if (event.e === "mouse" && screen) {
      var x = event.x - screen.x, y = event.y - screen.y
      mouseRush = Math.abs(x - mouse.x) + Math.abs(y - mouse.y) > 160 && mouseAt > 0
      mouse = Qt.point(x, y)
      mouseAt = clock
    } else if (event.e === "things" && Array.isArray(event.boxes)) {
      things = event.boxes.slice(0, 20).map(function(b) {
        return { x: (b[0] + b[2] / 2) * width, y: (b[1] + b[3] / 2) * height, weight: 0.2 + Number(b[4]) }
      }).filter(function(t) {
        // The pet stands out too, but it doesn't stare at itself.
        return isFinite(t.x + t.y + t.weight) && (Math.abs(t.x - px) > petWidth * 0.55 || Math.abs(t.y - py) > petHeight * 0.55)
      })
    }
  }

  // A tap or a wall: the body gives, then springs back.
  function bump(force) { squashSpeed += force }

  function sail(dt) {
    var slow = Math.exp(-1.1 * dt), halfX = petWidth * 0.36, halfY = petHeight * 0.36
    vx *= slow
    vy *= slow
    px += vx * dt
    py += vy * dt
    if (px < halfX || px > width - halfX) {
      px = within(px, halfX, width - halfX)
      if (Math.abs(vx) > 120) bump(-Math.min(1.6, Math.abs(vx) / 900))
      vx *= -0.62
    }
    if (py < halfY + 26 || py > height - halfY) {
      py = within(py, halfY + 26, height - halfY)
      if (Math.abs(vy) > 120) bump(Math.min(1.6, Math.abs(vy) / 900))
      vy *= -0.62
    }
    if (vx * vx + vy * vy < 70 * 70) { loose = false; goTo(px, py) }
  }

  function feel(dt) {
    if (dragged) {
      vx += ((px - lastX) / dt - vx) * (1 - Math.exp(-22 * dt))
      vy += ((py - lastY) / dt - vy) * (1 - Math.exp(-22 * dt))
    }
    lastX = px
    lastY = py
    var quick = 1 - Math.exp(-30 * dt)
    ax += (within((vx - lastVx) / dt, -9000, 9000) - ax) * quick
    ay += (within((vy - lastVy) / dt, -9000, 9000) - ay) * quick
    lastVx = vx
    lastVy = vy
    leanSpeed += ((within(vx * 0.035, -20, 20) - lean) * 60 - leanSpeed * 7) * dt
    lean += leanSpeed * dt
    squashSpeed += (-squash * 380 - squashSpeed * 9) * dt
    squash = within(squash + squashSpeed * dt, -0.16, 0.16)
  }

  function within(value, low, high) { return Math.max(low, Math.min(Math.max(low, high), value)) }
  function goTo(x, y) {
    gx = within(x, petWidth * 0.55, width - petWidth * 0.55)
    gy = within(y, petHeight * 0.6 + 30, height - petHeight * 0.55 - 20)
  }
  function wander() {
    nextTrip = clock + 5 + Math.random() * 6
    if (pet.roam && !settled && !Style.reduceMotion) {
      var turn = Math.random() * 6.283, far = 220 + Math.random() * 420
      goTo(px + Math.cos(turn) * far, py + Math.sin(turn) * far * 0.6)
    }
  }

  Connections {
    target: window.pet
    function onSeen(event) { window.seen(event) }
  }

  Component.onCompleted: {
    lastX = px
    lastY = py
    ready()
    nextTrip = 6
  }
  property bool started: false
  onBusyChanged: if (busy) goTo(px, py); else nextTrip = clock + 4

  FrameAnimation {
    running: window.visible
    onTriggered: {
      var w = window, dt = Math.min(frameTime, 0.04), home = !w.pet.out
      w.clock += dt
      if (w.width < w.petWidth) return
      if (!w.started) {
        w.started = true
        w.goTo(w.pet.door.x - 60, w.pet.door.y + w.petHeight * 1.1 + 90)
      }
      w.grown = Math.max(0, Math.min(1, w.grown + (home ? -dt / 0.45 : dt / 0.5) * (Style.reduceMotion ? 9 : 1)))
      if (home && w.grown === 0) { w.gone(); return }
      if (w.dragged) { w.feel(dt); return }
      if (w.loose && home) w.loose = false
      if (w.loose) {
        w.sail(dt)
        w.feel(dt)
        if (Math.abs(w.vx) > 60) w.turned = w.vx < 0 ? 1 : -1
        w.facing += (w.turned - w.facing) * (1 - Math.exp(-9 * dt))
        return
      }
      if (!home && !w.busy && !hover.hovered && w.clock > w.nextTrip) w.wander()
      var x = home ? w.pet.door.x : w.gx, y = home ? w.pet.door.y : w.gy
      var pull = home ? 40 : w.clock < 1.5 ? 9 : 1.6, drag = 2 * Math.sqrt(pull)
      w.vx += ((x - w.px) * pull - w.vx * drag) * dt
      w.vy += ((y - w.py) * pull - w.vy * drag) * dt
      w.px += w.vx * dt
      w.py += w.vy * dt
      w.feel(dt)
      if (Math.abs(w.vx) > 28) w.turned = w.vx < 0 ? 1 : -1
      w.facing += (w.turned - w.facing) * (1 - Math.exp(-9 * dt))
    }
  }
  property int turned: 1

  Item {
    id: body
    readonly property real bob: Style.reduceMotion ? 0 : 7 * Math.sin(window.clock * 1.9) * window.grown
    width: window.petWidth
    height: window.petHeight
    x: window.px - width / 2
    y: window.py - height / 2 + bob
    opacity: Math.min(1, window.grown * 2.5)
    rotation: window.lean + (Style.reduceMotion ? 0 : 1.6 * Math.sin(window.clock * 1.3))
    scale: 0.12 + 0.88 * window.grown * (2 - window.grown)

    Loader {
      anchors.fill: parent
      transform: Scale { origin.x: body.width / 2; xScale: Math.abs(window.facing) < 0.06 ? 0.06 : (window.facing || 1) }
      sourceComponent: window.pet.animation === "frames" ? frames : fluid
    }
    readonly property real flying: Math.min(1, Math.sqrt(window.vx * window.vx + window.vy * window.vy) / 260)
    Component { id: fluid; PetFluid { mood: window.pet.mood; level: window.pet.level; speed: body.flying; calm: Style.reduceMotion; world: window } }
    Component { id: frames; PetFrames { mood: window.pet.mood; level: window.pet.level; speed: body.flying; calm: Style.reduceMotion } }
  }

  // Only the body takes clicks, not the empty corners around the tentacles.
  Item {
    id: hit
    x: window.px - width / 2
    y: window.py - height / 2 + window.petHeight * 0.06
    width: window.pet.out ? window.petWidth * 0.72 : 0
    height: window.pet.out ? window.petHeight * 0.66 : 0

    HoverHandler { id: hover; cursorShape: Qt.PointingHandCursor }
    TapHandler { onTapped: { window.bump(0.9); window.pet.poke() } }
    TapHandler { acceptedButtons: Qt.RightButton; onTapped: window.pet.leave() }
    DragHandler {
      target: null
      property point grip
      onActiveChanged: {
        window.dragged = active
        if (active) grip = Qt.point(window.px - centroid.scenePressPosition.x, window.py - centroid.scenePressPosition.y)
        else {
          window.settled = true
          window.goTo(window.px, window.py)
          window.loose = window.vx * window.vx + window.vy * window.vy > 200 * 200
        }
      }
      onCentroidChanged: if (active) {
        window.px = centroid.scenePosition.x + grip.x
        window.py = centroid.scenePosition.y + grip.y
      }
    }
  }

  // While it looks at the screen, the whole screen says so.
  Rectangle {
    anchors.fill: parent
    color: "transparent"
    border.color: Commons.Color.accent
    border.width: 4
    opacity: window.pet.mood === "look" ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
  }

  Rectangle {
    id: card
    readonly property bool asking: window.pet.question !== null
    readonly property bool wanted: window.pet.out && window.pet.bubble !== ""
    // Kept while it fades out.
    property string shown: ""
    readonly property bool above: window.py - window.petHeight * 0.55 - height > 40
    Connections {
      target: window.pet
      function onBubbleChanged() { if (window.pet.bubble) card.shown = window.pet.bubble }
    }
    Component.onCompleted: shown = window.pet.bubble

    width: Math.min(Style.space(asking ? 480 : 320), Math.max(asking || window.pet.action !== "" ? Style.space(270) : 0, words.implicitWidth + Style.space(28)))
    height: inside.implicitHeight + Style.space(20)
    x: window.within(window.px - width / 2, 12, window.width - width - 12)
    y: above ? window.py - window.petHeight * 0.55 - height : window.py + window.petHeight * 0.55
    radius: Math.max(Style.cornerRadius, Style.space(10))
    color: Commons.Color.popups.background
    border.color: Commons.Color.popups.border
    border.width: Math.max(1, Style.space(1))
    visible: opacity > 0
    opacity: wanted ? 1 : 0
    scale: wanted ? 1 : 0.97
    Behavior on opacity { NumberAnimation { duration: Style.duration(card.wanted ? 180 : 120); easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }

    Column {
      id: inside
      anchors.centerIn: parent
      width: parent.width - Style.space(28)
      spacing: Style.space(8)
      Text {
        id: words
        width: Math.min(implicitWidth, inside.width)
        // Whatever the assistant sends is shown as plain text, never as markup.
        textFormat: Text.PlainText
        text: card.shown
        wrapMode: Text.Wrap
        maximumLineCount: card.asking ? 60 : 12 // what is being allowed is never cut
        elide: Text.ElideRight
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.body
      }
      Button {
        visible: window.pet.action !== "" && window.pet.action !== "confirm"
        bordered: true
        text: window.pet.t(window.pet.action === "voice" ? "action.voice" : "action.login")
        onClicked: window.pet.act()
      }
      Text {
        visible: card.asking
        width: inside.width
        textFormat: Text.PlainText
        text: window.pet.t("confirm.question")
        wrapMode: Text.Wrap
        color: Commons.Color.popups.text
        font.family: Style.font.family
        font.pixelSize: Style.font.body
        font.bold: true
      }
      Row {
        visible: card.asking
        spacing: Style.space(8)
        Button { bordered: true; text: window.pet.t("confirm.no"); onClicked: window.pet.answer(false) }
        Button { bordered: true; text: window.pet.t("confirm.yes"); onClicked: window.pet.answer(true) }
      }
    }
  }
}
