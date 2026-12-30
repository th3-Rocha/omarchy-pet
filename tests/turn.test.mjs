import test from "node:test"
import assert from "node:assert/strict"
import { load } from "../tools/lib.mjs"
const turn = load("Turn.js", ["at", "gone", "pen", "FRONT"]), rig = load("PetRig.js", ["paint", "pose"]), { PET } = load("PetData.js", ["PET"])
const near = (a, b) => assert.ok(Math.hypot(a[0] - b[0], a[1] - b[1]) < 0.01, `${a} is not ${b}`)

test("a turn starts as drawn and ends as its mirror image", () => {
  for (const part of ["body", "face"])
    for (const [x, y] of [[174, 679], [820, 90], [640, 500], [200, 950]]) {
      near(turn.at(0)[part](x, y), [x, y])
      near(turn.at(1)[part](x, y), [1280 - x, y])
    }
})
test("the whole way through it stays on the page and in finite numbers", () => {
  for (let p = 0; p <= 1; p += 0.02) {
    const now = turn.at(p)
    rig.paint(PET, { ...rig.pose(), under: true }, (color, name, draw) => {
      const seen = (...v) => { for (let i = 0; i < v.length; i += 2) assert.ok(v[i] > -110 && v[i] < 1390 && v[i + 1] > -160 && v[i + 1] < 1190, `${name} at ${p}: ${v}`) }
      draw(turn.pen({ moveTo: seen, bezierCurveTo: seen, closePath() {} }, turn.FRONT[name] ? now.face : now.body))
    }, null)
  }
})
test("the face never goes back", () => {
  for (let p = 0, last = 0; p <= 1; p += 0.01) { const g = turn.gone(p); assert.ok(g >= last); last = g }
})
