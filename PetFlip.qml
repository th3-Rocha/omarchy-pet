import QtQuick

// Which drawing the frame-by-frame pet shows now, the same in every window.
Item {
  id: root

  property bool active: true
  property string mood: "idle"
  property real level: 0
  property real speed: 0
  property bool calm: false

  readonly property var counts: ({ idle: 8, blink: 8, listen: 6, think: 8, bare: 8, talk0: 6, talk1: 6, talk2: 6 })
  readonly property string sheet: mood === "talk" ? (level > 0.55 ? "talk2" : level > 0.22 ? "talk1" : "talk0")
    : mood === "idle" && blinking > 0 ? "blink" : (mood === "look" ? "listen" : mood in counts ? mood : "idle")
  property int frame: 0
  property int blinking: 0
  property int untilBlink: 20

  onMoodChanged: frame = 0

  Timer {
    interval: root.calm ? 260 : root.mood === "idle" ? 105 - 25 * root.speed : root.mood === "listen" ? 120 : 92
    running: root.active
    repeat: true
    onTriggered: {
      root.frame++
      if (root.blinking > 0) root.blinking--
      else if (--root.untilBlink <= 0) { root.blinking = 2; root.untilBlink = 18 + Math.floor(Math.random() * 30) }
    }
  }
}
