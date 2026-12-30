.pragma library
// The pet's skeleton. The traced outline (PetData.js) hangs on a dozen bendy
// chains, one per tentacle, and every Bezier point moves with the chains it is
// tied to, so ink, fill, eyes and spots bend together. Pure functions: QML draws
// it live, and tools/frames.mjs uses the same code to draw the frame-by-frame art.

var STEPS = 14 // joints per chain, after resampling

// Rest line from base to tip; amp: bend at the tip in radians; wave: how many
// waves travel along it; speed and phase: when it moves, compared with the others.
var CHAINS = [
  { name: "crest",  pts: [[470,400],[560,300],[530,190],[440,125],[342,93]],              amp: 0.55, wave: 0.55, speed: 1, phase: 0.0 },
  { name: "sail",   pts: [[650,470],[790,425],[930,415],[1035,330],[1015,190],[900,95],[788,57]], amp: 0.62, wave: 0.7, speed: 1, phase: 0.7 },
  { name: "arm",    pts: [[720,620],[800,645],[900,645],[1010,715],[1110,740],[1224,688]], amp: 0.60, wave: 0.8, speed: 1, phase: 1.7 },
  { name: "low",    pts: [[650,670],[740,760],[830,850],[920,855],[1006,831]],             amp: 0.38, wave: 0.7, speed: 1, phase: 2.5, stiff: 1 },
  { name: "behind", pts: [[765,740],[840,755],[880,830],[940,910],[1057,966]],             amp: 0.42, wave: 0.7, speed: 1, phase: 2.8, stiff: 1 },
  { name: "leg",    pts: [[490,730],[560,815],[640,860],[700,930],[758,1012]],             amp: 0.40, wave: 0.6, speed: 1, phase: 3.6, stiff: 1 },
  { name: "stub",   pts: [[690,800],[712,870],[692,940],[674,1002]],                       amp: 0.34, wave: 0.6, speed: 1, phase: 3.6, stiff: 1 },
  { name: "shin",   pts: [[310,700],[332,800],[380,900],[432,982]],                        amp: 0.42, wave: 0.6, speed: 1, phase: 4.6, stiff: 1 },
  { name: "twig",   pts: [[455,775],[428,850],[432,945]],                                  amp: 0.34, wave: 0.5, speed: 1, phase: 4.4, stiff: 1 },
  { name: "heel",   pts: [[290,775],[248,850],[236,988]],                                  amp: 0.45, wave: 0.6, speed: 1, phase: 5.2 },
  { name: "horn",   pts: [[112,648],[70,690],[74,740],[104,787]],                          amp: 0.50, wave: 0.5, speed: 1.5, phase: 0.4, head: 1 },
  { name: "chin",   pts: [[238,748],[220,785],[160,787]],                                  amp: 0.45, wave: 0.5, speed: 1.5, phase: 1.2, head: 1 }
]
var CORE = [[400,560],[620,600]]        // the trunk: a capsule that does not bend
var CORE_RADIUS = 95
var HEAD = [[255,550],[175,680]]        // turns around NECK, face included
var FACE = [174, 679], FACE_SIZE = [72, 80] // the ellipse around the face, its outline included
var NECK = [345, 580]
var CENTER = [560, 560]
var SMILE = { left: [139,699], right: [199,708], mid: [168,714] }

function clamp(v, a, b) { return v < a ? a : v > b ? b : v }
function ease(v) { v = clamp(v, 0, 1); return v * v * (3 - 2 * v) }

function segment(p, a, b) {
  var dx = b[0] - a[0], dy = b[1] - a[1]
  var t = clamp(((p[0] - a[0]) * dx + (p[1] - a[1]) * dy) / (dx * dx + dy * dy), 0, 1)
  var x = a[0] + t * dx - p[0], y = a[1] + t * dy - p[1]
  return { t: t, d: Math.sqrt(x * x + y * y) }
}

function spline(pts, t) {
  var n = pts.length - 1, f = t * n, i = Math.min(n - 1, Math.floor(f)); f -= i
  var p = [pts[Math.max(0, i - 1)], pts[i], pts[i + 1], pts[Math.min(n, i + 2)]], out = [0, 0]
  for (var k = 0; k < 2; k++)
    out[k] = 0.5 * (2 * p[1][k] + (p[2][k] - p[0][k]) * f + (2 * p[0][k] - 5 * p[1][k] + 4 * p[2][k] - p[3][k]) * f * f
      + (3 * p[1][k] - p[0][k] - 3 * p[2][k] + p[3][k]) * f * f * f)
  return out
}

// Evenly spaced joints, so a bend spreads evenly along the tentacle.
function joints(chain) {
  var fine = [], length = [0], out = [], i, j = 0
  for (i = 0; i <= 120; i++) {
    fine.push(spline(chain.pts, i / 120))
    if (i) length.push(length[i - 1] + Math.sqrt(Math.pow(fine[i][0] - fine[i - 1][0], 2) + Math.pow(fine[i][1] - fine[i - 1][1], 2)))
  }
  for (i = 0; i <= STEPS; i++) {
    var want = length[120] * i / STEPS
    while (j < 119 && length[j + 1] < want) j++
    var f = (want - length[j]) / Math.max(1e-6, length[j + 1] - length[j])
    out.push([fine[j][0] + f * (fine[j + 1][0] - fine[j][0]), fine[j][1] + f * (fine[j + 1][1] - fine[j][1])])
  }
  return out
}

var REST = CHAINS.map(joints)

// Which chains hold a point: [headWeight, chain, s, weight, chain, s, weight].
// Slow, so tools/build.mjs does it once and PetData.js ships the result.
function bind(p) {
  if (Math.pow((p[0] - FACE[0]) / FACE_SIZE[0], 2) + Math.pow((p[1] - FACE[1]) / (FACE_SIZE[1]), 2) < 1.12) return [1]
  var held = [], total = 0, i, j
  var trunk = Math.max(0, segment(p, CORE[0], CORE[1]).d - CORE_RADIUS)
  var trunkWeight = 1 / Math.pow(trunk * 1.6 + 6, 3)
  for (i = 0; i < CHAINS.length; i++) {
    var best = { d: 1e9 }, s = 0
    for (j = 0; j < STEPS; j++) {
      var hit = segment(p, REST[i][j], REST[i][j + 1])
      if (hit.d < best.d) { best = hit; s = (j + hit.t) / STEPS }
    }
    held.push([i, s, 1 / Math.pow(best.d + 6, 3)])
  }
  held.sort(function(a, b) { return b[2] - a[2] })
  held = held.slice(0, 3)
  for (i = 0; i < held.length; i++) total += held[i][2]
  total += trunkWeight
  var head = 1 - ease((segment(p, HEAD[0], HEAD[1]).d - 92) / 62)
  var out = [0]
  for (i = 0; i < held.length; i++) {
    var w = held[i][2] / total
    if (CHAINS[held[i][0]].head) head = Math.max(head, ease(w * 1.4))
    if (w > 0.03) out.push(held[i][0], Math.round(held[i][1] * 1000) / 1000, Math.round(w * 1000) / 1000)
  }
  out[0] = Math.round(head * 1000) / 1000
  return out
}

// --- physics: every chain is a row of springs that lags behind the body --------
var SPRING = 5200, DAMPING = 7, BENDY = 1.25 // BENDY: the most a tip turns, in radians

function limp() {
  return CHAINS.map(function() { return { turn: new Array(STEPS + 1).fill(0), speed: new Array(STEPS + 1).fill(0) } })
}

// Moves the springs on by dt seconds. (fx, fy) is the push felt by the tentacles, as the
// drawing sees it: 1 is a hard shake. Each joint pulls towards the one before it, so a
// jerk of the body runs down to the tip and comes back.
function sway(body, fx, fy, dt) {
  var steps = Math.max(1, Math.ceil(dt * 240)), h = dt / steps
  for (var i = 0; i < CHAINS.length; i++) {
    var rest = REST[i], turn = body[i].turn, speed = body[i].speed, give = SPRING * 0.016 / (CHAINS[i].head || CHAINS[i].stiff ? 2 : 1) // the legs cross each other, so they swing less
    for (var n = 0; n < steps; n++) {
      for (var j = 1; j <= STEPS; j++) {
        var cos = Math.cos(turn[j]), sin = Math.sin(turn[j])
        var dx = rest[j][0] - rest[j - 1][0], dy = rest[j][1] - rest[j - 1][1], len = Math.sqrt(dx * dx + dy * dy)
        var x = (dx * cos - dy * sin) / len, y = (dx * sin + dy * cos) / len
        var pull = turn[j - 1] - turn[j] + (j < STEPS ? turn[j + 1] - turn[j] : 0)
        speed[j] += (SPRING * pull - 45 * turn[j] - DAMPING * speed[j] + give * (x * fy - y * fx)) * h
      }
      for (j = 1; j <= STEPS; j++) {
        turn[j] += speed[j] * h
        if (Math.abs(turn[j]) > 3) { turn[j] = 3 * Math.sign(turn[j]); speed[j] = 0 }
      }
    }
  }
}

// A pose, everything at rest. phase is in radians and only ever grows.
function pose() {
  return { phase: 0, energy: 1, perk: 0, breathe: 1, nod: 0, squash: 0, mouth: 0, joy: 0,
           blink: [0, 0, 0], wink: 0, lookX: 0, lookY: 0,
           bare: false,             // without the smiley: an eye looks out where it was
           eyes: null, bend: null } // eyes: [x, y] for each of the three; bend: what limp() returned
}

function solve(state) {
  var chains = [], i, j
  for (i = 0; i < CHAINS.length; i++) {
    var c = CHAINS[i], rest = REST[i], at = [rest[0]], turn = [0]
    for (j = 1; j <= STEPS; j++) {
      var s = j / STEPS, grip = Math.pow(s, 1.25)
      var swing = Math.sin(state.phase * c.speed + c.phase - c.wave * 6.283 * s)
      var second = 0.28 * Math.sin(state.phase * c.speed * 2 + c.phase * 1.7 - c.wave * 9 * s)
      var angle = c.amp * grip * state.energy * (swing + second) + state.perk * grip * (i < 3 ? -0.32 : 0.2)
      if (state.bend) angle += BENDY * Math.tanh(state.bend[i].turn[j] / BENDY)
      var dx = rest[j][0] - rest[j - 1][0], dy = rest[j][1] - rest[j - 1][1]
      var cos = Math.cos(angle), sin = Math.sin(angle)
      at.push([at[j - 1][0] + dx * cos - dy * sin, at[j - 1][1] + dx * sin + dy * cos])
      turn.push(angle)
    }
    chains.push({ at: at, turn: turn })
  }
  var head = state.nod + 0.05 * state.breathe * Math.sin(state.phase + 2.2)
  var swell = 0.014 * state.breathe * Math.sin(state.phase * 1 + 0.6) + state.squash
  return { chains: chains, headCos: Math.cos(head), headSin: Math.sin(head),
           lift: 5 * state.breathe * Math.sin(state.phase + 1.4), sx: 1 + swell, sy: 1 - swell }
}

function place(solved, x, y, b) {
  var ox = 0, oy = 0, k
  for (k = 1; k < b.length; k += 3) {
    var rest = REST[b[k]], chain = solved.chains[b[k]], f = b[k + 1] * STEPS, i = Math.min(STEPS - 1, Math.floor(f))
    f -= i
    var angle = chain.turn[i] + (chain.turn[i + 1] - chain.turn[i]) * f, cos = Math.cos(angle), sin = Math.sin(angle)
    var rx = rest[i][0] + (rest[i + 1][0] - rest[i][0]) * f, ry = rest[i][1] + (rest[i + 1][1] - rest[i][1]) * f
    var ax = chain.at[i][0] + (chain.at[i + 1][0] - chain.at[i][0]) * f, ay = chain.at[i][1] + (chain.at[i + 1][1] - chain.at[i][1]) * f
    ox += b[k + 2] * (ax + (x - rx) * cos - (y - ry) * sin - x)
    oy += b[k + 2] * (ay + (x - rx) * sin + (y - ry) * cos - y)
  }
  x += ox; y += oy
  if (b[0] > 0) {
    var hx = x - NECK[0], hy = y - NECK[1]
    x += b[0] * (hx * solved.headCos - hy * solved.headSin - hx)
    y += b[0] * (hx * solved.headSin + hy * solved.headCos - hy + solved.lift)
  }
  return [CENTER[0] + (x - CENTER[0]) * solved.sx, CENTER[1] + (y - CENTER[1]) * solved.sy]
}

// ctx is a Canvas context or anything with moveTo/bezierCurveTo/closePath.
// shake(x, y, layer) moves a point a little: the hand-drawn frames use it.
function trace(ctx, solved, path, layer, shake, fix) {
  function at(i) {
    var q = place(solved, path.p[2 * i], path.p[2 * i + 1], path.b[i])
    if (fix) q = fix(q)
    if (shake) { var d = shake(q[0], q[1], layer); q = [q[0] + d[0], q[1] + d[1]] }
    return q
  }
  var a = at(0), n = path.b.length
  ctx.moveTo(a[0], a[1])
  for (var i = 1; i + 2 < n; i += 3) {
    var p = at(i), q = at(i + 1), r = at(i + 2)
    ctx.bezierCurveTo(p[0], p[1], q[0], q[1], r[0], r[1])
  }
  ctx.closePath()
}

function ellipse(ctx, cx, cy, rx, ry, tilt) {
  var k = 0.5523, c = Math.cos(tilt || 0), s = Math.sin(tilt || 0)
  function at(x, y) { return [cx + x * rx * c - y * ry * s, cy + x * rx * s + y * ry * c] }
  var pts = [[1,0],[1,k],[k,1],[0,1],[-k,1],[-1,k],[-1,0],[-1,-k],[-k,-1],[0,-1],[k,-1],[1,-k],[1,0]].map(function(p) { return at(p[0], p[1]) })
  ctx.moveTo(pts[0][0], pts[0][1])
  for (var i = 1; i < 13; i += 3) ctx.bezierCurveTo(pts[i][0], pts[i][1], pts[i + 1][0], pts[i + 1][1], pts[i + 2][0], pts[i + 2][1])
  ctx.closePath()
}

// Calls fill(color, name, draw) for each layer, bottom to top.
function paint(data, state, fill, shake) {
  var solved = solve(state), i
  function layer(color, name, paths) {
    fill(color, name, function(ctx) { for (var k = 0; k < paths.length; k++) trace(ctx, solved, paths[k], name, shake) })
  }
  var bare = place(solved, FACE[0], FACE[1], [1])
  // The snout the mask hides. Its ink lies under the body, so only the outer edge shows.
  function snout(ctx, grow, name) {
    trace(ctx, solved, data.face[0], name, shake, function(q) {
      return [bare[0] + (q[0] - bare[0]) * grow, bare[1] + (q[1] - bare[1]) * grow]
    })
  }
  layer(data.ink, "outline", data.silhouette)
  if (state.bare || state.under) fill(data.ink, "snoutline", function(ctx) { snout(ctx, 1.13, "outline") })
  layer(data.green, "body", data.greens)
  if (state.bare || state.under) fill(data.green, "snout", function(ctx) { snout(ctx, 1.0, "body") })
  fill(data.ink, "spots", function(ctx) { for (var k = 0; k < data.spots.length; k++) trace(ctx, solved, data.spots[k].ring, "outline", shake) })
  fill(data.shine, "shine", function(ctx) {
    for (var k = 0; k < data.spots.length; k++)
      for (var m = 0; m < data.spots[k].light.length; m++) trace(ctx, solved, data.spots[k].light[m], "body", shake)
  })

  var eyes = data.eyes.map(function(eye, n) {
    var c = place(solved, eye.x, eye.y, eye.b), e = place(solved, eye.x + 20, eye.y, eye.b)
    return { c: c, tilt: Math.atan2(e[1] - c[1], e[0] - c[0]) + eye.tilt, open: 1 - 0.82 * clamp(state.blink[n], 0, 1), eye: eye }
  })
  // Closes an eye along its own axis, so a tilted one shuts tilted.
  function shut(e, size) {
    var c = Math.cos(e.tilt), s = Math.sin(e.tilt)
    return function(q) {
      var x = q[0] - e.c[0], y = q[1] - e.c[1], u = (x * c + y * s) * size[0], v = (-x * s + y * c) * size[1] * e.open
      return [e.c[0] + u * c - v * s, e.c[1] + u * s + v * c]
    }
  }
  fill(data.ink, "lids", function(ctx) { eyes.forEach(function(e) { trace(ctx, solved, e.eye.ring, "outline", shake, shut(e, [1, 1])) }) })
  fill(data.white, "whites", function(ctx) {
    eyes.forEach(function(e) { if (e.open > 0.3) trace(ctx, solved, e.eye.ring, "body", shake, shut(e, e.eye.inner)) })
  })
  fill(data.ink, "pupils", function(ctx) {
    eyes.forEach(function(e, n) {
      if (e.open <= 0.3) return
      var c = Math.cos(e.tilt), s = Math.sin(e.tilt), look = state.eyes ? state.eyes[n] : [state.lookX, state.lookY]
      // The gaze is a direction on the page; a tilted eye slides its pupil along its own axes.
      var u = (look[0] * c + look[1] * s) * e.eye.reach, v = (-look[0] * s + look[1] * c) * 5 * e.open
      ellipse(ctx, e.c[0] + u * c - v * s, e.c[1] + u * s + v * c, 13.5, e.eye.pupil * e.open, e.tilt)
    })
  })

  if (state.bare) {
    var turn = place(solved, FACE[0] + 20, FACE[1], [1]), slope = Math.atan2(turn[1] - bare[1], turn[0] - bare[0]) - 0.12
    var wide = 1 - 0.82 * clamp(state.wink, 0, 1), cos = Math.cos(slope), sin = Math.sin(slope)
    var gx = (state.lookX * cos + state.lookY * sin) * 13, gy = (-state.lookX * sin + state.lookY * cos) * 6 * wide
    fill(data.ink, "lid", function(ctx) { ellipse(ctx, bare[0] + 4, bare[1] - 8, 39, 28 * wide, slope) })
    if (wide <= 0.3) return
    fill(data.white, "white", function(ctx) { ellipse(ctx, bare[0] + 4, bare[1] - 8, 30, 19 * wide, slope) })
    fill(data.ink, "pupil", function(ctx) {
      ellipse(ctx, bare[0] + 4 + gx * cos - gy * sin, bare[1] - 8 + gx * sin + gy * cos, 12, 14 * wide, slope)
    })
    return
  }

  // The face keeps an outline of its own, whatever the tentacles behind it do.
  var middle = place(solved, FACE[0], FACE[1], [1])
  fill(data.ink, "mask", function(ctx) {
    trace(ctx, solved, data.face[0], "outline", shake, function(q) {
      return [middle[0] + (q[0] - middle[0]) * 1.12, middle[1] + (q[1] - middle[1]) * 1.11]
    })
  })
  layer(data.yellow, "face", data.face)
  fill(data.ink, "smile", function(ctx) {
    var on = [1]
    data.dots.forEach(function(dot) {
      var c = place(solved, dot[0] + state.lookX * 4, dot[1] + state.lookY * 3, on)
      ellipse(ctx, c[0], c[1], dot[2], dot[3] * (1 - 0.86 * clamp(state.wink, 0, 1)), 0)
    })
    var l = SMILE.left, r = SMILE.right, m = SMILE.mid, open = clamp(state.mouth, 0, 1), wide = 3 * state.joy - 4 * open
    function at(x, y) { return place(solved, x, y, on) }
    var top = 2 - 5 * open, low = 10 + 34 * open
    var pts = [at(l[0] - wide, l[1] - 4), at(l[0] + 14, m[1] + top), at(r[0] - 14, m[1] + top + 2), at(r[0] + wide, r[1] - 5),
               at(r[0] + wide + 5, r[1] + 1), at(r[0] - 8, m[1] + low), at(l[0] + 10, m[1] + low),
               at(l[0] - wide - 6, l[1] + 3), at(l[0] - wide - 7, l[1] - 1), at(l[0] - wide - 3, l[1] - 6), at(l[0] - wide, l[1] - 4)]
    ctx.moveTo(pts[0][0], pts[0][1])
    ctx.bezierCurveTo(pts[1][0], pts[1][1], pts[2][0], pts[2][1], pts[3][0], pts[3][1])
    ctx.bezierCurveTo(pts[4][0], pts[4][1], pts[5][0], pts[5][1], (pts[5][0] + pts[6][0]) / 2, (pts[5][1] + pts[6][1]) / 2)
    ctx.bezierCurveTo(pts[6][0], pts[6][1], pts[7][0], pts[7][1], pts[8][0], pts[8][1])
    ctx.bezierCurveTo(pts[8][0], pts[8][1], pts[9][0], pts[9][1], pts[10][0], pts[10][1])
    ctx.closePath()
  })
  fill(data.tongue, "tongue", function(ctx) {
    if (state.mouth < 0.3) return
    var c = place(solved, (SMILE.left[0] + SMILE.right[0]) / 2, SMILE.mid[1] + 4 + 17 * state.mouth, [1])
    ellipse(ctx, c[0], c[1], 13, 5 * state.mouth, 0.05)
  })
}
