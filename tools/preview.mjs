// node tools/preview.mjs OUT.png — a contact sheet of poses, to look at the rig.
import { writeFileSync, mkdtempSync } from "node:fs"
import { execFileSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { load, svg } from "./lib.mjs"
const rig = load("PetRig.js", ["paint", "pose"]), { PET } = load("PetData.js", ["PET"])
const dir = mkdtempSync(join(tmpdir(), "pet-"))
const poses = [{ energy: 0, breathe: 0 }, { phase: 0 }, { phase: 1.57 }, { phase: 3.14, mouth: 1 }, { phase: 4.71, blink: [1, 1, 1], wink: 1 },
  { phase: 1, energy: 1.6, lookX: 1, mouth: 0.5 }, { phase: 4, energy: 1.6, lookX: -1 }, { perk: 1, energy: 0.4, joy: 1 }, { phase: 2.4, squash: 0.08 }]
const files = poses.map((p, i) => {
  const f = join(dir, `${i}.svg`), png = join(dir, `${i}.png`)
  writeFileSync(f, svg(rig, PET, { ...rig.pose(), ...p })); execFileSync("rsvg-convert", ["-w", "560", f, "-o", png]); return png
})
execFileSync("magick", ["montage", ...files, "-background", "#6b86ad", "-tile", "3x", "-geometry", "+4+4", process.argv[2]])
