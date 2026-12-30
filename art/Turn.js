.pragma library
// Turning around: the body is wrung like a towel, the top first, while the face goes round the
// front. at(p) says, for p from 0 (looking left, as drawn) to 1 (looking right), where a point
// of the drawing goes: { body(x, y), face(x, y) }, each returning [x, y].

var SECONDS = 0.8
var MIDDLE = 640, FACE = [174, 679] // the page's middle, and the face as drawn

function clamp(v) { return v < 0 ? 0 : v > 1 ? 1 : v }
function ease(v) { v = clamp(v); return v * v * (3 - 2 * v) }

// How far the face has gone, 0 to 1. It arrives before the lowest tentacles do.
function gone(p) { return ease(p * 1.25) }

function at(p) {
  var go = gone(p), near = Math.sin(Math.PI * go), side = go < 0.5 ? 1 : -1, size = 1 + 0.3 * near
  var cx = FACE[0] + 2 * (MIDDLE - FACE[0]) * go, cy = FACE[1] + 40 * near, tilt = -0.35 * side * near * (1 - near)
  var c = Math.cos(tilt) * size, s = Math.sin(tilt) * size
  return {
    body: function(x, y) {
      var q = Math.PI * ease(p * 1.75 - 0.75 * clamp((y - 60) / 940)), flat = Math.cos(q), wrung = Math.sin(q)
      flat = (flat < 0 ? -1 : 1) * (0.16 + 0.84 * Math.abs(flat)) // never quite wrung through
      return [MIDDLE + (x - MIDDLE) * flat + 70 * wrung * Math.sin(y / 170), y - 26 * wrung]
    },
    face: function(x, y) {
      var u = (x - FACE[0]) * side, v = y - FACE[1]
      return [cx + u * c - v * s, cy + u * s + v * c]
    }
  }
}

var FRONT = { mask: 1, face: 1, smile: 1, tongue: 1 } // the layers that go round the front

// A pen that draws on ctx with every point moved.
function pen(ctx, move) {
  return {
    moveTo: function(x, y) { var a = move(x, y); ctx.moveTo(a[0], a[1]) },
    bezierCurveTo: function(a, b, c, d, e, f) {
      var p = move(a, b), q = move(c, d), r = move(e, f)
      ctx.bezierCurveTo(p[0], p[1], q[0], q[1], r[0], r[1])
    },
    closePath: function() { ctx.closePath() }
  }
}
