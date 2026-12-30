#!/usr/bin/python3 -I
"""Tells the pet's eyes what is worth looking at: eyes.py SECONDS|never

  {"e":"mouse","x":…,"y":…}              where the pointer is, in Hyprland's global pixels
  {"e":"things","output":…,"boxes":[[x,y,w,h,s]]}   what stands out there, as fractions of it

Standard input names the monitor the pet is over, one line each time it changes.

The things come from saliency detection: center-surround contrast, after Itti, Koch and
Niebur (1998), which marks the patches that differ most from what is around them. It works
on a picture a tenth of the screen's size, too small to read, once every SECONDS. The
picture stays in this process's memory and goes nowhere: no file, no network, no AI.
With "never" it takes no picture and only follows the pointer. Nor does it take one while
the monitor is off or a fullscreen window hides the pet.
"""
import json
import os
import select
import signal
import socket
import subprocess
import sys
import time

CELL = 4                       # small-picture pixels per map cell
SURROUND = ((1, 4), (2, 8))    # center and surround radius, in cells
MOST = 14


def parse_ppm(data):
    """Width, height and the bytes of a binary PPM."""
    fields, at = [], 0
    while len(fields) < 4:
        end = at
        while data[end:end + 1] not in (b" ", b"\n", b"\t", b""):
            end += 1
        fields.append(data[at:end])
        at = end + 1
    if fields[0] != b"P6" or fields[3] != b"255":
        raise ValueError("not a PPM")
    return int(fields[1]), int(fields[2]), data[at:]


def cells(width, height, pixels):
    """Mean lightness, red-green and blue-yellow of each cell."""
    w, h = width // CELL, height // CELL
    maps = [[0.0] * (w * h) for _ in range(3)]
    for y in range(h):
        for x in range(w):
            r = g = b = 0
            for row in range(CELL):
                i = 3 * ((y * CELL + row) * width + x * CELL)
                patch = pixels[i:i + 3 * CELL]
                r, g, b = r + sum(patch[0::3]), g + sum(patch[1::3]), b + sum(patch[2::3])
            n, k = CELL * CELL, y * w + x
            r, g, b = r / n, g / n, b / n
            maps[0][k], maps[1][k], maps[2][k] = (r + g + b) / 3, (r - g) / 2, (b - (r + g) / 2) / 2
    return w, h, maps


def table(values, w, h):
    """Summed-area table, so the mean of any box costs four look-ups."""
    out = [0.0] * ((w + 1) * (h + 1))
    for y in range(h):
        line = 0.0
        for x in range(w):
            line += values[y * w + x]
            out[(y + 1) * (w + 1) + x + 1] = out[y * (w + 1) + x + 1] + line
    return out


def saliency(w, h, maps):
    tables, found = [table(m, w, h) for m in maps], [0.0] * (w * h)

    def mean(t, x, y, r):
        x0, x1, y0, y1 = max(0, x - r), min(w, x + r + 1), max(0, y - r), min(h, y + r + 1)
        s = w + 1
        return (t[y1 * s + x1] - t[y0 * s + x1] - t[y1 * s + x0] + t[y0 * s + x0]) / ((x1 - x0) * (y1 - y0))

    for y in range(h):
        for x in range(w):
            found[y * w + x] = sum(abs(mean(t, x, y, near) - mean(t, x, y, far)) for t in tables for near, far in SURROUND)
    return found


def things(width, height, pixels):
    """Boxes around the patches that stand out, the strongest first."""
    w, h, maps = cells(width, height, pixels)
    if w < 4 or h < 4:
        return []
    found = saliency(w, h, maps)
    top, average = max(found), sum(found) / len(found)
    if top < 12:  # a plain screen has nothing to look at
        return []
    limit, seen, boxes = average + 0.35 * (top - average), set(), []
    for start in range(w * h):
        if found[start] < limit or start in seen:
            continue
        stack, patch = [start], []
        seen.add(start)
        while stack:
            k = stack.pop()
            patch.append(k)
            x, y = k % w, k // w
            for nx, ny in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1)):
                n = ny * w + nx
                if 0 <= nx < w and 0 <= ny < h and n not in seen and found[n] >= limit:
                    seen.add(n)
                    stack.append(n)
        xs, ys = [k % w for k in patch], [k // w for k in patch]
        boxes.append([round(min(xs) / w, 3), round(min(ys) / h, 3), round((max(xs) - min(xs) + 1) / w, 3),
                      round((max(ys) - min(ys) + 1) / h, 3), round(max(found[k] for k in patch) / top, 2)])
    return sorted(boxes, key=lambda b: -b[4])[:MOST]


def ask(path, what):
    with socket.socket(socket.AF_UNIX) as line:
        line.settimeout(0.5)
        line.connect(path)
        line.send(what.encode())
        answer = b""
        while piece := line.recv(65536):
            answer += piece
        return answer.decode()


def pointer(path):
    x, y = ask(path, "cursorpos").split(",")
    return int(x), int(y)


def pet_shows(monitors, workspaces, output):
    monitor = next((m for m in monitors if m["name"] == output), None)
    if not monitor or not monitor["dpmsStatus"]:
        return False
    return not any(w["hasfullscreen"] for w in workspaces if w["id"] == monitor["activeWorkspace"]["id"])


camera = None


def picture(output):
    global camera
    camera = subprocess.Popen(["grim", "-o", output, "-s", "0.1", "-t", "ppm", "-"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL)
    try:
        return camera.communicate(timeout=5)[0]
    finally:
        if camera.poll() is None:
            camera.kill()
            camera.wait()


def leave(*_):
    if camera and camera.poll() is None:
        camera.kill()
    os._exit(0)


def main():
    signal.signal(signal.SIGTERM, leave)
    output, look = "", sys.argv[1] != "never"
    every = max(10.0, float(sys.argv[1])) if look else 0
    path = os.path.join(os.environ["XDG_RUNTIME_DIR"], "hypr", os.environ["HYPRLAND_INSTANCE_SIGNATURE"], ".socket.sock")
    last, next_look, parent = None, time.monotonic() + 1.5, os.getppid()
    while os.getppid() == parent:
        try:
            now = pointer(path)
            if now != last:
                last = now
                print(json.dumps({"e": "mouse", "x": now[0], "y": now[1]}), flush=True)
            if look and output and time.monotonic() >= next_look:
                next_look = time.monotonic() + every
                if not pet_shows(json.loads(ask(path, "j/monitors")), json.loads(ask(path, "j/workspaces")), output):
                    continue
                if shot := picture(output):
                    print(json.dumps({"e": "things", "output": output, "boxes": things(*parse_ppm(shot))}), flush=True)
        except BrokenPipeError:
            return
        except (OSError, ValueError, KeyError, subprocess.TimeoutExpired):
            time.sleep(1)
        if select.select([0], [], [], 0.07)[0]:
            told = os.read(0, 4096)
            if not told:
                return
            output = told.decode().split("\n")[-2]


if __name__ == "__main__":
    main()
