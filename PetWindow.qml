import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.Commons
import qs.Commons as Commons
import qs.Ui

// A see-through layer over one monitor, showing the part of the pet that is there. It lets every click by, except on the
// pet and its bubble. On the Top layer, so a fullscreen game or video covers it.
PanelWindow {
  id: window

  required property var modelData  // the monitor
  required property var pet
  required property var flight
  required property var mind
  required property var flip

  screen: modelData
  color: "transparent"
  exclusionMode: ExclusionMode.Ignore
  anchors { top: true; bottom: true; left: true; right: true }
  WlrLayershell.layer: WlrLayer.Top
  WlrLayershell.namespace: "omarchy-pet"
  WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
  mask: Region {
    Region { item: hit }
    Region { item: smiley }
    Region { item: card.visible ? card : null }
  }

  // This monitor's corner in the global pixels the flight works in.
  readonly property real left: modelData.x
  readonly property real above: modelData.y
  readonly property real petWidth: flight.petWidth
  readonly property real petHeight: flight.petHeight
  readonly property real px: flight.px - left
  readonly property real py: flight.py - above
  readonly property bool mine: flight.here === modelData.name

  // On screen only while the pet is over this monitor or about to be, and for as long as
  // a drag that began here lasts, because that drag belongs to this window.
  function reaches(margin) {
    return px > -margin && px < modelData.width + margin && py > -margin && py < modelData.height + margin
  }
  readonly property real speed: Math.abs(flight.vx) + Math.abs(flight.vy)
  visible: mine || dragging.active || pulling.active || masked(200 + Math.abs(flight.mvx) * 0.3) || reaches(petWidth + 160 + speed * 0.5) || pet.lookingAt === modelData.name
  readonly property real mx: flight.mx - left
  readonly property real my: flight.my - above
  function masked(margin) {
    return flight.bare && mx > -margin && mx < modelData.width + margin && my > -margin && my < modelData.height + margin
  }
  readonly property bool drawn: reaches(petWidth)

  Item {
    id: body
    readonly property real bob: Style.reduceMotion ? 0 : 7 * Math.sin(window.flight.clock * 1.9) * window.flight.grown
    width: window.petWidth
    height: window.petHeight
    x: window.px - width / 2
    y: window.py - height / 2 + bob
    opacity: window.flight.shown
    rotation: window.flight.lean + (Style.reduceMotion ? 0 : 1.6 * Math.sin(window.flight.clock * 1.3))

    visible: window.drawn

    Loader {
      anchors.fill: parent
      transform: Scale { origin.x: body.width / 2; xScale: window.pet.animation !== "frames" ? 1 : Math.abs(window.flight.facing) < 0.06 ? 0.06 : (window.flight.facing || 1) }
      sourceComponent: window.pet.animation === "frames" ? frames : fluid
    }
    Component { id: fluid; PetFluid { mind: window.mind; side: window.flight.side; turning: window.flight.turning } }
    Component { id: frames; PetFrames { flip: window.flip } }
  }

  // Only the body takes clicks, not the empty corners around the tentacles.
  Item {
    id: hit
    x: window.px - width / 2
    y: window.py - height / 2 + window.petHeight * 0.06
    width: window.pet.out ? window.petWidth * 0.72 : 0
    height: window.pet.out ? window.petHeight * 0.66 : 0

    HoverHandler {
      cursorShape: Qt.PointingHandCursor
      onHoveredChanged: window.flight.hovered = hovered
    }
    TapHandler { enabled: !over.hovered; onTapped: { window.flight.bump(0.9); window.pet.poke() } }
    TapHandler { acceptedButtons: Qt.RightButton; onTapped: window.pet.leave() }
    // Beyond this window the pointer still reports here until the button goes up.
    DragHandler {
      id: dragging
      target: null
      enabled: active || !over.hovered // on the smiley it is the mask that gives way
      property point grip
      onActiveChanged: {
        window.flight.dragged = active
        if (active) grip = Qt.point(window.px - centroid.scenePressPosition.x, window.py - centroid.scenePressPosition.y)
        else window.flight.drop()
      }
      onCentroidChanged: if (active) {
        window.flight.px = centroid.scenePosition.x + grip.x + window.left
        window.flight.py = centroid.scenePosition.y + grip.y + window.above
      }
    }
  }

  // The smiley: worn it is only a place to grab, and off it is a thing of its own.
  Item {
    id: smiley
    readonly property bool off: window.flight.bare
    width: window.pet.out ? window.flight.maskSize * 1.15 : 0
    height: width
    x: (off ? window.mx : window.flight.faceX - window.left) - width / 2
    y: (off ? window.my : window.flight.faceY - window.above) - height / 2

    Image {
      anchors.centerIn: parent
      opacity: window.flight.shown
      visible: smiley.off && window.masked(window.flight.maskSize)
      width: 164 * window.flight.unit
      height: 176 * window.flight.unit
      sourceSize: Qt.size(164, 176)
      source: Qt.resolvedUrl("art/face.svg")
      rotation: window.flight.maskTurn
      smooth: true
      mipmap: true
    }

    HoverHandler { id: over; cursorShape: smiley.off ? Qt.OpenHandCursor : Qt.PointingHandCursor }
    TapHandler { enabled: !smiley.off; onTapped: { window.flight.bump(0.9); window.pet.poke() } }
    TapHandler { acceptedButtons: Qt.RightButton; onTapped: window.pet.leave() }
    DragHandler {
      id: pulling
      target: null
      onActiveChanged: if (!active) window.flight.letGo()
      onCentroidChanged: if (active) window.flight.pull(centroid.scenePosition.x + window.left, centroid.scenePosition.y + window.above)
    }
  }

  // While it looks at the screen, the whole monitor says so.
  Rectangle {
    anchors.fill: parent
    color: "transparent"
    border.color: Commons.Color.accent
    border.width: 4
    opacity: window.pet.lookingAt === window.modelData.name ? 1 : 0
    visible: opacity > 0
    Behavior on opacity { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }
  }

  // Beside the face, on the side it looks to, with the tail reaching for the smile.
  PetBalloon {
    id: card
    readonly property bool asking: window.pet.question !== null
    readonly property bool wanted: window.mine && window.pet.out && window.pet.bubble !== ""
    // Kept while it fades out.
    property string shown: ""
    property string kept: ""
    Connections {
      target: window.pet
      function onBubbleChanged() { if (window.pet.bubble) { card.shown = window.pet.bubble; card.kept = window.pet.heard } }
      function onHeardChanged() { if (window.pet.bubble) card.kept = window.pet.heard }
    }
    Component.onCompleted: { shown = window.pet.bubble; kept = window.pet.heard }

    readonly property real fx: window.flight.faceX - window.left
    readonly property real fy: window.flight.faceY - window.above + body.bob
    readonly property bool over: fy - window.petHeight * 0.24 - height > 34
    words: shown
    heard: asking ? "" : kept
    size: Style.font.body * 1.45
    widest: Style.space(asking ? 440 : 340)
    narrowest: asking || window.pet.action !== "" ? Style.space(230) : 0
    lines: asking ? 60 : 12 // what is being allowed is never cut
    // A command is shown letter by letter as it is, not in capitals.
    face: asking ? Style.font.family : ""
    language: window.pet.language
    x: Math.max(12, Math.min(window.width - width - 12, fx - width / 2 - window.flight.facing * (width / 2 - window.petWidth * 0.1)))
    y: Math.max(38, Math.min(window.height - height - 12, over ? fy - window.petHeight * 0.24 - height : fy + window.petHeight * 0.2))
    tip: Qt.point(fx - x - window.flight.facing * window.petWidth * 0.02, fy - y + window.petHeight * (over ? -0.09 : 0.09))
    visible: opacity > 0
    opacity: wanted ? 1 : 0
    scale: wanted ? 1 : 0.97
    Behavior on opacity { NumberAnimation { duration: Style.duration(card.wanted ? 180 : 120); easing.type: Easing.OutCubic } }
    Behavior on scale { NumberAnimation { duration: Style.duration(180); easing.type: Easing.OutCubic } }

    PetButton {
      visible: window.pet.action !== "" && window.pet.action !== "confirm"
      anchors.horizontalCenter: parent.horizontalCenter
      lettering: card.lettering
      size: card.size
      text: window.pet.action === "voice" ? window.pet.t(window.pet.voiceAgain ? "action.voice-again" : "action.voice") + ": " + window.pet.languageName(window.pet.voiceLanguage) : window.pet.t("action.login")
      onClicked: window.pet.act()
    }
    Text {
      visible: card.asking
      width: parent.width
      textFormat: Text.PlainText
      text: window.pet.t("confirm.question")
      wrapMode: Text.Wrap
      color: "#111111"
      font.family: card.lettering
      font.pixelSize: card.size
    }
    Row {
      visible: card.asking
      spacing: Style.space(10)
      PetButton { lettering: card.lettering; size: card.size; text: window.pet.t("confirm.no"); onClicked: window.pet.answer(false) }
      PetButton { lettering: card.lettering; size: card.size; text: window.pet.t("confirm.yes"); onClicked: window.pet.answer(true) }
    }
  }
}
