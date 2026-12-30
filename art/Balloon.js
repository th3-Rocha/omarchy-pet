.pragma library
// The speech balloon: a box drawn by hand, never the same twice. Everything comes from the seed,
// so a balloon keeps its shape for as long as it is up.

function dice(seed) {
  var s = (seed * 2654435761) >>> 0 || 1
  return function(a, b) {
    s ^= s << 13; s >>>= 0; s ^= s >>> 17; s ^= s << 5; s >>>= 0
    return a + (b - a) * s / 4294967296
  }
}

// A closed outline around w x h of writing: { width, height, points, x, y }, x and y being where the writing goes.
function around(w, h, seed) {
  var roll = dice(seed), i, k
  var a = w / 2, b = h / 2
  // From nearly an egg to nearly a box, each corner in its own way.
  var square = roll(2.5, 6), corners = []
  for (i = 0; i < 4; i++) corners.push(square * roll(0.6, 1.5))
  var waves = []
  for (i = 2; i < 6; i++) waves.push([i, roll(0.006, 0.03) * (i < 4 ? 1 : 0.6), roll(0, 6.28)])
  var lean = roll(-0.05, 0.05), taper = roll(-0.06, 0.06), count = 160, points = []
  for (i = 0; i < count; i++) {
    var t = i / count * 2 * Math.PI, c = Math.cos(t), s = Math.sin(t)
    var n = corners[Math.floor(t / (Math.PI / 2)) % 4]
    var r = 1
    for (k = 0; k < waves.length; k++) r += waves[k][1] * Math.sin(waves[k][0] * t + waves[k][2])
    var x = Math.sign(c) * Math.pow(Math.abs(c), 2 / n) * r, y = Math.sign(s) * Math.pow(Math.abs(s), 2 / n) * r
    points.push([a * x * (1 + taper * y) + lean * b * y, b * y * (1 + taper * 0.5 * x)])
  }
  points = evenly(points, 64)
  // A hand that shakes a little, whatever the size.
  var drift = roll(0, 6.28), shake = roll(1.2, 3)
  for (i = 0; i < points.length; i++) {
    var turn = i / points.length * 2 * Math.PI, by = 1 + shake * (Math.sin(7 * turn + drift) + 0.6 * Math.sin(11 * turn + 2 * drift)) / Math.max(110, a + b)
    points[i][0] *= by
    points[i][1] *= by
  }
  count = points.length
  // Grown until all of the writing is inside, with some air.
  var grow = 1, air = 9
  for (i = 0; i <= 10; i++) {
    var f = i / 5 - 1
    var edge = [[a * f, -b], [a * f, b], [-a, b * f], [a, b * f]]
    for (k = 0; k < 4; k++) grow = Math.max(grow, 1 / reach(points, edge[k]))
  }
  var left = 0, top = 0, right = 0, bottom = 0
  for (i = 0; i < count; i++) {
    var p = points[i]
    p[0] = p[0] * grow + Math.sign(p[0]) * air
    p[1] = p[1] * grow + Math.sign(p[1]) * air
    left = Math.min(left, p[0]); right = Math.max(right, p[0]); top = Math.min(top, p[1]); bottom = Math.max(bottom, p[1])
  }
  for (i = 0; i < count; i++) { points[i][0] -= left; points[i][1] -= top }
  return { width: right - left, height: bottom - top, points: points, x: -left - a, y: -top - b, bend: roll(-1, 1), base: roll(0.8, 1.2) }
}

// The same closed line with its points at equal distances.
function evenly(points, count) {
  var n = points.length, long = [0], i
  for (i = 0; i < n; i++) { var p = points[i], q = points[(i + 1) % n]; long.push(long[i] + Math.hypot(q[0] - p[0], q[1] - p[1])) }
  var out = [], at = 0
  for (i = 0; i < count; i++) {
    var want = long[n] * i / count
    while (long[at + 1] < want) at++
    var f = (want - long[at]) / (long[at + 1] - long[at] || 1), a = points[at], b = points[(at + 1) % n]
    out.push([a[0] + (b[0] - a[0]) * f, a[1] + (b[1] - a[1]) * f])
  }
  return out
}

// How far the outline is along the way to a point: 1 on it, more when the point is inside.
function reach(points, to) {
  for (var i = 0; i < points.length; i++) {
    var p = points[i], q = points[(i + 1) % points.length]
    var dx = q[0] - p[0], dy = q[1] - p[1], cross = to[0] * dy - to[1] * dx
    if (!cross) continue
    var s = (p[0] * dy - p[1] * dx) / cross, u = (p[0] * to[1] - p[1] * to[0]) / cross
    if (s > 0 && u >= 0 && u <= 1) return s
  }
  return 1
}

// The outline with its tail pulled out towards a point: a list of points and, between the two feet, the tip.
function withTail(shape, tip) {
  var pts = shape.points, n = pts.length, cx = shape.width / 2, cy = shape.height / 2, i
  if (tip.x > -8 && tip.x < shape.width + 8 && tip.y > -8 && tip.y < shape.height + 8) return { points: pts, tail: null }
  // It grows from the side facing the tip, and from the part of that side nearest to it.
  var best = 0, near = 1e9, from = [Math.max(shape.width * 0.2, Math.min(shape.width * 0.8, tip.x)), Math.max(shape.height * 0.25, Math.min(shape.height * 0.75, tip.y))]
  for (i = 0; i < n; i++) {
    var d = Math.abs(pts[i][0] - from[0]) * (Math.abs(tip.y - cy) / shape.height > Math.abs(tip.x - cx) / shape.width ? 1 : 0.4)
      + Math.abs(pts[i][1] - tip.y) * 0.6 + Math.abs(pts[i][0] - tip.x) * 0.2
    if (d < near) { near = d; best = i }
  }
  var half = Math.min(15 * shape.base, shape.width * 0.13), a = best, b = best
  function far(j) { var p = pts[(j + n) % n], q = pts[best]; return Math.hypot(p[0] - q[0], p[1] - q[1]) }
  while (far(a) < half && best - a < 12) a--
  while (far(b) < half && b - best < 12) b++
  var out = []
  for (i = b; i <= a + n; i++) out.push(pts[i % n])
  var foot = pts[best], dx = tip.x - foot[0], dy = tip.y - foot[1], long = Math.hypot(dx, dy) || 1, most = Math.min(long, 120)
  var end = [foot[0] + dx / long * most, foot[1] + dy / long * most], swing = shape.bend * most * 0.16
  var mid = [(foot[0] + end[0]) / 2 - dy / long * swing, (foot[1] + end[1]) / 2 + dx / long * swing]
  return { points: out, tail: { tip: end, mid: mid } }
}

function paint(c, shape, tip, ink) {
  var drawn = withTail(shape, tip), p = drawn.points, n = p.length, i
  c.lineJoin = "round"
  c.lineCap = "round"
  c.beginPath()
  c.moveTo(p[0][0], p[0][1])
  for (i = 1; i < n - 1; i++) c.quadraticCurveTo(p[i][0], p[i][1], (p[i][0] + p[i + 1][0]) / 2, (p[i][1] + p[i + 1][1]) / 2)
  c.lineTo(p[n - 1][0], p[n - 1][1])
  if (drawn.tail) {
    var t = drawn.tail, a = p[n - 1], b = p[0], w = [(b[0] - a[0]) * 0.2, (b[1] - a[1]) * 0.2]
    c.quadraticCurveTo(t.mid[0] - w[0], t.mid[1] - w[1], t.tip[0], t.tip[1])
    c.quadraticCurveTo(t.mid[0] + w[0], t.mid[1] + w[1], b[0], b[1])
  }
  c.closePath()
  c.fillStyle = "#ffffff"
  c.fill()
  c.strokeStyle = "#111111"
  c.lineWidth = ink
  c.stroke()
}
