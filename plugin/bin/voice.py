"""Turns lines on stdin, {"text", "voice"}, into sound on stdout: a JSON header line, then 16-bit mono samples.

  voice.py piper SPEED [FIRST.onnx]   Piper, run by the Python of its own venv; FIRST loads ahead
  voice.py espeak SPEED               espeak-ng, robotic but tiny
"""
import io
import json
import subprocess
import sys
import wave


def piper(speed, first):
    from piper_tts import PiperVoice, SynthesisConfig
    loaded = {}
    how = SynthesisConfig(length_scale=1 / speed)

    def load(model):
        if model not in loaded:
            loaded[model] = PiperVoice.load(model)
            list(loaded[model].synthesize("a", syn_config=how))  # the first run is the slow one
        return loaded[model]

    if first:
        load(first)

    def speak(text, model):
        voice = load(model)
        sound, rate = b"", 22050
        for chunk in voice.synthesize(text, syn_config=how):
            sound, rate = sound + chunk.audio_int16_bytes, chunk.sample_rate
        return sound + b"\0\0" * (rate // 6), rate
    return speak


def espeak(speed):
    def speak(text, language):
        out = subprocess.run(["espeak-ng", "-v", language, "-s", str(int(165 * speed)), "--stdin", "--stdout"],
                             input=text.encode(), capture_output=True).stdout
        with wave.open(io.BytesIO(out)) as f:
            rate = f.getframerate()
        return out[44:], rate
    return speak


speed = min(2.0, max(0.5, float(sys.argv[2])))
speak = espeak(speed) if sys.argv[1] == "espeak" else piper(speed, "".join(sys.argv[3:]))
for line in sys.stdin:
    try:
        asked = json.loads(line)
        sound, rate = speak(asked["text"], asked["voice"])
    except Exception:
        sound, rate = b"", 22050
    sys.stdout.buffer.write(json.dumps({"bytes": len(sound), "rate": rate}).encode() + b"\n" + sound)
    sys.stdout.buffer.flush()
