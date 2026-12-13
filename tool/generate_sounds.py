"""Generates Zynk's notification and alarm sounds (synthesized, no samples).

Usage: python tool/generate_sounds.py .
Writes WAV files to android/app/src/main/res/raw/.
"""
import math, os, struct, sys, wave

RATE = 22050
ROOT = sys.argv[1]
OUT = os.path.join(ROOT, 'android/app/src/main/res/raw')


def bell(freq, start, length, volume, decay=4.0):
    """A soft bell: fundamental plus two partials with exponential decay."""
    def sample(t):
        if t < start or t > start + length:
            return 0.0
        x = t - start
        attack = min(1.0, x / 0.008)
        env = attack * math.exp(-decay * x)
        tone = (math.sin(2 * math.pi * freq * x)
                + 0.35 * math.sin(2 * math.pi * freq * 2.01 * x)
                + 0.12 * math.sin(2 * math.pi * freq * 3.02 * x))
        return volume * env * tone / 1.47
    return sample


def render(name, duration, voices):
    frames = bytearray()
    for i in range(int(RATE * duration)):
        t = i / RATE
        v = sum(voice(t) for voice in voices)
        v = max(-1.0, min(1.0, v))
        frames += struct.pack('<h', int(v * 32000))
    with wave.open(os.path.join(OUT, name + '.wav'), 'wb') as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(bytes(frames))


os.makedirs(OUT, exist_ok=True)
# "Campana": two rising notes (E5 -> B5).
render('zynk_chime', 1.4, [bell(659.25, 0.0, 1.4, 0.6), bell(987.77, 0.16, 1.24, 0.55)])
# "Burbuja": three quick soft notes (C6 E6 G6).
render('zynk_pop', 1.0, [bell(1046.5, 0.0, 1.0, 0.45, 7), bell(1318.5, 0.09, 0.9, 0.45, 7),
                         bell(1568.0, 0.18, 0.8, 0.5, 6)])
# "Alarma": a bright four-note phrase that loops cleanly (2.4 s).
notes = [880.0, 1108.7, 1318.5, 1108.7]
render('zynk_alarm', 2.4, [bell(f, i * 0.3, 0.9, 0.7, 5) for i, f in enumerate(notes)]
       + [bell(f, 1.2 + i * 0.3, 0.9, 0.7, 5) for i, f in enumerate(notes)])
print('done')
