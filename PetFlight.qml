import QtQuick
import "art/Turn.js" as Turn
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
  property bool live: true        // false: whoever made it calls step()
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
  property real grown: 0          // 0 not there, 1 there
  readonly property real shown: grown * grown * (3 - 2 * grown)
  property real facing: 1         // 1 looks left, as drawn; -1 looks right
  property int turned: 1          // the side it wants to look to
  property int side: 1            // the side it looked to before this turn
  property real turning: 0        // how far this turn is, 0 to 1
  property bool started: false
  property bool dragged: false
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

  // The smiley is a mask. on: worn; held: pulled off, in the user's hand; loose: falling or
  // lying about; back: the pet has reached it and is putting it on.
  property string mask: "on"
  readonly property bool bare: mask !== "on"
  readonly property real unit: petWidth / 1420    // one unit of the drawing
  readonly property real faceX: px + facing * (244 * unit - petWidth / 2)
  readonly property real faceY: py + 799 * unit - petHeight / 2
  readonly property real maskSize: 176 * unit
  property real mx: 0
  property real my: 0
  property real mvx: 0
  property real mvy: 0
  property real lastMx: 0
  property real lastMy: 0
  property real maskTurn: 0       // degrees
  property bool landed: false
  property real maskClock: 0      // seconds in this state
  property real seekAt: 0
  property var spot: null         // where the pet was, to go back there

  // The hand pulls at the mask; past a point it comes off.
  function pull(x, y) {
    if (!out) return
    if (mask === "on") {
      if (Math.abs(x - faceX) + Math.abs(y - faceY) < Math.max(36, petWidth * 0.2)) return
      spot = { x: px, y: py }
      loose = false
      way = []
      bump(-1.5)
      mvx = mvy = 0
    }
    if (mask !== "held") { mask = "held"; maskClock = 0; lastMx = x; lastMy = y }
    mx = x
    my = y
  }
  function letGo() {
    if (mask !== "held") return
    mask = "loose"
    maskClock = 0
    landed = false
    mvx = within(mvx, -2600, 2600)
    mvy = within(mvy, -2600, 2600)
    var r = maskSize / 2, room = { side: r, top: r, bottom: r }
    if (!Monitors.fits(screens, mx, my, room)) {
      var near = Monitors.rest(screens, mx, my, room)
      if (near) { mx = near.x; my = near.y }
    }
  }
  function maskOn() {
    mask = "on"
    maskTurn = 0
    bump(1)
    if (spot) goTo(spot.x, spot.y)
    nextTrip = clock + 5
  }

  function fall(dt) {
    var r = maskSize / 2, room = { side: r, top: r, bottom: r }, steps = 4, h = dt / steps
    for (var i = 0; i < steps && !landed; i++) {
      mvy += 2800 * h
      if (Monitors.fits(screens, mx + mvx * h, my, room)) mx += mvx * h
      else mvx *= -0.5
      if (Monitors.fits(screens, mx, my + mvy * h, room)) my += mvy * h
      else if (mvy > 0) {
        if (mvy < 150) { landed = Math.abs(mvx) < 25; mvy = 0 } else mvy *= -0.45
        mvx *= 0.8
      } else mvy *= -0.3
    }
    if (!landed) maskTurn += mvx / r * 57.3 * dt
  }

  // The mask's own moment in each step, and the pet going after it.
  function mind(dt) {
    if (!out) return // it fades with the pet, wherever it is
    maskClock += dt
    if (!Monitors.at(screens, mx, my) && mask !== "held") mask = "back"
    if (mask === "held") {
      var quick = 1 - Math.exp(-22 * dt)
      mvx += ((mx - lastMx) / dt - mvx) * quick
      mvy += ((my - lastMy) / dt - mvy) * quick
      lastMx = mx
      lastMy = my
    } else if (mask === "loose") {
      fall(dt)
      var far = Math.sqrt((mx - faceX) * (mx - faceX) + (my - faceY) * (my - faceY))
      if (!dragged && (landed && far < petWidth * 0.62 + 30 || maskClock > 15)) { mask = "back"; maskClock = 0 }
    } else {
      // A tentacle too quick to see brings it up to the face.
      var pull = 1 - Math.exp(-(6 + maskClock * 22) * dt)
      mx += (faceX - mx) * pull
      my += (faceY - my) * pull
      maskTurn -= maskTurn * pull
      if (Math.abs(mx - faceX) + Math.abs(my - faceY) < 8) maskOn()
      return
    }
    if (clock > seekAt && !loose && !(mask === "loose" && maskClock < 0.7)) {
      seekAt = clock + 0.2
      // It hovers close to the hand that has it, and right over it once it lies there.
      var side = px > mx ? 1 : -1, off = mask === "held" ? petWidth * 0.95 : petWidth * 0.33
      goTo(mx + side * off, my - (mask === "held" ? 0 : petHeight * 0.2))
    }
  }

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
  // Off for a stroll: somewhere else on this monitor or on one next to it, away from the pointer.
  function wander() {
    nextTrip = clock + 3 + Math.random() * 6
    var now = Monitors.at(screens, px, py)
    if (!roam || calm || !now) return
    // It doesn't go and hide behind a fullscreen window.
    var next = travel ? Monitors.neighbours(screens, now, room).filter(function(s) { return covered.indexOf(s.name) < 0 }) : []
    var on = next.length && Math.random() < 0.35 ? next[Math.floor(Math.random() * next.length)] : now, best = null
    for (var i = 0; i < 5; i++) {
      var spot = Monitors.rest([on], on.x + on.width * Math.random(), on.y + on.height * Math.random(), room)
      var clear = Math.min(1, Math.max(Math.abs(spot.x - mouse.x) / petWidth, Math.abs(spot.y - mouse.y) / petHeight))
      var far = Math.min(1, (Math.abs(spot.x - px) + Math.abs(spot.y - py)) / 500)
      spot.good = 2 * clear + far + 0.4 * Math.random()
      if (!best || spot.good > best.good) best = spot
    }
    goTo(best.x, best.y)
    if (on !== now) nextTrip += 3
  }
  // Put somewhere by hand: it stays for a moment, then goes on.
  function drop() {
    nextTrip = clock + 15 + Math.random() * 10
    goTo(px, py)
    loose = vx * vx + vy * vy > 200 * 200
    if (vx * vx + vy * vy > 1500 * 1500) thrown()
  }

  onBusyChanged: if (bare) return; else if (busy) { if (!loose) goTo(px, py) } else nextTrip = clock + 4
  // A monitor went away or moved: back to where there is one.
  onScreensChanged: if (started && !dragged) { loose = false; goTo(px, py) }

  // Somewhere on the monitor that called it, away from the pointer.
  function appear() {
    var on = Monitors.at(screens, door.x, door.y) || screens[0], best = null
    for (var i = 0; i < 6; i++) {
      var spot = Monitors.rest([on], on.x + on.width * Math.random(), on.y + on.height * (0.25 + 0.6 * Math.random()), room)
      spot.far = Math.abs(spot.x - mouse.x) + Math.abs(spot.y - mouse.y) + Math.abs(spot.x - door.x) * 0.3
      if (!best || spot.far > best.far) best = spot
    }
    px = lastX = best.x
    py = lastY = best.y
    way = []
    nextTrip = clock + 6
    place()
  }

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
      appear()
    }
    // It comes and goes where it is, slowly, as if it had been there all along.
    grown = Math.max(0, Math.min(1, grown + (home ? -dt / 1.3 : dt / 2.2) * (calm ? 4 : 1)))
    if (home && grown === 0) { gone(); return }
    if (bare) mind(dt)
    if (dragged) { feel(dt); place(); return }
    if (loose) sail(dt)
    else {
      if (!home && !busy && !hovered && !bare && clock > nextTrip) wander()
      while (way.length > 1 && Math.abs(way[0].x - px) + Math.abs(way[0].y - py) < 420) way = way.slice(1)
      var goal = way[0] || { x: px, y: py }
      var pull = bare ? 5 : 1.6, drag = 2 * Math.sqrt(pull)
      vx += ((goal.x - px) * pull - vx * drag) * dt
      vy += ((goal.y - py) * pull - vy * drag) * dt
      px += vx * dt
      py += vy * dt
    }
    feel(dt)
    place()
    if (Math.abs(vx) > (loose ? 60 : 28)) turned = vx < 0 ? 1 : -1
    turning = Math.max(0, Math.min(1, turning + (turned === side ? -dt : dt) / Turn.SECONDS * (calm ? 4 : 1)))
    if (turning === 1) { side = -side; turning = 0 }
    facing = side * (1 - 2 * Turn.gone(turning))
  }

  FrameAnimation { running: flight.live; onTriggered: flight.step(Math.min(frameTime, 0.04)) }
}
