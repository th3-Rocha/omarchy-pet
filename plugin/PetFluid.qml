import QtQuick
import "art/PetRig.js" as Rig
import "art/PetData.js" as Data

// The fluid version: the traced drawing, bent and repainted on every frame.
Canvas {
  id: root

  property string mood: "idle"  // idle, listen, think, talk
  property real level: 0        // loudness, 0 to 1
  property real speed: 0        // how fast it is flying, 0 to 1
  property bool calm: false

  readonly property var goals: ({
    idle: { rate: 2.6, energy: 0.95, perk: 0, nod: 0, joy: 0 },
    listen: { rate: 1.7, energy: 0.45, perk: 1, nod: -0.1, joy: 1 },
    think: { rate: 3.4, energy: 0.8, perk: -0.4, nod: 0.09, joy: 0 },
    look: { rate: 1.2, energy: 0.25, perk: 0.9, nod: -0.05, joy: 0 },
    talk: { rate: 3.0, energy: 0.9, perk: 0.15, nod: 0, joy: 0.6 }
  })
  property var pose: Rig.pose()
  property real clock: 0
  property real pending: 0
  property var blinkAt: [2, 2.1, 2.05]
  property real winkAt: 3
  property real glanceAt: 1
  property real glanceX: 0
  property real glanceY: 0
  property real voice: 0

  function near(now, goal, rate, dt) { return now + (goal - now) * (1 - Math.exp(-rate * dt)) }
  function lid(at) {
    var t = clock - at
    return t < 0 || t > 0.24 ? 0 : t < 0.08 ? t / 0.08 : t < 0.12 ? 1 : 1 - (t - 0.12) / 0.12
  }

  function advance(dt) {
    clock += dt
    var p = pose, g = goals[mood] || goals.idle, hush = calm ? 0.35 : 1
    p.phase += dt * hush * (near(p.rate || g.rate, g.rate, 3, dt) + speed * 2.4)
    p.rate = near(p.rate || g.rate, g.rate, 3, dt)
    voice = near(voice, level, level > voice ? 40 : 18, dt)
    p.energy = near(p.energy, (g.energy + speed * 0.3 + (mood === "listen" ? voice * 0.5 : 0)) * hush, 3, dt)
    p.perk = near(p.perk, g.perk + (mood === "listen" ? voice * 0.4 : 0), 5, dt)
    p.nod = near(p.nod, g.nod + (mood === "talk" ? Math.sin(clock * 5.2) * 0.05 * voice : 0), 7, dt)
    p.joy = near(p.joy, g.joy, 5, dt)
    p.mouth = mood === "talk" ? voice : near(p.mouth, 0, 16, dt)
    p.squash = near(p.squash, mood === "talk" ? voice * 0.025 : 0, 14, dt)

    // The eyes blink one by one, almost together.
    for (var i = 0; i < 3; i++) {
      p.blink[i] = lid(blinkAt[i])
      if (clock > blinkAt[i] + 0.3) blinkAt[i] = clock + 1.8 + Math.random() * 4
    }
    p.wink = lid(winkAt)
    if (clock > winkAt + 0.3) winkAt = clock + 2.5 + Math.random() * 4
    if (clock > glanceAt) {
      glanceAt = clock + (mood === "think" ? 0.5 : 1.2) + Math.random() * 1.6
      var still = mood === "listen" || mood === "look" || (mood === "talk" && Math.random() < 0.6)
      glanceX = still ? -0.4 : Math.random() * 2 - 1
      glanceY = still ? 0 : mood === "think" ? -Math.random() : Math.random() * 1.4 - 0.7
    }
    p.lookX = near(p.lookX, glanceX, 16, dt)
    p.lookY = near(p.lookY, glanceY, 16, dt)
  }

  renderTarget: Canvas.FramebufferObject
  renderStrategy: Canvas.Cooperative

  onPaint: {
    var ctx = getContext("2d")
    ctx.reset()
    ctx.scale(width / 1420, height / 1270)
    ctx.translate(70, 120)
    ctx.fillRule = Qt.OddEvenFill
    Rig.paint(Data.PET, pose, function(color, name, draw) {
      ctx.fillStyle = color
      ctx.beginPath()
      draw(ctx)
      ctx.fill()
    }, null)
  }

  FrameAnimation {
    running: root.visible
    onTriggered: {
      // A fast monitor would repaint three times as often for no visible gain.
      root.pending += Math.min(frameTime, 0.05)
      if (root.pending < 0.0145) return
      root.advance(root.pending)
      root.pending = 0
      root.requestPaint()
    }
  }
}
