#!/usr/bin/python3 -I
"""Notices what the user does, so the pet can say a word about it: notice.py

Prints {"e":"did","id":"…"}, an id from remarks/*.json. It knows the names of programs started
in a terminal, the kinds of windows and menus that open, and a few facts about the computer.
It never sees keys, what follows a program's name, window titles or what is inside a window,
and it keeps and sends nothing.
"""
import collections
import glob
import json
import os
import random
import re
import select
import signal
import socket
import struct
import subprocess
import sys
import time

# The program names behind each id, for those started by hand in a terminal.
PROGRAMS = {
    "fetch": "fastfetch neofetch hyfetch", "top": "btop htop top nvtop", "vim": "vim nvim vi",
    "update": "pacman yay paru omarchy-update", "git": "git lazygit tig", "ssh": "ssh mosh mosh-client",
    "python": "python python3 ipython", "build": "make cmake ninja cargo gcc clang meson", "man": "man tldr",
    "ping": "ping mtr traceroute", "download": "curl wget yt-dlp aria2c", "toy": "cmatrix asciiquarium cowsay sl lolcat tte pipes.sh cbonsai",
    "rival": "claude codex opencode gemini aider ollama", "sudo": "sudo", "rm": "rm", "clear": "clear", "tmux": "tmux zellij",
}
PROGRAM = {name: what for what, names in PROGRAMS.items() for name in names.split()}
# The classes of windows, tried in this order.
WINDOWS = [(what, re.compile(pattern, re.I)) for what, pattern in (
    ("game", r"^steam_app_|^gamescope|minecraft|retroarch"),
    ("steam", r"^steam$|heroic|lutris"),
    ("secrets", r"1password|bitwarden|keepass|seahorse|enpass"),
    ("chat", r"discord|telegram|signal|slack|whatsapp|element|vesktop"),
    ("music", r"spotify|music|tidal|rhythmbox|strawberry"),
    ("calculator", r"calc(ulator)?$|omacalc|qalculate"),
    ("record", r"obsproject|^obs"),
    ("create", r"blender|unity|godot|krita|gimp|inkscape|freecad|kdenlive|unreal"),
    ("files", r"nautilus|thunar|dolphin|nemo|folio"),
    ("terminal", r"alacritty|foot|kitty|ghostty|wezterm|konsole"),
    ("browser", r"^(google-chrome|chromium|firefox|zen|brave-browser|vivaldi.*|microsoft-edge|helium|librewolf)$"),
)]
LAYERS = {"omarchy-menu": "menu", "omarchy-emojis": "emoji", "omarchy-clipboard": "clipboard", "selection": "shot"}
# How often each is worth a word. What happens all day is mostly let go.
CHANCE = {"terminal": 0.12, "browser": 0.12, "files": 0.2, "clear": 0.15, "git": 0.15, "menu": 0.1, "sudo": 0.2, "vim": 0.25,
          "python": 0.25, "build": 0.3, "download": 0.3, "chat": 0.3, "rival": 0.3, "clipboard": 0.3, "shot": 0.4, "float": 0.3,
          "flip": 0.4, "unfullscreen": 0.3, "empty": 0.3, "rm": 0.35, "tmux": 0.3, "unlock": 0.5, "ssh": 0.4, "special": 0.3}
SCREENSAVER = "screensaver"


class Notice:
    """Turns raw events into ids. `now` is passed in, so tests need no waiting."""

    def __init__(self):
        self.windows, self.closed, self.flips, self.themes = {}, collections.deque(), collections.deque(), collections.deque()
        self.savers, self.fullscreen, self.crowded = set(), False, False

    def program(self, name):
        return PROGRAM.get(name)

    def hyprland(self, line, now):
        event, _, data = line.partition(">>")
        parts = data.split(",")
        if event == "openwindow" and len(parts) >= 3:
            kind = parts[2]
            self.windows[parts[0]] = kind
            if SCREENSAVER in kind.lower():
                self.savers.add(parts[0])
                return None
            if len(self.windows) >= 12 and not self.crowded:
                self.crowded = True
                return "crowd"
            return next((what for what, pattern in WINDOWS if pattern.search(kind)), None)
        if event == "closewindow":
            self.windows.pop(parts[0], None)
            self.crowded = self.crowded and len(self.windows) > 8
            if parts[0] in self.savers:
                self.savers.discard(parts[0])
                return None if self.savers else "wake"
            if self.often(self.closed, now, 5, 8):
                return "purge"
            return None if self.windows else "empty"
        if event == "workspacev2":
            return "flip" if self.often(self.flips, now, 7, 6) else None
        if event == "fullscreen":
            was, self.fullscreen = self.fullscreen, data == "1"
            return "unfullscreen" if was and not self.fullscreen else None
        if event == "changefloatingmode":
            return "float" if parts[-1] == "1" else None
        if event == "activespecial":
            return "special" if parts[0] else None
        if event == "monitoraddedv2":
            return "monitor"
        if event == "screencast":
            return "cast" if parts[0] == "1" else None
        if event == "openlayer":
            if SCREENSAVER in data.lower():
                self.savers.add(data)
                return None
            return LAYERS.get(data)
        if event == "closelayer" and data in self.savers:
            self.savers.discard(data)
            return None if self.savers else "wake"
        return None

    def often(self, times, now, count, seconds):
        times.append(now)
        while times and now - times[0] > seconds:
            times.popleft()
        if len(times) < count:
            return False
        times.clear()
        return True

    def theme(self, now):
        return "themes" if self.often(self.themes, now, 4, 12 * 3600) else "theme"


def by_hand(pid):
    """The name of a program running in the foreground of a terminal, else None. What a script,
    a prompt or an app starts doesn't count."""
    try:
        with open(f"/proc/{pid}/stat") as f:
            text = f.read()
        name, rest = text[text.index("(") + 1:text.rindex(")")], text[text.rindex(")") + 2:].split()
        group, tty, front = int(rest[2]), int(rest[4]), int(rest[5])
        if tty and group == front == pid and os.stat(f"/proc/{pid}").st_uid in (os.getuid(), 0):
            return name
    except (OSError, ValueError, IndexError):
        pass
    return None


def started():
    """A socket on which the kernel tells of every program that starts (Linux 6.6 lets any user listen)."""
    line = socket.socket(socket.AF_NETLINK, socket.SOCK_DGRAM, 11)
    try:
        line.bind((0, 1))
        body = struct.pack("<II", 1, 2)  # listen, to exec only
        message = struct.pack("<IIIIHH", 1, 1, 0, 0, len(body), 0) + body
        line.send(struct.pack("<IHHII", 16 + len(message), 3, 0, 0, 0) + message)
        line.setblocking(False)
        return line
    except OSError:
        line.close()
        return None


def read(path):
    try:
        with open(path) as f:
            return f.read().strip()
    except OSError:
        return ""


def main():
    signal.signal(signal.SIGTERM, lambda *_: os._exit(0))
    base = os.path.join(os.environ["XDG_RUNTIME_DIR"], "hypr", os.environ["HYPRLAND_INSTANCE_SIGNATURE"])
    hyprland = socket.socket(socket.AF_UNIX)
    hyprland.connect(f"{base}/.socket2.sock")
    notice, kernel, held = Notice(), started(), b""
    try:
        clients = json.loads(subprocess.run(["hyprctl", "clients", "-j"], capture_output=True, timeout=3).stdout)
        notice.windows = {c["address"].removeprefix("0x"): c["class"] for c in clients}
        notice.crowded = len(notice.windows) >= 12
    except (OSError, ValueError, KeyError, subprocess.TimeoutExpired):
        pass
    state = os.path.join(os.environ.get("XDG_STATE_HOME") or os.path.expanduser("~/.local/state"), "omarchy/current")
    mains = next((os.path.dirname(p) for p in glob.glob("/sys/class/power_supply/*/type") if read(p) == "Mains"), "")
    battery = next((os.path.dirname(p) for p in glob.glob("/sys/class/power_supply/*/type") if read(p) == "Battery"
                    and read(os.path.dirname(p) + "/scope") != "Device"), "")

    def facts():
        wallpaper = os.path.realpath(f"{state}/background")
        charge = read(f"{battery}/capacity") if battery else ""
        return {"theme": read(f"{state}/theme.name"), "wallpaper": wallpaper, "mains": read(f"{mains}/online") if mains else "",
                "low": charge.isdigit() and int(charge) <= 15 and read(f"{battery}/status") == "Discharging",
                "late": 1 <= time.localtime().tm_hour < 5}

    def tell(what):
        if what and random.random() < CHANCE.get(what, 0.8):
            print(json.dumps({"e": "did", "id": what}), flush=True)

    before, next_facts, born, parent = facts(), time.monotonic() + 3, time.monotonic(), os.getppid()
    while os.getppid() == parent:
        ready = select.select([s for s in (hyprland, kernel) if s], [], [], 1.5)[0]
        now = time.monotonic()
        if hyprland in ready:
            data = hyprland.recv(65536)
            if not data:
                return
            *lines, held = (held + data).split(b"\n")
            for line in lines:
                tell(notice.hyprland(line.decode("utf-8", "replace"), now))
        if kernel in ready:
            try:
                while True:
                    data = kernel.recv(1024)
                    if len(data) >= 60 and struct.unpack_from("<I", data, 36)[0] == 2:
                        # The shell needs a moment to put the program in the foreground.
                        pid = struct.unpack_from("<I", data, 56)[0]
                        name = by_hand(pid) or (time.sleep(0.004) or by_hand(pid) if read(f"/proc/{pid}/comm") in PROGRAM else None)
                        tell(name and notice.program(name))
            except BlockingIOError:
                pass
            except OSError:  # too much at once: some were missed, which is fine
                pass
        if now >= next_facts:
            next_facts, after = now + 3, facts()
            if after["theme"] != before["theme"]:
                tell(notice.theme(now))
            elif after["wallpaper"] != before["wallpaper"]:
                tell("wallpaper")
            if before["mains"] == "1" and after["mains"] == "0":
                tell("unplug")
            if after["low"] and not before["low"]:
                tell("battery")
            if after["late"] and (not before["late"] or now - born < 5):
                tell("late")
            before = after


if __name__ == "__main__":
    try:
        main()
    except (OSError, KeyError, BrokenPipeError):
        sys.exit(1)
