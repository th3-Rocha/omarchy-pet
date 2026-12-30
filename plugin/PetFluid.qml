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
  property var world: null      // the PetWindow, for where things are; without it the eyes just wander

  // Three eyes with a mind each, and the face as the fourth.
  property var gazes: [0, 1, 2, 3].map(function(i) {
    return { until: 0.4 * i, kind: "drift", x: 0, y: 0, spot: null, lookX: 0, lookY: 0, vx: 0, vy: 0 }
  })
  property var body: Rig.limp()
  property real pushX: 0
  property real pushY: 0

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

  // Picks what one eye looks at next. They choose alone, so they rarely agree.
  function choose(gaze) {
    var w = world, dice = Math.random(), things = w ? w.things : []
    gaze.until = clock + 0.5 + Math.random() * 2.4
    gaze.kind = "drift"
    if (mood === "listen" || mood === "look") { gaze.kind = "ahead"; return }
    if (w && w.mouseFresh && dice < 0.55) gaze.kind = "mouse"
    else if (things.length && dice < 0.88) {
      // What stands out more is looked at more often.
      var total = 0, i
      for (i = 0; i < things.length; i++) total += things[i].weight
      var at = Math.random() * total
      for (i = 0; i < things.length - 1 && at > things[i].weight; i++) at -= things[i].weight
      gaze.kind = "thing"
      gaze.spot = things[i]
      gaze.until += 0.8
    }
    var turn = Math.random() * 6.283, far = 0.3 + Math.random() * 0.7
    gaze.x = Math.cos(turn) * far
    gaze.y = Math.sin(turn) * far
  }

  function watch(dt) {
    for (var i = 0; i < 4; i++) {
      var gaze = gazes[i], w = world, x = gaze.x, y = gaze.y
      if (clock > gaze.until) choose(gaze)
      // A pointer that rushes by catches the eyes one after the other.
      else if (w && w.mouseRush && gaze.kind !== "mouse" && gaze.kind !== "ahead" && Math.random() < dt * 7) {
        gaze.kind = "mouse"
        gaze.until = clock + 1 + Math.random() * 1.5
      }
      if (gaze.kind === "ahead") { x = 0; y = 0 }
      else if (w && (gaze.kind === "mouse" || gaze.kind === "thing")) {
        var eye = i < 3 ? Data.PET.eyes[i] : { x: 174, y: 679 }
        var scale = width / 1420
        var ex = w.px + w.facing * ((eye.x + 70) * scale - width / 2), ey = w.py + (eye.y + 120) * scale - height / 2
        var dx = (gaze.kind === "mouse" ? w.mouse.x : gaze.spot.x) - ex, dy = (gaze.kind === "mouse" ? w.mouse.y : gaze.spot.y) - ey
        var d = Math.sqrt(dx * dx + dy * dy) + 1, reach = Math.min(1, d / 90)
        x = dx / d * reach * (w.facing < 0 ? -1 : 1)
        y = dy / d * reach
      }
      // Loose pupils: they dart, overshoot a little, and slosh when the body is shaken.
      gaze.vx += ((x - gaze.lookX) * 420 - gaze.vx * 27 + pushX * 90) * dt
      gaze.vy += ((y - gaze.lookY) * 420 - gaze.vy * 27 + pushY * 90) * dt
      gaze.lookX += gaze.vx * dt
      gaze.lookY += gaze.vy * dt
      var out = Math.sqrt(gaze.lookX * gaze.lookX + gaze.lookY * gaze.lookY)
      if (out > 1) { gaze.lookX /= out; gaze.lookY /= out; gaze.vx *= -0.3; gaze.vy *= -0.3 }
    }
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
    if (world) {
      // The body speeds up one way and everything loose is thrown the other way.
      var mirror = world.facing < 0 ? -1 : 1
      pushX = Math.max(-2.5, Math.min(2.5, (-world.ax / 2600 - world.vx / 1500) * mirror))
      pushY = Math.max(-2.5, Math.min(2.5, -world.ay / 2600 - world.vy / 1500))
      if (!calm) Rig.sway(body, pushX, pushY, dt)
      p.bend = body
      p.squash += world.squash
      watch(dt)
      p.eyes = [0, 1, 2].map(function(i) { return [gazes[i].lookX, gazes[i].lookY] })
      p.lookX = gazes[3].lookX
      p.lookY = gazes[3].lookY
      return
    }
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
