"""Turns lines on stdin, {"text", "voice"}, into sound on stdout: a JSON header line, then 16-bit mono samples.

  voice.py piper SPEED FIRST.onnx [own]   Piper, run by the Python of its own venv; FIRST loads ahead ("" for none).
                                      Higher and a little unsteady; "echo" in a line adds an echo
  voice.py piper-plain …              the same voice untouched
  voice.py espeak SPEED               espeak-ng, robotic but tiny

Piper loads only the files in voices.lock, the list install-voice.sh downloads from: a voice that is missing, or
isn't the pinned one, gets the header {"bytes": 0, "refused": true}. With "own" it is the user's own model, not checked.
"""
import hashlib
import io
import json
import math
import os
import subprocess
import sys
import wave


PITCH = 1.24  # a bit under four semitones up


def strange(sound, rate, echo):
    """Small, friendly and not quite from here. Needs numpy, which Piper's venv has."""
    import numpy as np
    dry = np.frombuffer(sound, np.int16).astype(np.float32)
    # A slow, tiny wobble in pitch: read the sound at a wavering place.
    at = np.arange(len(dry), dtype=np.float64)
    at += 0.0011 * rate * np.sin(2 * math.pi * 4.6 * at / rate)
    voice = np.interp(at, np.arange(len(dry)), dry)
    if echo:
        tail = np.zeros(len(voice) + int(rate * 0.9), np.float32)
        tail[:len(voice)] = voice
        for delay, loud in ((0.17, 0.34), (0.34, 0.2), (0.53, 0.11), (0.74, 0.05)):
            start = int(delay * rate)
            tail[start:start + len(voice)] += voice[:len(tail) - start] * loud
        voice = tail
    top = np.abs(voice).max(initial=1)
    return (voice * min(1, 30000 / top)).astype(np.int16).tobytes()


class Refused(Exception):
    """A voice that isn't one of the pinned files."""


def pinned(path, lock=os.path.join(os.path.dirname(os.path.abspath(__file__)), "voices.lock")):
    """The bytes of a file, if they are the ones voices.lock has under its name."""
    name = os.path.basename(path)
    with open(lock) as f:
        rows = [line.split() for line in f if not line.startswith("#")]
    known = next(((row[2], int(row[3])) for row in rows if len(row) == 4 and os.path.basename(row[1]) == name), None)
    try:
        if known:
            with open(path, "rb") as f:
                if os.fstat(f.fileno()).st_size == known[1]:
                    data = f.read(known[1] + 1)
                    if len(data) == known[1] and hashlib.sha256(data).hexdigest() == known[0]:
                        return data
    except OSError:
        pass
    raise Refused(f"{name} is missing or is not the file this version of the pet knows. Run install-voice.sh again.")


def piper(speed, first, own, odd):
    import onnxruntime
    from piper_tts import PiperConfig, PiperVoice, SynthesisConfig
    loaded = {}
    how = SynthesisConfig(length_scale=(PITCH if odd else 1) / speed)

    def load(model):
        if model not in loaded:
            if own:
                loaded[model] = PiperVoice.load(model)
            else:
                # Checked every time (some 50 ms), and loaded from the very bytes that were checked.
                config = PiperConfig.from_dict(json.loads(pinned(model + ".json")))
                loaded[model] = PiperVoice(config=config, session=onnxruntime.InferenceSession(
                    pinned(model), providers=["CPUExecutionProvider"]))
            list(loaded[model].synthesize("a", syn_config=how))  # the first run is the slow one
        return loaded[model]

    if first:
        try:
            load(first)
        except Refused:
            pass  # told when a line asks for it

    def speak(text, model, echo):
        voice = load(model)
        sound, rate = b"", 22050
        for chunk in voice.synthesize(text, syn_config=how):
            sound, rate = sound + chunk.audio_int16_bytes, chunk.sample_rate
        if odd and sound:
            # Spoken slower and played faster: higher, at the same pace.
            rate = int(rate * PITCH)
            sound = strange(sound, rate, echo)
        return sound + b"\0\0" * (rate // 6), rate
    return speak


def espeak(speed):
    def speak(text, language, echo):
        out = subprocess.run(["espeak-ng", "-v", language, "-s", str(int(165 * speed)), "--stdin", "--stdout"],
                             input=text.encode(), capture_output=True).stdout
        with wave.open(io.BytesIO(out)) as f:
            rate = f.getframerate()
        return out[44:], rate
    return speak


def main():
    speed = min(2.0, max(0.5, float(sys.argv[2])))
    speak = espeak(speed) if sys.argv[1] == "espeak" else piper(speed, sys.argv[3], sys.argv[4:] == ["own"], sys.argv[1] == "piper")
    for line in sys.stdin:
        head, sound = {}, b""
        try:
            asked = json.loads(line)
            sound, head["rate"] = speak(asked["text"], asked["voice"], asked.get("echo", False))
        except Refused as why:
            print(why, file=sys.stderr)
            head["refused"] = True
        except Exception:
            pass
        sys.stdout.buffer.write(json.dumps({"bytes": len(sound), "rate": 22050, **head}).encode() + b"\n" + sound)
        sys.stdout.buffer.flush()


if __name__ == "__main__":
    main()
