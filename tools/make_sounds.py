"""Creates the soft warning sounds of the addon: python3 tools/make_sounds.py
Needs numpy and soundfile. Struck bars and bells are modelled as a sum of fading sine waves in a
small room; nothing is sampled or copied from other works."""
import pathlib
import numpy as np
import soundfile

RATE = 44100
LENGTH = 0.95               # seconds, including the fading room
OUT = pathlib.Path(__file__).resolve().parent.parent / "HealerAlertsForever" / "Sounds"

# (multiple of the base pitch, loudness, seconds until it has faded to a third)
WOOD = [(1, 1, 0.20), (2, 0.10, 0.12), (3.93, 0.14, 0.05), (9.2, 0.02, 0.015)]
BELL = [(0.5, 0.22, 0.30), (1, 1, 0.26), (1.003, 0.45, 0.24), (2, 0.28, 0.16), (2.4, 0.08, 0.12), (3.01, 0.09, 0.08)]
FELT = [(1, 1, 0.13), (1.5, 0.12, 0.09), (2, 0.22, 0.07), (3, 0.05, 0.04)]


def strike(out, start, pitch, partials, loudness=1.0, attack=0.008):
    t = np.arange(len(out) - int(RATE * start)) / RATE
    note = sum(level * np.sin(2 * np.pi * pitch * ratio * t) * np.exp(-t / decay) for ratio, level, decay in partials)
    # A rounded start instead of a click.
    rise = np.where(t < attack, 0.5 - 0.5 * np.cos(np.pi * np.minimum(t / attack, 1)), 1)
    out[-len(t):] += loudness * note * rise


def room(sound, amount):
    """a small, dark room: fading noise without its high part"""
    t = np.arange(int(RATE * 0.45)) / RATE
    noise = np.random.default_rng(7).standard_normal(len(t)) * np.exp(-t / 0.11) * np.minimum(t / 0.012, 1)
    size = len(sound) + len(noise)
    spectrum = np.fft.rfft(noise, size) / (1 + (np.fft.rfftfreq(size, 1 / RATE) / 1400) ** 2)
    wet = np.fft.irfft(np.fft.rfft(sound, size) * spectrum, size)[:len(sound)]
    return sound + amount * wet * np.abs(sound).max() / np.abs(wet).max()


def finish(sound, amount, peak):
    sound = room(sound, amount)
    end = int(RATE * 0.25)
    sound[-end:] *= 0.5 + 0.5 * np.cos(np.linspace(0, np.pi, end))
    return peak * sound / np.abs(sound).max()


def make(notes, partials, amount, peak, attack):
    out = np.zeros(int(RATE * LENGTH))
    for start, pitch, loudness in notes:
        strike(out, start, pitch, partials, loudness, attack)
    return finish(out, amount, peak)


SOUNDS = {
    "SoftGong": make([(0, 523.25, 0.9), (0.17, 392.0, 1)], WOOD, 0.22, 0.6, 0.006),      # C5, G4
    "SoftBell": make([(0, 587.33, 1)], BELL, 0.25, 0.55, 0.010),                          # D5
    "SoftPulse": make([(0, 220.0, 1), (0.2, 220.0, 0.85)], FELT, 0.18, 0.7, 0.014),       # A3 twice
}
if __name__ == "__main__":
    for name, sound in SOUNDS.items():
        soundfile.write(OUT / f"{name}.ogg", sound, RATE, format="OGG", subtype="VORBIS")
        power = np.abs(np.fft.rfft(sound)) ** 2
        pitch = np.fft.rfftfreq(len(sound), 1 / RATE)
        print(f"{name}: {len(sound) / RATE:.2f} s, centre {(power * pitch).sum() / power.sum():.0f} Hz, "
              f"above 2 kHz {100 * power[pitch > 2000].sum() / power.sum():.2f} %")
