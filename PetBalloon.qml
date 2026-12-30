import QtQuick
import "art/Balloon.js" as Balloon

// What the pet says, in a balloon drawn anew for each thing it says. Whatever is put
// inside goes under the words.
Item {
  id: balloon

  property string words: ""
  property string heard: ""         // what the user said, small, over the words
  property real size: 17
  property real widest: 320
  property real narrowest: 0
  property int lines: 12
  property string face: ""          // the words' font, when not the pet's own lettering
  property string language: ""
  property point tip: Qt.point(0, 0) // where the tail points, in this item
  property int seed: 1
  default property alias more: column.data
  readonly property alias lettering: font.name

  FontLoader { id: font; source: "art/pet.ttf" }

  onWordsChanged: seed = 1 + Math.floor(Math.random() * 1e9)
  readonly property var shape: Balloon.around(column.width, column.height, seed)
  width: shape.width
  height: shape.height

  Canvas {
    id: canvas
    readonly property int room: 130
    x: -room
    y: -room
    width: balloon.width + 2 * room
    height: balloon.height + 2 * room
    property var shape: balloon.shape
    property real tx: Math.round(balloon.tip.x / 2) * 2
    property real ty: Math.round(balloon.tip.y / 2) * 2
    onShapeChanged: requestPaint()
    onTxChanged: requestPaint()
    onTyChanged: requestPaint()
    onPaint: {
      var c = getContext("2d")
      c.reset()
      c.translate(room, room)
      Balloon.paint(c, shape, { x: tx, y: ty }, Math.max(2.4, balloon.size * 0.17))
    }
  }

  Column {
    id: column
    x: balloon.shape.x
    y: balloon.shape.y
    width: Math.max(balloon.narrowest, text.width, said.visible ? said.width : 0)
    spacing: balloon.size * 0.5
    Text {
      id: said
      visible: balloon.heard !== ""
      x: (column.width - width) / 2
      width: Math.min(balloon.widest * 0.9, Math.ceil(all.implicitWidth) + 1, Math.max(balloon.size * 11, text.width))
      textFormat: Text.PlainText
      text: "“" + (balloon.language === "tr" ? balloon.heard.replace(/i/g, "İ") : balloon.heard) + "”"
      wrapMode: Text.Wrap
      horizontalAlignment: Text.AlignHCenter
      maximumLineCount: 4
      elide: Text.ElideRight
      color: "#6b6b6b"
      font.family: font.name
      font.pixelSize: balloon.size * 0.78
      font.hintingPreference: Font.PreferNoHinting
      Text { id: all; visible: false; textFormat: Text.PlainText; text: parent.text; font: parent.font }
    }
    Text {
      id: text
      x: balloon.face ? 0 : (column.width - width) / 2
      width: Math.min(balloon.widest, Math.ceil(measure.implicitWidth) + 1, balloon.face ? balloon.widest : Math.max(balloon.size * 9, Math.sqrt(measure.implicitWidth * balloon.size * 4.6)))
      // Whatever the assistant sends is shown as plain text, never as markup.
      textFormat: Text.PlainText
      // The lettering is all capitals, and Turkish tells i from ı by the dot.
      text: balloon.language === "tr" && !balloon.face ? balloon.words.replace(/i/g, "İ") : balloon.words
      wrapMode: Text.Wrap
      horizontalAlignment: balloon.face ? Text.AlignLeft : Text.AlignHCenter
      maximumLineCount: balloon.lines
      elide: Text.ElideRight
      color: "#111111"
      font.family: balloon.face || font.name
      font.pixelSize: balloon.face ? balloon.size * 0.78 : balloon.size
      font.hintingPreference: Font.PreferNoHinting
      Text { id: measure; visible: false; textFormat: Text.PlainText; text: parent.text; font: parent.font }
    }
  }
}
