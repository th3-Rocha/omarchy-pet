import { test } from "node:test"
import assert from "node:assert/strict"
import { load } from "../tools/lib.mjs"
const m = load("Monitors.js", ["at", "fits", "rest", "gate", "neighbours", "route"])
const body = { side: 140, top: 170, bottom: 150 }
const s = (name, x, y, width, height) => ({ name, x, y, width, height })
const layouts = {
  "uneven row": [s("a", 0, 280, 1280, 800), s("b", 1280, 0, 1920, 1080), s("c", 3200, 0, 1920, 1080)],
  "stacked": [s("a", 0, 0, 1920, 1080), s("b", 300, 1080, 1280, 800)],
  "left of zero, portrait": [s("a", -1080, -400, 1080, 1920), s("b", 0, 0, 2560, 1440)],
  "alone": [s("a", 0, 0, 1366, 768)],
}
for (const [name, screens] of Object.entries(layouts)) test(`${name}: rests on one monitor and flies over the desktop only`, () => {
  for (let i = 0; i < 2000; i++) {
    const a = m.rest(screens, Math.random() * 6000 - 1500, Math.random() * 3000 - 800, body)
    const b = m.rest(screens, Math.random() * 6000 - 1500, Math.random() * 3000 - 800, body)
    assert.ok(m.fits([a.screen], a.x, a.y, body))
    let from = a
    for (const to of m.route(screens, a.x, a.y, b.x, b.y, body)) {
      for (let t = 0; t <= 1; t += 0.05) assert.ok(m.at(screens, from.x + (to.x - from.x) * t, from.y + (to.y - from.y) * t))
      from = to
    }
    assert.deepEqual([from.x, from.y], [b.x, b.y])
  }
})
test("monitors that don't touch are no neighbours", () => {
  const apart = [s("a", 0, 0, 1000, 1000), s("b", 1200, 0, 1000, 1000)]
  assert.equal(m.neighbours(apart, apart[0], body).length, 0)
  assert.deepEqual(m.route(apart, 500, 500, 1700, 500, body), [{ x: 1700, y: 500 }])
})
