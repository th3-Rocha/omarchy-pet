"""The trailer's music, made here: a slow hum that stops while the mask is off.
trailer-sound.py OUT.wav SECONDS OFF ON"""
import sys, wave
import numpy as np
out, length, off, on = sys.argv[1], *map(float, sys.argv[2:])
rate = 44100
t = np.arange(int(length * rate)) / rate
rng = np.random.default_rng(3)
sound = np.zeros((2, len(t)))
chords = [(55, 110, 164.8, 220, 261.6), (43.65, 87.3, 130.8, 220, 261.6), (49, 98, 146.8, 196, 246.9), (41.2, 82.4, 164.8, 207.7, 246.9)]
for i in range(int(length / 5) + 1):
    shape = np.clip((t - i * 5 + 1) / 2, 0, 1) * np.clip((i * 5 + 6 - t) / 2, 0, 1)
    for n, note in enumerate(chords[i % 4]):
        for side in (0, 1):
            drift = 1 + 0.0025 * (side * 2 - 1) + 0.002 * np.sin(t * 0.7 + n)
            phase = 2 * np.pi * np.cumsum(note * drift) / rate
            sound[side] += shape * (np.sin(phase) + 0.3 * np.sin(2 * phase + n)) * 0.1 / (1 + n * 0.35)
def pluck(at, note, loud=0.2):
    k = np.clip(t - at, 0, None)
    tone = (t >= at) * np.exp(-k * 3.2) * np.sin(2 * np.pi * note * k + 2.2 * np.exp(-k * 9) * np.sin(2 * np.pi * note * 2 * k))
    for side in (0, 1):
        sound[side] += loud * tone * (0.7 + 0.3 * (side == int(at * 7) % 2))
for i, at in enumerate(np.arange(4, length - 5, 0.625)):
    if rng.random() < 0.6:
        pluck(at, rng.choice([440, 523.3, 659.3, 784, 880]) / (1 + (i % 4 == 0)), 0.09)
# Cut dead when it comes off, back with a small bright chord.
gate = 1 - ((t > off) & (t < on)) * np.clip((t - off) / 0.03, 0, 1)
sound *= gate
for note in (523.3, 659.3, 1046.5):
    pluck(on, note, 0.14)
sound *= np.clip(t / 2, 0, 1) * np.clip((length - t) / 2.5, 0, 1)
sound *= 0.7 / np.abs(sound).max()
with wave.open(out, "wb") as f:
    f.setnchannels(2); f.setsampwidth(2); f.setframerate(rate)
    f.writeframes((sound.T * 32767).astype(np.int16).tobytes())
