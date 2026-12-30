// node tools/video.mjs OUT.mp4 — both animations side by side: flying, then talking.
import { writeFileSync, mkdtempSync, rmSync } from "node:fs"
import { execFileSync } from "node:child_process"
import { tmpdir } from "node:os"
import { join } from "node:path"
import { load, svg, root } from "./lib.mjs"
const rig = load("PetRig.js", ["paint", "pose"]), { PET } = load("PetData.js", ["PET"])
const dir = mkdtempSync(join(tmpdir(), "pet-video-")), N = 168, FPS = 24, frames = join(root, "plugin/art/frames")
const run = (...a) => execFileSync(a[0], a.slice(1), { stdio: ["ignore", "ignore", "inherit"] })
for (let i = 0; i < N; i++) {
  const t = i / FPS, talk = t > 3.5, voice = talk ? Math.abs(Math.sin(t * 9) * Math.sin(t * 2.3)) : 0, n = String(i).padStart(3, "0")
  const lid = a => { const u = (t % 2.7) - a; return u < 0 || u > .24 ? 0 : 1 - Math.abs(u - .12) / .12 }
  writeFileSync(join(dir, n + ".svg"), svg(rig, PET, { ...rig.pose(), phase: t * 2.8, energy: .95, mouth: voice, joy: talk ? .6 : 0,
    blink: [lid(1.5), lid(1.55), lid(1.6)], wink: lid(1.52), lookX: Math.sin(t * 1.4), nod: voice * .05 }))
  run("rsvg-convert", "-w", "560", "-h", "501", join(dir, n + ".svg"), "-o", join(dir, "a" + n + ".png"))
  const mood = talk ? "talk" + (voice > .55 ? 2 : voice > .22 ? 1 : 0) : "idle", cell = Math.floor(t * (talk ? 10.9 : 9.5)) % (talk ? 6 : 8)
  run("magick", "-size", "1120x501", "xc:#8fa6c4", join(dir, "a" + n + ".png"), "-composite",
    "(", join(frames, mood + ".png"), "-crop", `560x501+${cell * 560}+0`, "+repage", ")", "-geometry", "+560+0", "-composite", join(dir, "f" + n + ".png"))
}
run("ffmpeg", "-v", "error", "-y", "-framerate", String(FPS), "-i", join(dir, "f%03d.png"), "-vf", "crop=1120:500", "-pix_fmt", "yuv420p", process.argv[2])
rmSync(dir, { recursive: true })
