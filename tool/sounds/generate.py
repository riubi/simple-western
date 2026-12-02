"""Synthesizes the game's short sounds that aren't recordings: a lamp's
glass breaking, a train's whistle and a piano a bullet strikes.

    python3 tool/sounds/generate.py [SOUND...]

Writes assets/audio/<sound>.mp3, or only the sounds named. Each sound is worked out sample by sample
with the standard library, written as a WAV and turned into an MP3 by
ffmpeg, which has to be on the PATH. The noise is seeded, so each run
writes the same sounds.
"""

import math
import os
import random
import struct
import subprocess
import sys
import tempfile
import wave

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
AUDIO = os.path.join(ROOT, 'assets', 'audio')
RATE = 44100


def glass():
    """A lamp's glass breaking: a sharp crack and a splash of bright grit,
    shards ringing as they fly apart, and the last few tinkling down on the
    ground."""
    rng = random.Random(11)
    length = 1.0
    count = int(length * RATE)
    samples = [0.0] * count

    # The crack, and the glass bursting.
    burst = _highpass([rng.uniform(-1, 1) for _ in range(int(.35 * RATE))], 2600)
    for i, sample in enumerate(burst):
        t = i / RATE
        samples[i] += sample * (1.0 if t < .004 else .7 * math.exp(-t * 26))

    # Shards: each rings at a few pitches at once, as a plate of glass
    # does, and dies away quickly; thick at first, then a few falling.
    shards = [rng.uniform(0, .14) for _ in range(34)] + \
             [.16 + rng.expovariate(1 / .17) for _ in range(16)]
    for at in shards:
        if at > length - .1:
            continue
        falling = at > .15
        pitch = rng.uniform(2300, 7200)
        partials = [(1.0, 1.0), (2.76, .5), (5.4, .25)]
        loudness = rng.uniform(.25, .6) * (.5 if falling else 1) * math.exp(-at * 2)
        decay = rng.uniform(25, 70)
        first = int(at * RATE)
        for i in range(first, min(count, first + int(.16 * RATE))):
            t = (i - first) / RATE
            ring = sum(share * math.sin(2 * math.pi * pitch * ratio * t + ratio)
                       for ratio, share in partials if pitch * ratio < 16000)
            click = rng.uniform(-1, 1) if t < .0015 else 0
            samples[i] += loudness * (ring * math.exp(-t * decay) + .6 * click)

    return _lowpass(_highpass(samples, 900), 11000)


def _highpass(samples, cutoff):
    """Takes out what is below [cutoff] Hz, softly."""
    rc = 1 / (2 * math.pi * cutoff)
    alpha = rc / (rc + 1 / RATE)
    out = []
    last_in = last_out = 0.0
    for sample in samples:
        last_out = alpha * (last_out + sample - last_in)
        last_in = sample
        out.append(last_out)
    return out


def _lowpass(samples, cutoff):
    """Takes out what is above [cutoff] Hz, softly."""
    rc = 1 / (2 * math.pi * cutoff)
    alpha = (1 / RATE) / (rc + 1 / RATE)
    out = []
    last = 0.0
    for sample in samples:
        last += alpha * (sample - last)
        out.append(last)
    return out


def whistle():
    """A steam whistle's chord, blown twice: a short blast and a long one,
    breathy with steam."""
    rng = random.Random(3)
    blasts = [(0, .35), (.5, 1.25)]
    length = 1.9
    chord = [370.0, 466.0, 554.0]
    samples = []
    noise = 0.0
    for i in range(int(length * RATE)):
        t = i / RATE
        loudness = 0.0
        for begin, end in blasts:
            if begin <= t < end + .15:
                rise = min(1, (t - begin) / .05)
                fall = 1 if t < end else max(0, 1 - (t - end) / .15)
                loudness = max(loudness, rise * fall)
        if loudness == 0:
            samples.append(0)
            continue
        # The pitch sags a little as each blast opens.
        sag = 1 - .03 * math.exp(-(t % .5) * 8)
        tone = sum(math.sin(2 * math.pi * note * sag * t) +
                   .25 * math.sin(4 * math.pi * note * sag * t) for note in chord) / len(chord)
        noise = .85 * noise + .15 * rng.uniform(-1, 1)
        samples.append(loudness * (.6 * tone + .5 * noise))
    return samples


def piano(take):
    """A bullet striking a saloon's upright piano: a thud in its wood and a
    few keys jangling at once, out of tune, as an old piano's are, ringing
    on a while. Each [take] strikes other keys."""
    rng = random.Random(70 + take)
    length = 1.4
    count = int(length * RATE)
    samples = [0.0] * count

    # The thud: low noise, gone at once.
    thud = _lowpass([rng.uniform(-1, 1) for _ in range(int(.08 * RATE))], 500)
    for i, sample in enumerate(thud):
        samples[i] += 2.5 * sample * math.exp(-i / RATE * 40)

    # The keys: a cluster of neighbouring notes, each string a little off
    # its twin, as in an honky-tonk piano.
    root = rng.choice([45, 47, 50, 52, 55])
    notes = [root + step for step in rng.sample([0, 1, 3, 4, 6, 7, 11, 12], 3)]
    for n, note in enumerate(notes):
        pitch = 440 * 2 ** ((note - 69) / 12)
        detune = rng.uniform(1.004, 1.012)
        start = int(rng.uniform(0, .012) * RATE)
        loudness = rng.uniform(.6, 1) / (1 + n * .2)
        for i in range(start, count):
            t = (i - start) / RATE
            tone = 0.0
            for harmonic, share in ((1, 1.0), (2, .5), (3, .3), (4, .15), (5, .08)):
                for twin in (1.0, detune):
                    tone += share * math.sin(2 * math.pi * pitch * harmonic * twin * t)
            samples[i] += loudness * tone * (math.exp(-t * 3.2) * .8 + math.exp(-t * 14) * .6) * \
                min(1, t / .002)
    return _lowpass(samples, 6000)


SOUNDS = {
    'glass': glass,
    'whistle': whistle,
    **{f'piano-{take}': (lambda take=take: piano(take)) for take in range(1, 5)},
}


def write_mp3(name, samples):
    peak = max(abs(sample) for sample in samples) or 1
    frames = b''.join(struct.pack('<h', round(sample / peak * 32000)) for sample in samples)
    with tempfile.TemporaryDirectory() as folder:
        path = os.path.join(folder, name + '.wav')
        with wave.open(path, 'wb') as out:
            out.setnchannels(1)
            out.setsampwidth(2)
            out.setframerate(RATE)
            out.writeframes(frames)
        subprocess.run(
            ['ffmpeg', '-loglevel', 'error', '-y', '-i', path, '-codec:a', 'libmp3lame',
             '-b:a', '64k', '-map_metadata', '-1', os.path.join(AUDIO, name + '.mp3')],
            check=True)


def main():
    names = sys.argv[1:] or list(SOUNDS)
    for name in names:
        write_mp3(name, SOUNDS[name]())


if __name__ == '__main__':
    main()
