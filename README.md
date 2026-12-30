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

**Looking at the screen** is off until you turn it on in the settings, and works only while the pet is out and
visible: not when the session is locked, the monitor is off or a window is fullscreen. The picture never leaves
the computer and never touches the disk. It does two things:

- Every 6 to 18 minutes the pet makes a remark. It takes the names and titles of the windows on its monitor and
  reads the screen with Tesseract, here. The assistant gets only the topic: app names, titles without numbers or
  addresses, and up to twelve plain words that appear more than once. Meanwhile the screen has a colored border and
  the bubble says so; clicking the pet stops it. Windows that match `lookSkip` (password managers, private
  windows, banks) stop the whole glance. Titles can still say more than you'd like, so turn it off for private work.
- Once a minute the eyes look for things that stand out (see Body and eyes).

Speech becomes text with
[Superwhisper](https://superwhisper.com), in whichever mode it is set to (its cloud mode sends the audio
to them). What you say then goes to the assistant you chose. The voice is Piper, offline.

## Settings

`~/.config/omarchy-pet/config.json`, all optional: `name`, `language`, `animation` (`fluid` or `frames`), `roam`,
`size`, `agent`, `model`, `folder` (where the assistant runs), `voice` (a Piper `.onnx`), `speed`, `effect` (`strange` or `none`), `eyes`, `eyesSeconds`,
`mic`, `instructions`, `command`, `look`, `lookMinutes`, `lookSkip` (regular expressions).

## Body and eyes

In the fluid animation the tentacles hang on springs: drag the pet, throw it, bounce it off the edges. Each of
the eyes chooses for itself where to look: around, at the pointer, or at something on the screen. With
"Look at my screen" on, `plugin/bin/eyes.py` finds those things once a minute by saliency detection (center-surround
contrast) on a picture a tenth of the size, in memory only, with no AI. `"eyes": false` leaves that out, `eyesSeconds`
changes how often.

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
