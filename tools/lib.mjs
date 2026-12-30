// Loads the plugin's QML-flavoured JS in node, and draws a pose as SVG.
import { readFileSync } from "node:fs"
import { fileURLToPath } from "node:url"
import { dirname, join } from "node:path"
export const root = join(dirname(fileURLToPath(import.meta.url)), "..")
export function load(name, exports) {
  const source = readFileSync(join(root, "plugin/art", name), "utf8").replace(/^\.pragma library/m, "")
  return new Function(source + "\nreturn {" + exports.join(",") + "}")()
}
export const VIEW = [-70, -120, 1420, 1270] // room for the tentacles to swing
export function svg(rig, data, state, { shake, shift, view = VIEW } = {}) {
  let out = `<svg xmlns="http://www.w3.org/2000/svg" viewBox="${view.join(" ")}">`
  rig.paint(data, state, (color, name, draw) => {
    let d = ""
    const f = v => v.toFixed(1)
    draw({ moveTo: (x, y) => d += `M${f(x)} ${f(y)}`, closePath: () => d += "Z",
           bezierCurveTo: (...p) => d += "C" + p.map(f).join(" ") })
    const move = shift ? shift(name) : null
    if (d) out += `<path fill="${color}" fill-rule="evenodd" d="${d}"${move ? ` transform="translate(${move.map(f)})"` : ""}/>`
  }, shake)
  return out + "</svg>"
}
