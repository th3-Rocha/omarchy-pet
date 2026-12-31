# Omarchy Pet

A many-eyed creature for the Omarchy bar. Click the smiley and it fades in, as if it had always been there; click the
creature and talk, and it answers out loud through the assistant you already have.

![The pet fades in, talks in several languages, gets thrown and loses its mask](preview.gif)

[Watch the trailer, with sound](drawing/trailer.mp4) (53 s). It is drawn by the pet's own code on a made-up desktop, not filmed on a screen.

- **Bar**: click calls it or sends it away, right click opens the settings.
- **Balloon**: what it understood stays over the answer, so you can tell when it misheard.
- **Pet**: click to talk (it notices when you stop; another click sends right away), click
  while it talks to interrupt, drag or throw it, right click to send it away.
- **Strolls**: it flies somewhere else every few seconds, to the other monitors too, keeping off the pointer. After being dragged or
  thrown it stays for some 20 seconds. To keep it in one place, turn off "Fly around the screen" in the settings.
- **Keys**: `omarchy-shell rocha.pet talk` and `omarchy-shell rocha.pet toggle` can be bound.

![The balloon, the eyes, two monitors, the mask](drawing/prints.png)

## Status

Early. The only assistant it has been tried with is **Claude Code**, on one
computer, its author's. Codex, Ollama and `command` are written from their documentation and have
not been run against the real programs. If you use one, an issue saying whether it worked helps a lot.

## It uses tokens

With Claude Code or Codex the pet spends your own plan or API credit, **also when nobody is talking to it**, for as long as it
is out. Sent away, it spends nothing. Rough numbers for Claude Code:

| | Tokens |
|---|---|
| Remarks on its own | about 2,000 each, at most 5 an hour: **up to 10,000 an hour** |
| Talking to it | about 15,000 for each question, so **10 questions an hour are about 150,000**, most of it re-read from the cache, which is cheaper |

These are estimates from the size of what is sent (Claude Code 2.1, a clean setup), not from a bill. A long conversation, your
own plugins and MCP servers, and every step it takes to fix something on the computer add to them.

To spend less: raise `remarkMinutes`, set `remarksBy` to `book` (ready lines, no tokens), turn off `remarks` and `look`, or pick a
smaller `model`. Ollama runs on your computer and costs no tokens.

## Install

Needs Omarchy with its shell (made on 4.6). From a clone:

    ./install.sh                # plugin and smiley, no sudo
    bin/install-voice.sh en     # the voice, about 140 MB, runs on this computer; the pet offers it too

Or without a clone: `omarchy plugin add https://github.com/th3-Rocha/omarchy-pet --enable`.
Remove with `omarchy plugin remove rocha.pet`. That leaves the voice in `~/.local/share/omarchy-pet`, the settings in
`~/.config/omarchy-pet` and what it remembers in `~/.local/state/omarchy-pet`; delete those folders too to leave nothing behind.

What it uses: Superwhisper (or your own program, see `hear`) to understand speech, one of the assistants below,
and Tesseract only for remarks about the screen. Without one of them the rest keeps working and the pet says
what is missing.

## Who it talks to

| Assistant | Needs |
|---|---|
| Claude Code | `claude`, or the copy inside the Claude desktop app, signed in once |
| ChatGPT (untested) | the Codex CLI signed in with a ChatGPT account (the ChatGPT website has no way in) |
| Ollama (untested) | a running Ollama with a model |
| Anything else (untested) | `"command": ["program", "arg"]`: gets the prompt on stdin, prints the answer |

**Fixing things on the computer** works through Claude Code. Whatever it would need permission for
appears in the pet's bubble, in full, with Allow and Deny buttons. Only a click allows it: a voice can be
misheard. No click in a minute means no. Your own allow rules in Claude Code's settings still apply. Codex
stays in its read-only sandbox.

**Looking at the screen** is off until you turn it on in the settings, and works only while the pet is out and
visible: not when the session is locked, the monitor is off or a window is fullscreen. The picture never leaves
the computer and never touches the disk. It does two things:

- Every 12 to 37 minutes the pet may make a remark; it stays quiet when it has nothing good. It takes the names and titles of the windows on its monitor and
  reads the screen with Tesseract, here. The assistant gets only the topic: app names, titles without numbers or
  addresses, and up to twelve plain words that appear more than once. Meanwhile the screen has a colored border and
  the bubble says so; clicking the pet stops it. Windows that match `lookSkip` (password managers, private
  windows, banks) stop the whole glance. Titles can still say more than you'd like, so turn it off for private work.
- Once a minute the eyes look for things that stand out (see Body and eyes).

Speech becomes text with
[Superwhisper](https://superwhisper.com), in whichever mode it is set to (its cloud mode sends the audio
to them), or with any program you name: `"hear": ["program", "arg"]` gets the path of a WAV file as its last
argument and prints the words. What you say then goes to the assistant you chose. The voice is Piper, offline.

## Settings

`~/.config/omarchy-pet/config.json`, all optional: `name`, `language`, `animation` (`fluid` or `frames`), `roam`,
`size`, `agent`, `model`, `folder` (where the assistant runs), `voice` (a Piper `.onnx` of your own, not checked), `speed`, `effect` (`strange` or `none`), `eyes`, `eyesSeconds`,
`mic`, `instructions`, `command`, `hear`, `travel`, `remarks`, `remarksBy`, `remarkMinutes`, `look`, `lookMinutes`, `lookSkip` (regular expressions).

## Body and eyes

In the fluid animation the tentacles hang on springs: drag the pet, throw it, bounce it off the edges. Each of
the eyes chooses for itself where to look: around, at the pointer, or at something on the screen. With
"Look at my screen" on, `bin/eyes.py` finds those things once a minute by saliency detection (center-surround
contrast) on a picture a tenth of the size, in memory only, with no AI. `"eyes": false` leaves that out, `eyesSeconds`
changes how often.

## The mask

The smiley comes off. Grab it, pull, and let go: it falls, bounces and rolls, and the pet goes after it and puts it
back on by itself. Without it the pet says nothing at all, not even in the bubble, and whatever it was doing stops. It only looks at you.

## Monitors

The pet flies from one monitor to the next by itself, and you can drag or throw it across. Halfway through, each
monitor shows its half. It bounces only off the outer edge of the desktop, never rests over a seam, and doesn't go to a
monitor covered by a fullscreen window. `"travel": false` keeps it from changing monitors on its own.

## Remarks

The pet notices about fifty things people do on Omarchy and sometimes has a word to say. Finding out which is half the
fun, so they aren't listed here; `remarks/en.json` spoils them. It speaks little: at least twelve minutes
(`remarkMinutes`) between two remarks, common things are mostly let go, and when nothing good comes to mind it stays quiet.
The assistant writes each remark on the spot, knowing its last ten. The lines in `remarks/` give it the tone, and
stand in when no assistant answers within 20 seconds; one of those rests for a month once said. While a program is recording from the microphone it uses only the bubble.

`bin/notice.py` learns the names of programs started in a terminal, the kinds of windows and menus that open, and
facts such as the battery level. It never sees what you type, a program's arguments or window titles, and
keeps none of it. For a remark, the assistant is told which of the fifty things happened, as a fixed sentence
from `bin/deeds.json`, with the weekday and time. `"remarksBy": "book"` uses only the ready lines, and then nothing
leaves the computer. The settings turn it off (`"remarks": false`). It works only while the pet is out.

## Languages

English, Português (Brasil), Español, Français, Deutsch, Italiano, Nederlands, Polski, Русский and Türkçe.
The pet follows Omarchy's language when it is one of these and speaks English otherwise; `language` or the
settings pick another. It answers in the language it was spoken to, with that language's voice. Each voice is a download of its own (63 MB); when the
one it needs is missing, the answer stays in the balloon with a button to install it:

    bin/install-voice.sh en pt-BR     # one or more of: en pt-BR es fr de it nl pl ru tr

The installer accepts only the files this version of the pet knows: Piper's packages by hash (`bin/piper.lock`), and each voice by
commit, hash and size (`bin/voices.lock`). Downloads have size and time limits, and what doesn't match is deleted.
The pet checks the voice against the same list each time it loads one. A file that is missing or doesn't match, such as one
from an older installer, is not loaded: the pet offers to install it again, which replaces it. Only a model you name in
`voice`, kept outside `~/.local/share/omarchy-pet/voice`, is loaded unchecked.

Piper itself is checked by where it came from. When the installer finishes, it writes the hash of `bin/piper.lock` into Piper's
folder. Without that mark, or with another lock's, the pet doesn't run Piper and offers to install it again, and the installer
builds it again from nothing, keeping the voices that match. The mark shows that this installer put those packages there with their
hashes checked. It does not detect changes made later by something that can already write to your files.

Speech is understood in the language Superwhisper is set to; for several, set it to Automatic.
The translations were not checked by native speakers. Tests cover the ten catalogs and telling the languages apart.

## The two animations

Both come from `drawing/original.png`.

    python3 tools/trace.py     # drawing -> drawing/pet.svg and tools/shapes.json (numpy, Pillow)
    node tools/build.mjs       # shapes -> points tied to the skeleton, and the bar's face
    node tools/frames.mjs      # the frame-by-frame sheets (rsvg-convert, ImageMagick)

**Fluid** bends the traced outline along twelve tentacle chains and repaints it 60 times a second
(`art/PetRig.js`). **Frame by frame** flips through drawings with held poses and wobbly
ink, and uses about a quarter of the processor time.

`tools/font.py` draws the lettering in the balloon, `art/pet.ttf` (fontTools): capitals only, as in comics.
Commands waiting for a yes are shown in the normal font, exactly as they are. `tools/trailer.sh` draws the trailer again (qml6, ffmpeg, numpy).

Tests: `python3 -m unittest discover tests` and `node --test tests/*.mjs`.

## Credits

The creature is the "shoggoth with a smiley face", drawn and colored by **Tetraspace**
([@TetraspaceWest](https://x.com/TetraspaceWest)), who gave permission to use the drawing in this plugin and to list it in the
Omarchy plugin directory. Thank you!

## License

The code, the lettering, the texts and the trailer's music are [MIT](LICENSE). The creature's drawing belongs to
Tetraspace and is not covered; the permission is for this plugin, so ask before using it elsewhere: `drawing/`, `art/PetData.js`, `art/face.svg`, `art/frames/`, `tools/shapes.json` and the pictures made from it.

What it uses keeps its own license and is not included here: Piper (GPL-3.0) and its voices, downloaded when you install the
voice; Superwhisper, Tesseract and the assistants, which you install yourself.
