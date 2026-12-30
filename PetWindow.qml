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
    opacity: Math.min(1, window.flight.grown * 2.5)
    rotation: window.flight.lean + (Style.reduceMotion ? 0 : 1.6 * Math.sin(window.flight.clock * 1.3))
    scale: 0.12 + 0.88 * window.flight.grown * (2 - window.flight.grown)

    visible: window.drawn

    Loader {
      anchors.fill: parent
      transform: Scale { origin.x: body.width / 2; xScale: Math.abs(window.flight.facing) < 0.06 ? 0.06 : (window.flight.facing || 1) }
      sourceComponent: window.pet.animation === "frames" ? frames : fluid
    }
    Component { id: fluid; PetFluid { mind: window.mind } }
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

  Rectangle {
    id: card
    readonly property bool asking: window.pet.question !== null
    readonly property bool wanted: window.mine && window.pet.out && window.pet.bubble !== ""
    // Kept while it fades out.
    property string shown: ""
    readonly property bool over: window.py - window.petHeight * 0.55 - height > 40
    Connections {
      target: window.pet
      function onBubbleChanged() { if (window.pet.bubble) card.shown = window.pet.bubble }
    }
    Component.onCompleted: shown = window.pet.bubble

    width: Math.min(Style.space(asking ? 480 : 320), Math.max(asking || window.pet.action !== "" ? Style.space(270) : 0, words.implicitWidth + Style.space(28)))
    height: inside.implicitHeight + Style.space(20)
    x: Math.max(12, Math.min(window.width - width - 12, window.px - width / 2))
    y: over ? window.py - window.petHeight * 0.55 - height : window.py + window.petHeight * 0.55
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
