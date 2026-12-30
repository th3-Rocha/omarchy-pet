// tools/shapes.json (from trace.py) -> plugin/art/PetData.js: points plus their ties to the rig.
import { readFileSync, writeFileSync } from "node:fs"
import { join } from "node:path"
import { load, root } from "./lib.mjs"
const rig = load("PetRig.js", ["bind"])
const shapes = JSON.parse(readFileSync(join(root, "tools/shapes.json")))
const tie = p => ({ p: p.flat(), b: p.map(q => rig.bind(q)) })
// A small part moves as one piece: every point takes the tie of its centre.
const rigid = (p, c) => ({ p: p.flat(), b: p.map(() => rig.bind(c)) })
const eyes = [
  { tilt: 0.22, inner: [0.80, 0.72], reach: 13, pupil: 14 },
  { tilt: -0.24, inner: [0.80, 0.70], reach: 12, pupil: 14 },
  { tilt: 0.0, inner: [0.86, 0.72], reach: 22, pupil: 17 }]
const data = {
  ink: "#0c0f0c", green: "#91b48a", yellow: "#ede852", white: "#f6f6f4", shine: "#cfd2cc", tongue: "#d8706a",
  silhouette: shapes.silhouette.map(tie), greens: shapes.green.map(tie),
  face: shapes.face.map(p => ({ p: p.flat(), b: p.map(() => [1]) })),
  dots: [[140, 657.5, 9.5, 8.5], [202.5, 669, 9, 10.5]],
  spots: shapes.spots.map(s => ({ ring: rigid(s.ring, s.center), light: s.light.map(l => rigid(l, s.center)) })),
  eyes: shapes.eyes.map((e, i) => ({ ...eyes[i], x: e.center[0], y: e.center[1], b: rig.bind(e.center), ring: rigid(e.ring, e.center) }))
}
writeFileSync(join(root, "plugin/art/PetData.js"),
  ".pragma library\n// Made by tools/build.mjs from art/original.png. Do not edit by hand.\nvar PET = " + JSON.stringify(data) + "\n")
// The smiley on the bar is the pet's own face.
const d = p => `M${p[0].join(" ")}` + p.slice(1).reduce((s, q, i) => s + (i % 3 ? " " : "C") + q.join(" "), "") + "Z"
writeFileSync(join(root, "plugin/art/face.svg"),
  `<svg xmlns="http://www.w3.org/2000/svg" viewBox="92 590 164 176"><path d="${shapes.face.map(d).join("")}" fill="${data.yellow}" stroke="${data.ink}" stroke-width="13" stroke-linejoin="round"/>` +
  `<path d="${shapes.faceInk.map(d).join("")}" fill="${data.ink}" stroke="${data.ink}" stroke-width="5" stroke-linejoin="round"/></svg>\n`)
