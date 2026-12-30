import QtQuick

// A button for the balloon, in the same ink.
Rectangle {
  id: button
  property alias text: label.text
  property string lettering: ""
  property real size: 17
  signal clicked()

  implicitWidth: label.implicitWidth + size * 1.6
  implicitHeight: label.implicitHeight + size * 0.6
  width: implicitWidth
  height: implicitHeight
  color: press.pressed ? "#e0cf3f" : over.hovered ? "#f0e955" : "#ffffff"
  border.color: "#111111"
  border.width: 2
  radius: size * 0.55
  rotation: -0.8

  Text {
    id: label
    anchors.centerIn: parent
    textFormat: Text.PlainText
    color: "#111111"
    font.family: button.lettering
    font.pixelSize: button.size
    font.hintingPreference: Font.PreferNoHinting
  }
  HoverHandler { id: over; cursorShape: Qt.PointingHandCursor }
  TapHandler { id: press; onTapped: button.clicked() }
}
