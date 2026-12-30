# Omarchy Pet

A many-eyed creature for the Omarchy bar. Click the smiley and it flies out; click the
creature and talk, and it answers out loud through the assistant you already have.

- **Bar**: click calls it or sends it home, right click opens the settings.
- **Pet**: click to talk (it notices when you stop; another click sends right away), click
  while it talks to interrupt, drag to park it, right click to send it home.
- **Keys**: `omarchy-shell rocha.pet talk` and `omarchy-shell rocha.pet toggle` can be bound.

## Install

    ./install.sh                      # plugin and smiley, no sudo
    plugin/bin/install-voice.sh       # the voice, about 140 MB, runs on this computer

Remove with `omarchy plugin remove rocha.pet`.

## Who it talks to

| Assistant | Needs |
|---|---|
| Claude Code | `claude`, or the copy inside the Claude desktop app, signed in once |
| ChatGPT | the Codex CLI signed in with a ChatGPT account (the ChatGPT website has no way in) |
| Ollama | a running Ollama with a model |
| Anything else | `"command": ["program", "arg"]`: gets the prompt on stdin, prints the answer |

Claude Code and Codex run without anyone to approve their tools: Codex in its read-only
sandbox, Claude Code refusing whatever would ask for permission. Speech becomes text with
[Superwhisper](https://superwhisper.com), in whichever mode it is set to (its cloud mode sends the audio
to them). What you say then goes to the assistant you chose. The voice is Piper, offline.

## Settings

`~/.config/omarchy-pet/config.json`, all optional: `name`, `animation` (`fluid` or `frames`), `roam`,
`size`, `agent`, `model`, `folder` (where the assistant runs), `voice` (a Piper `.onnx`), `speed`,
`mic`, `instructions`, `command`.

## The two animations

Both come from `art/original.png`.

    python3 tools/trace.py     # drawing -> art/pet.svg and tools/shapes.json (numpy, Pillow)
    node tools/build.mjs       # shapes -> points tied to the skeleton, and the bar's face
    node tools/frames.mjs      # the frame-by-frame sheets (rsvg-convert, ImageMagick)

**Fluid** bends the traced outline along twelve tentacle chains and repaints it 60 times a second
(`plugin/art/PetRig.js`). **Frame by frame** flips through drawings with held poses and wobbly
ink, and uses about a quarter of the processor time.

Tests: `python3 -m unittest discover tests` and `node --test tests/*.mjs`.
