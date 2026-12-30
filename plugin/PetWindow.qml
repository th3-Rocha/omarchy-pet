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

  Component.onCompleted: {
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
      if (w.dragged) return
      if (!home && !w.busy && !hover.hovered && w.clock > w.nextTrip) w.wander()
      var x = home ? w.pet.door.x : w.gx, y = home ? w.pet.door.y : w.gy
      var pull = home ? 40 : w.clock < 1.5 ? 9 : 1.6, drag = 2 * Math.sqrt(pull)
      w.vx += ((x - w.px) * pull - w.vx * drag) * dt
      w.vy += ((y - w.py) * pull - w.vy * drag) * dt
      w.px += w.vx * dt
      w.py += w.vy * dt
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
    rotation: Math.max(-14, Math.min(14, window.vx * 0.035)) + (Style.reduceMotion ? 0 : 1.6 * Math.sin(window.clock * 1.3))
    scale: 0.12 + 0.88 * window.grown * (2 - window.grown)

    Loader {
      anchors.fill: parent
      transform: Scale { origin.x: body.width / 2; xScale: Math.abs(window.facing) < 0.06 ? 0.06 : window.facing }
      sourceComponent: window.pet.animation === "frames" ? frames : fluid
    }
    readonly property real flying: Math.min(1, Math.sqrt(window.vx * window.vx + window.vy * window.vy) / 260)
    Component { id: fluid; PetFluid { mood: window.pet.mood; level: window.pet.level; speed: body.flying; calm: Style.reduceMotion } }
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
    TapHandler { onTapped: window.pet.poke() }
    TapHandler { acceptedButtons: Qt.RightButton; onTapped: window.pet.leave() }
    DragHandler {
      target: null
      property point grip
      onActiveChanged: {
        window.dragged = active
        if (active) grip = Qt.point(window.px - centroid.scenePressPosition.x, window.py - centroid.scenePressPosition.y)
        else { window.settled = true; window.goTo(window.px, window.py) }
      }
      onCentroidChanged: if (active) {
        var x = centroid.scenePosition.x + grip.x, y = centroid.scenePosition.y + grip.y
        window.vx = window.vx * 0.7 + (x - window.px) * 6
        window.vy = window.vy * 0.7 + (y - window.py) * 6
        window.px = x
        window.py = y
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
