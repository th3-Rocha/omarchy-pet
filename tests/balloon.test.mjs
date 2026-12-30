import test from "node:test"
import assert from "node:assert"
import { readFileSync } from "node:fs"
import vm from "node:vm"

const balloon = vm.createContext({ Math })
vm.runInContext(readFileSync(new URL("../art/Balloon.js", import.meta.url), "utf8").replace(".pragma library", ""), balloon)

function inside(points, x, y) {
  let odd = false
  points.forEach(([ax, ay], i) => {
    const [bx, by] = points[(i + 1) % points.length]
    if (ay > y !== by > y && x < ax + (bx - ax) * (y - ay) / (by - ay)) odd = !odd
  })
  return odd
}

test("the writing always fits, whatever shape comes out", () => {
  for (const [w, h] of [[20, 20], [90, 22], [320, 90], [440, 600]])
    for (let seed = 1; seed < 400; seed++) {
      const shape = balloon.around(w, h, seed * 7919)
      for (let i = 0; i <= 8; i++)
        for (const [x, y] of [[w * i / 8, 0], [w * i / 8, h], [0, h * i / 8], [w, h * i / 8]])
          assert(inside(shape.points, shape.x + x, shape.y + y), `${w}x${h} seed ${seed}`)
      assert(shape.width < w * 1.8 + 60 && shape.height < h * 1.8 + 60, `${w}x${h} seed ${seed} is huge`)
    }
})

test("a seed always draws the same balloon and another seed another", () => {
  const draw = seed => JSON.stringify(balloon.around(200, 60, seed))
  assert.equal(draw(5), draw(5))
  assert.notEqual(draw(5), draw(6))
})

test("the tail reaches for the face from any side", () => {
  const shape = balloon.around(200, 60, 9)
  for (const tip of [{ x: 100, y: 200 }, { x: 100, y: -100 }, { x: -90, y: 40 }, { x: 400, y: 40 }]) {
    const { tail, points } = balloon.withTail(shape, tip)
    assert(tail && points.length > 40)
    assert(!inside(shape.points, ...tail.tip))
  }
  assert.equal(balloon.withTail(shape, { x: 100, y: 40 }).tail, null)
})
