import QtQuick
import "art/PetRig.js" as Rig
import "art/PetData.js" as Data
import "art/Turn.js" as Turn

// The fluid version: the traced drawing, bent as the PetMind says and repainted each time.
Canvas {
  id: root

  required property var mind
  property int side: 1       // 1 looks left, as drawn; -1 looks right
  property real turning: 0   // from that side to the other, 0 to 1
  onSideChanged: requestPaint()

  renderTarget: Canvas.FramebufferObject
  renderStrategy: Canvas.Cooperative

  onPaint: {
    var ctx = getContext("2d")
    ctx.reset()
    ctx.scale(width / 1420, height / 1270)
    ctx.translate(70, 120)
    if (side < 0) { ctx.translate(1280, 0); ctx.scale(-1, 1) }
    ctx.fillRule = Qt.OddEvenFill
    var turn = turning > 0 ? Turn.at(turning) : null
    root.mind.pose.under = !!turn // the face leaves its place, and what is under it shows
    Rig.paint(Data.PET, root.mind.pose, function(color, name, draw) {
      ctx.fillStyle = color
      ctx.beginPath()
      draw(turn ? Turn.pen(ctx, Turn.FRONT[name] ? turn.face : turn.body) : ctx)
      ctx.fill()
    }, null)
  }

  Connections {
    target: root.mind
    enabled: root.visible
    function onMoved() { root.requestPaint() }
  }
}
