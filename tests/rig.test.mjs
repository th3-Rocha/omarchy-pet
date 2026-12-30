// node --test tests/ — the rig leaves the drawing alone at rest and never tears it apart.
import test from "node:test"
import assert from "node:assert/strict"
import { load } from "../tools/lib.mjs"
const rig = load("PetRig.js", ["paint", "pose", "solve", "place", "limp", "sway"]), { PET } = load("PetData.js", ["PET"])
const points = PET.silhouette.concat(PET.greens).flatMap(s => s.b.map((b, i) => [s.p[2 * i], s.p[2 * i + 1], b]))
test("at rest every point stays where it was traced", () => {
  const still = rig.solve({ ...rig.pose(), energy: 0, breathe: 0 })
  for (const [x, y, b] of points) { const q = rig.place(still, x, y, b); assert.ok(Math.hypot(q[0] - x, q[1] - y) < 0.01) }
})
test("through a whole cycle neighbours stay together and inside the page", () => {
  for (let phase = 0; phase < 6.3; phase += 0.3) {
    const s = rig.solve({ ...rig.pose(), phase, energy: 1.35 })
    for (const shape of PET.silhouette.concat(PET.greens)) {
      let last = null
      shape.b.forEach((b, i) => {
        const x = shape.p[2 * i], y = shape.p[2 * i + 1], q = rig.place(s, x, y, b)
        assert.ok(q[0] > -70 && q[0] < 1350 && q[1] > -120 && q[1] < 1150, `off the page at ${phase}: ${q}`)
        if (last) assert.ok(Math.hypot(q[0] - last[0], q[1] - last[1]) < 3 * Math.hypot(x - last[2], y - last[3]) + 14)
        last = [...q, x, y]
      })
    }
  }
})
test("a hard shake bends the tentacles, tears nothing and dies out", () => {
  const body = rig.limp(), tip = () => Math.max(...body.map(c => Math.abs(c.turn.at(-1))))
  let most = 0
  for (let t = 0; t < 1; t += 1 / 60) {
    rig.sway(body, 2.5 * Math.sin(t * 9), 2.5 * Math.cos(t * 7), 1 / 60)
    most = Math.max(most, tip())
    const s = rig.solve({ ...rig.pose(), bend: body })
    for (const [x, y, b] of points) { const q = rig.place(s, x, y, b); assert.ok(Number.isFinite(q[0] + q[1])) }
  }
  assert.ok(most > 0.4 && most <= 3, `tip turned ${most}`)
  for (let t = 0; t < 4; t += 1 / 60) rig.sway(body, 0, 0, 1 / 60)
  assert.ok(tip() < 0.05, `still ${tip()} after four seconds`)
})
