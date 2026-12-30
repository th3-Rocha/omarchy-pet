# Omarchy Pet

A many-eyed creature for the Omarchy bar. Click the smiley and it flies out; click the
creature and talk, and it answers out loud through the assistant you already have.

- **Bar**: click calls it or sends it home, right click opens the settings.
- **Pet**: click to talk (it notices when you stop; another click sends right away), click
  while it talks to interrupt, drag to park it, right click to send it home.
- **Keys**: `omarchy-shell rocha.pet talk` and `omarchy-shell rocha.pet toggle` can be bound.

## Install

    ./install.sh                      # plugin and smiley, no sudo
    plugin/bin/install-voice.sh en    # the voice, about 140 MB, runs on this computer

Remove with `omarchy plugin remove rocha.pet`.

## Who it talks to

| Assistant | Needs |
|---|---|
| Claude Code | `claude`, or the copy inside the Claude desktop app, signed in once |
| ChatGPT | the Codex CLI signed in with a ChatGPT account (the ChatGPT website has no way in) |
| Ollama | a running Ollama with a model |
| Anything else | `"command": ["program", "arg"]`: gets the prompt on stdin, prints the answer |

**Fixing things on the computer** works through Claude Code. Whatever it would need permission for
appears in the pet's bubble, in full, with Allow and Deny buttons. Only a click allows it: a voice can be
misheard. No click in a minute means no. Your own allow rules in Claude Code's settings still apply. Codex
stays in its read-only sandbox.

**Looking at the screen** is off until you turn it on in the settings. Then, every 6 to 18 minutes while the
pet is out, it takes a picture of the monitor it is on and says something about it. While it looks, the
screen gets a colored border and the bubble says so; clicking the pet stops it. The picture is never
written to disk here, but it does go to the assistant (Claude Code or Ollama). It doesn't look when the
session is locked, a window is fullscreen, or a window on that monitor matches `lookSkip` (password
managers, private windows, banks). That list goes by window title, so it can miss things.

Speech becomes text with
[Superwhisper](https://superwhisper.com), in whichever mode it is set to (its cloud mode sends the audio
to them). What you say then goes to the assistant you chose. The voice is Piper, offline.

## Settings

`~/.config/omarchy-pet/config.json`, all optional: `name`, `language`, `animation` (`fluid` or `frames`), `roam`,
`size`, `agent`, `model`, `folder` (where the assistant runs), `voice` (a Piper `.onnx`), `speed`,
`mic`, `instructions`, `command`, `look`, `lookMinutes`, `lookSkip` (regular expressions).

## Languages

English, Português (Brasil), Español, Français, Deutsch, Italiano, Nederlands, Polski, Русский and Türkçe.
The pet follows Omarchy's language when it is one of these and speaks English otherwise; `language` or the
settings pick another. It answers in the language it was spoken to, with that language's voice:

    plugin/bin/install-voice.sh en pt-BR     # one or more of: en pt-BR es fr de it nl pl ru tr

Speech is understood in the language Superwhisper is set to; for several, set it to Automatic.
Tests cover the ten catalogs and telling the languages apart.

## The two animations

Both come from `art/original.png`.

    python3 tools/trace.py     # drawing -> art/pet.svg and tools/shapes.json (numpy, Pillow)
    node tools/build.mjs       # shapes -> points tied to the skeleton, and the bar's face
    node tools/frames.mjs      # the frame-by-frame sheets (rsvg-convert, ImageMagick)

**Fluid** bends the traced outline along twelve tentacle chains and repaints it 60 times a second
(`plugin/art/PetRig.js`). **Frame by frame** flips through drawings with held poses and wobbly
ink, and uses about a quarter of the processor time.

Tests: `python3 -m unittest discover tests` and `node --test tests/*.mjs`.
