"""Turns lines on stdin into sound on stdout: a JSON header line, then 16-bit mono samples.

  voice.py VOICE.onnx SPEED    Piper, run by the Python of its own venv
  voice.py espeak SPEED        espeak-ng, robotic but tiny
"""
import io
import json
import subprocess
import sys
import wave


def piper(model, speed):
    from piper_tts import PiperVoice, SynthesisConfig
    voice = PiperVoice.load(model)
    how = SynthesisConfig(length_scale=1 / speed)
    list(voice.synthesize("oi", syn_config=how))  # the first run is the slow one

    def speak(text):
        sound, rate = b"", 22050
        for chunk in voice.synthesize(text, syn_config=how):
            sound, rate = sound + chunk.audio_int16_bytes, chunk.sample_rate
        return sound + b"\0\0" * (rate // 6), rate
    return speak


def espeak(speed):
    def speak(text):
        out = subprocess.run(["espeak-ng", "-v", "pt-br", "-s", str(int(165 * speed)), "--stdin", "--stdout"],
                             input=text.encode(), capture_output=True).stdout
        with wave.open(io.BytesIO(out)) as f:
            rate = f.getframerate()
        return out[44:], rate
    return speak


speed = min(2.0, max(0.5, float(sys.argv[2])))
speak = espeak(speed) if sys.argv[1] == "espeak" else piper(sys.argv[1], speed)
for line in sys.stdin:
    try:
        sound, rate = speak(line.strip())
    except Exception:
        sound, rate = b"", 22050
    sys.stdout.buffer.write(json.dumps({"bytes": len(sound), "rate": rate}).encode() + b"\n" + sound)
    sys.stdout.buffer.flush()
