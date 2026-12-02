"""Synthesizes the game's short sounds that aren't recordings: a lamp's
glass breaking and a train's whistle.

    python3 tool/sounds/generate.py

Writes assets/audio/<sound>.mp3. Each sound is worked out sample by sample
with the standard library, written as a WAV and turned into an MP3 by
ffmpeg, which has to be on the PATH. The noise is seeded, so each run
writes the same sounds.
"""

import math
import os
import random
import struct
import subprocess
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


SOUNDS = {
    'glass': glass,
    'whistle': whistle,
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
    for name, make in SOUNDS.items():
        write_mp3(name, make())


if __name__ == '__main__':
    main()
