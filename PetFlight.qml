import QtQuick
import "art/Monitors.js" as Monitors

// Where the pet is and how it moves, in Hyprland's global pixels: one body for the whole
// desktop. Each monitor's PetWindow draws the part of it that is over that monitor.
Item {
  id: flight

  required property var screens   // each with name, x, y, width, height
  property var covered: []        // names of the monitors a fullscreen window hides
  property bool travel: true      // whether it goes to other monitors by itself
  property bool roam: true
  property bool calm: false
  property bool busy: false
  property bool hovered: false
  property bool out: true
  property point door: Qt.point(0, 0)
  property real petWidth: 260
  readonly property real petHeight: petWidth * 1270 / 1420
  signal gone()
  signal thrown()

  // Room around the center: to rest, and less to bounce.
  readonly property var room: ({ side: petWidth * 0.55, top: petHeight * 0.6 + 30, bottom: petHeight * 0.55 + 20 })
  readonly property var solid: ({ side: petWidth * 0.36, top: petHeight * 0.36 + 26, bottom: petHeight * 0.36 })

  // Flight: a spring towards a goal, so every change of mind stays smooth.
  property real px: door.x
  property real py: door.y
  property real vx: 0
  property real vy: 0
  property var way: []            // the points still to fly through
  property string here: ""        // the monitor it is over
  property real clock: 0
  property real nextTrip: 6
  property real leaving: 0        // seconds since it was sent home
  property real grown: 0          // 0 on the bar, 1 out
  property real facing: 1         // 1 looks left, as drawn; -1 looks right
  property int turned: 1
  property bool started: false
  property bool dragged: false
  property bool settled: false    // put somewhere by hand: stays there
  readonly property real flying: Math.min(1, Math.sqrt(vx * vx + vy * vy) / 260)

  // What the body feels, for everything that hangs from it.
  property bool loose: false      // thrown, and still sailing
  property real ax: 0
  property real ay: 0
  property real lastVx: 0
  property real lastVy: 0
  property real lastX: 0
  property real lastY: 0
  property real lean: 0
  property real leanSpeed: 0
  property real squash: 0
  property real squashSpeed: 0

  // What the eyes can look at.
  property point mouse: Qt.point(0, 0)
  property real mouseAt: -9       // when it last moved
  property bool mouseRush: false
  readonly property bool mouseFresh: clock - mouseAt < 2.5
  property var things: []

  function seen(event) {
    if (event.e === "mouse") {
      mouseRush = Math.abs(event.x - mouse.x) + Math.abs(event.y - mouse.y) > 160 && mouseAt > 0
      mouse = Qt.point(event.x, event.y)
      mouseAt = clock
    } else if (event.e === "things" && Array.isArray(event.boxes)) {
      var on = screens.filter(function(s) { return s.name === event.output })[0]
      if (!on) return
      things = event.boxes.slice(0, 20).map(function(b) {
        return { x: on.x + (b[0] + b[2] / 2) * on.width, y: on.y + (b[1] + b[3] / 2) * on.height, weight: 0.2 + Number(b[4]) }
      }).filter(function(t) {
        // The pet stands out too, but it doesn't stare at itself.
        return isFinite(t.x + t.y + t.weight) && (Math.abs(t.x - px) > petWidth * 0.55 || Math.abs(t.y - py) > petHeight * 0.55)
      })
    }
  }

  // A tap or a wall: the body gives, then springs back.
  function bump(force) { squashSpeed += force }

  // Thrown: sails over the seams between monitors and bounces off the desktop's outer edge.
  function sail(dt) {
    var slow = Math.exp(-1.1 * dt), steps = 4, h = dt / steps
    vx = within(vx * slow, -3600, 3600)
    vy = within(vy * slow, -3600, 3600)
    if (!Monitors.fits(screens, px, py, solid)) { loose = false; goTo(px, py); return }
    for (var i = 0; i < steps; i++) {
      if (Monitors.fits(screens, px + vx * h, py, solid)) px += vx * h
      else {
        if (Math.abs(vx) > 120) bump(-Math.min(1.6, Math.abs(vx) / 900))
        vx *= -0.62
      }
      if (Monitors.fits(screens, px, py + vy * h, solid)) py += vy * h
      else {
        if (Math.abs(vy) > 120) bump(Math.min(1.6, Math.abs(vy) / 900))
        vy *= -0.62
      }
    }
    if (vx * vx + vy * vy < 70 * 70) { loose = false; goTo(px, py) }
  }

  function feel(dt) {
    if (dragged) {
      vx += ((px - lastX) / dt - vx) * (1 - Math.exp(-22 * dt))
      vy += ((py - lastY) / dt - vy) * (1 - Math.exp(-22 * dt))
    }
    lastX = px
    lastY = py
    var quick = 1 - Math.exp(-30 * dt)
    ax += (within((vx - lastVx) / dt, -9000, 9000) - ax) * quick
    ay += (within((vy - lastVy) / dt, -9000, 9000) - ay) * quick
    lastVx = vx
    lastVy = vy
    leanSpeed += ((within(vx * 0.035, -20, 20) - lean) * 60 - leanSpeed * 7) * dt
    lean += leanSpeed * dt
    squashSpeed += (-squash * 380 - squashSpeed * 9) * dt
    squash = within(squash + squashSpeed * dt, -0.16, 0.16)
  }

  function within(value, low, high) { return Math.max(low, Math.min(Math.max(low, high), value)) }
  function goTo(x, y) {
    var spot = Monitors.rest(screens, x, y, room)
    if (spot) way = Monitors.route(screens, px, py, spot.x, spot.y, room)
  }
  function wander() {
    nextTrip = clock + 5 + Math.random() * 6
    var now = Monitors.at(screens, px, py)
    if (!roam || settled || calm || !now) return
    // It doesn't go and hide behind a fullscreen window.
    var next = travel ? Monitors.neighbours(screens, now, room).filter(function(s) { return covered.indexOf(s.name) < 0 }) : []
    if (next.length && Math.random() < 0.35) {
      var to = next[Math.floor(Math.random() * next.length)]
      goTo(to.x + to.width * (0.2 + 0.6 * Math.random()), to.y + to.height * (0.2 + 0.6 * Math.random()))
      nextTrip += 4
      return
    }
    var turn = Math.random() * 6.283, far = 220 + Math.random() * 420
    var spot = Monitors.rest([now], px + Math.cos(turn) * far, py + Math.sin(turn) * far * 0.6, room)
    way = [{ x: spot.x, y: spot.y }]
  }
  function drop() {
    settled = true
    goTo(px, py)
    loose = vx * vx + vy * vy > 200 * 200
    if (vx * vx + vy * vy > 1500 * 1500) thrown()
  }

  Component.onCompleted: { lastX = px; lastY = py; place() }
  onBusyChanged: if (busy) { if (!loose) goTo(px, py) } else nextTrip = clock + 4
  // A monitor went away or moved: back to where there is one.
  onScreensChanged: if (started && !dragged) { loose = false; goTo(px, py) }

  function place() {
    var s = Monitors.at(screens, px, py)
    if (s && s.name !== here) here = s.name
  }

  function step(dt) {
    var home = !out
    clock += dt
    if (!screens.length) return
    if (!started) {
      started = true
      goTo(door.x - 60, door.y + petHeight * 1.1 + 90)
    }
    var end = Monitors.at(screens, door.x, door.y) ? door : Monitors.rest(screens, door.x, door.y, room)
    if (home && leaving === 0) { loose = false; way = Monitors.route(screens, px, py, end.x, end.y, room) }
    leaving = home ? leaving + dt : 0
    // Sent home from another monitor, it flies there before it shrinks into the smiley.
    var close = Math.abs(end.x - px) + Math.abs(end.y - py) < 500 || leaving > 2.5
    if (!home || close) grown = Math.max(0, Math.min(1, grown + (home ? -dt / 0.45 : dt / 0.5) * (calm ? 9 : 1)))
    if (home && grown === 0) { gone(); return }
    if (dragged) { feel(dt); place(); return }
    if (loose) sail(dt)
    else {
      if (!home && !busy && !hovered && clock > nextTrip) wander()
      while (way.length > 1 && Math.abs(way[0].x - px) + Math.abs(way[0].y - py) < 420) way = way.slice(1)
      var goal = way[0] || { x: px, y: py }
      var pull = home ? (close ? 40 : 14) : clock < 1.5 ? 9 : 1.6, drag = 2 * Math.sqrt(pull)
      vx += ((goal.x - px) * pull - vx * drag) * dt
      vy += ((goal.y - py) * pull - vy * drag) * dt
      px += vx * dt
      py += vy * dt
    }
    feel(dt)
    place()
    if (Math.abs(vx) > (loose ? 60 : 28)) turned = vx < 0 ? 1 : -1
    facing += (turned - facing) * (1 - Math.exp(-9 * dt))
  }

  FrameAnimation { running: true; onTriggered: flight.step(Math.min(frameTime, 0.04)) }
}
