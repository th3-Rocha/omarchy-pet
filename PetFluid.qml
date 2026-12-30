import QtQuick
import "art/PetRig.js" as Rig
import "art/PetData.js" as Data

// The fluid version: the traced drawing, bent as the PetMind says and repainted each time.
Canvas {
  id: root

  required property var mind

  renderTarget: Canvas.FramebufferObject
  renderStrategy: Canvas.Cooperative

  onPaint: {
    var ctx = getContext("2d")
    ctx.reset()
    ctx.scale(width / 1420, height / 1270)
    ctx.translate(70, 120)
    ctx.fillRule = Qt.OddEvenFill
    Rig.paint(Data.PET, root.mind.pose, function(color, name, draw) {
      ctx.fillStyle = color
      ctx.beginPath()
      draw(ctx)
      ctx.fill()
    }, null)
  }

  Connections {
    target: root.mind
    enabled: root.visible
    function onMoved() { root.requestPaint() }
  }
}
