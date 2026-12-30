// Draws the frame-by-frame version: a few held poses per mood, each one redrawn
// with its own wobbly ink and paint that never quite meets the line.
// node tools/frames.mjs -> art/frames/<mood>.png, one row of cells each.
import { writeFileSync, mkdtempSync, mkdirSync, rmSync } from "node:fs"
import { execFileSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { load, svg, root } from "./lib.mjs"

const CELL = [560, 501]
const rig = load("PetRig.js", ["paint", "pose"]), { PET } = load("PetData.js", ["PET"])

function random(seed) {
  return () => { seed = (seed + 0x6d2b79f5) | 0; let t = Math.imul(seed ^ (seed >>> 15), 1 | seed)
    t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296 }
}
// Smooth over the page, new for every frame, so lines wobble without breaking.
function wobble(seed, size, reach) {
  const r = random(seed), waves = Array.from({ length: 7 }, () => [r() * 6.283, reach * (0.6 + r() * 1.3), r() * 6.283, r() * 6.283])
  return (x, y) => waves.reduce((o, [turn, k, px, py]) => {
    const along = (x * Math.cos(turn) + y * Math.sin(turn)) * k
    return [o[0] + size * Math.sin(along + px) / 2.6, o[1] + size * Math.sin(along + py) / 2.6]
  }, [0, 0])
}

// Uneven phases on purpose: slow into a beat, quick through the middle.
const beat = [0, 0.35, 1.1, 2.5, 3.2, 3.5, 4.3, 5.6]
const flap = [0.05, 0.03, -0.03, -0.07, -0.04, -0.01, 0.03, 0.06]
const none = [0, 0, 0], shut = [1, 1, 1]
const moods = {
  idle: beat.map((phase, i) => ({ phase, energy: 1.3, squash: flap[i], nod: [0, .03, .06, .02, -.03, -.06, -.04, 0][i] })),
  blink: beat.map((phase, i) => ({ phase, energy: 1.3, squash: flap[i], blink: shut, wink: 1, nod: [0, .03, .06, .02, -.03, -.06, -.04, 0][i] })),
  listen: [0, 1, 2, 3, 4, 5].map(i => ({ phase: i * 1.047, energy: 0.45, perk: [.9, 1.05, 1.15, 1.1, .95, .85][i], joy: 1, nod: [-.1, -.12, -.13, -.12, -.1, -.09][i], lookX: -0.5 })),
  think: [0, 1, 2, 3, 4, 5, 6, 7].map(i => ({ phase: i * 0.785, energy: 0.85, perk: -0.5, nod: [.12, .13, .12, .1, .08, .07, .08, .1][i],
    lookX: [-1, -1, -.4, .5, 1, 1, .4, -.5][i], lookY: [-.6, -1, -1, -1, -.6, -.2, 0, -.2][i], blink: i == 3 ? [1, 0, 0] : i == 6 ? [0, 1, 0] : none })),
  bare: beat.map((phase, i) => ({ phase, energy: 1.5, perk: -0.2, squash: flap[i], bare: true, nod: [0, .03, .06, .02, -.03, -.06, -.04, 0][i],
    lookX: [-.6, -.6, -.7, -.6, -.5, -.6, -.6, -.7][i], lookY: 0.8 })),
  ...Object.fromEntries([0.12, 0.55, 1].map((mouth, m) => ["talk" + m, [0, 1, 2, 3, 4, 5].map(i => ({
    phase: i * 1.047, energy: 1.0 + mouth * 0.35, mouth, joy: 0.6, squash: [.03, 0, -.03, -.02, .01, .04][i] * (0.6 + mouth), nod: [-.05, .02, .06, .03, -.03, -.07][i] }))]))
}

const dir = mkdtempSync(join(tmpdir(), "pet-frames-")), out = join(root, "art/frames")
mkdirSync(out, { recursive: true })
let seed = 7
for (const [mood, poses] of Object.entries(moods)) {
  const cells = poses.map((p, i) => {
    seed += 13
    const page = wobble(seed, 5, 0.012), ink = wobble(seed + 1, 2.4, 0.045), paint = wobble(seed + 2, 1.8, 0.05), r = random(seed)
    const off = [(r() - 0.5) * 6, (r() - 0.5) * 6 + 1.5]
    const picture = svg(rig, PET, { ...rig.pose(), breathe: 1.6, ...p }, {
      shake: (x, y, layer) => { const a = page(x, y), b = (layer === "outline" ? ink : paint)(x, y); return [a[0] + b[0], a[1] + b[1]] },
      shift: name => name === "body" || name === "face" ? off.map(v => v * 0.55) : null })
    const file = join(dir, `${mood}${i}`)
    writeFileSync(file + ".svg", picture)
    execFileSync("rsvg-convert", ["-w", CELL[0], "-h", CELL[1], file + ".svg", "-o", file + ".png"])
    return file + ".png"
  })
  execFileSync("magick", [...cells, "+append", "-strip", "-define", "png:compression-level=9", "PNG32:" + join(out, mood + ".png")])
}
rmSync(dir, { recursive: true })
