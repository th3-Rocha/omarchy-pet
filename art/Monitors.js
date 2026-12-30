// Where the pet can be on a desktop of several monitors, all in Hyprland's global
// pixels. A screen is anything with name, x, y, width and height. A body is the room
// the pet needs around its center: { side, top, bottom }.

function between(value, low, high) { return low > high ? (low + high) / 2 : Math.max(low, Math.min(high, value)) }

function at(screens, x, y) {
  for (var i = 0; i < screens.length; i++) {
    var s = screens[i]
    if (x >= s.x - 1 && x <= s.x + s.width + 1 && y >= s.y - 1 && y <= s.y + s.height + 1) return s
  }
  return null
}

// Whether a body there has no part past the outer edge. Over a seam is fine.
function fits(screens, x, y, body) {
  return !!(at(screens, x, y) && at(screens, x - body.side, y) && at(screens, x + body.side, y)
    && at(screens, x, y - body.top) && at(screens, x, y + body.bottom))
}

// The closest place where the whole body is on one screen, so it never rests over a seam.
function rest(screens, x, y, body) {
  var best = null
  for (var i = 0; i < screens.length; i++) {
    var s = screens[i]
    var px = between(x, s.x + body.side, s.x + s.width - body.side), py = between(y, s.y + body.top, s.y + s.height - body.bottom)
    var far = (px - x) * (px - x) + (py - y) * (py - y)
    if (!best || far < best.far) best = { x: px, y: py, screen: s, far: far }
  }
  return best
}

// Where to cross from one screen to the next, near (x, y), or null when they don't touch.
function gate(a, b, x, y, body) {
  var low = Math.max(a.y, b.y), high = Math.min(a.y + a.height, b.y + b.height)
  if (high - low >= body.top + body.bottom) {
    if (Math.abs(a.x + a.width - b.x) <= 2) return { x: b.x, y: between(y, low + body.top, high - body.bottom) }
    if (Math.abs(b.x + b.width - a.x) <= 2) return { x: a.x, y: between(y, low + body.top, high - body.bottom) }
  }
  low = Math.max(a.x, b.x)
  high = Math.min(a.x + a.width, b.x + b.width)
  if (high - low >= 2 * body.side) {
    if (Math.abs(a.y + a.height - b.y) <= 2) return { x: between(x, low + body.side, high - body.side), y: b.y }
    if (Math.abs(b.y + b.height - a.y) <= 2) return { x: between(x, low + body.side, high - body.side), y: a.y }
  }
  return null
}

function neighbours(screens, from, body) {
  return screens.filter(function(s) { return s !== from && gate(from, s, 0, 0, body) })
}

// The points to fly through from (x, y) to (tx, ty), the last one included. Between
// screens of different heights a straight line could leave the desktop, so it goes by the gates.
function route(screens, x, y, tx, ty, body) {
  var from = at(screens, x, y), to = at(screens, tx, ty), end = { x: tx, y: ty }
  if (!from || !to || from === to) return [end]
  var queue = [[from]], seen = [from]
  while (queue.length) {
    var path = queue.shift(), last = path[path.length - 1]
    if (last === to) {
      var points = []
      for (var i = 1; i < path.length; i++) {
        var g = gate(path[i - 1], path[i], x, y, body)
        points.push(g)
        x = g.x
        y = g.y
      }
      return points.concat([end])
    }
    neighbours(screens, last, body).forEach(function(s) {
      if (seen.indexOf(s) < 0) { seen.push(s); queue.push(path.concat([s])) }
    })
  }
  return [end]
}
