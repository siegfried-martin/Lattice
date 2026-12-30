#!/usr/bin/env python3
"""Makes the sounds in made/: those we generate, and the missile's loop, cut from one of Kenney's.

    python3 sounds/make.py                 the generated ones
    python3 sounds/make.py --loops DIR     and that loop, from a folder with Kenney's Sci-Fi Sounds in it (needs ffmpeg)

Nothing but Python's own library. The same sounds come out every time.
"""
import array, math, os, random, subprocess, sys, wave, struct

RATE = 44100
HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "made")
TAU = math.tau
# loop's name: the file of Kenney's it's from
LOOPS = {"missile": "engine_circular_002"}


def save(name, xs, loop=False, peak=0.8):
    """peak: how loud its loudest moment is, of 1."""
    top = max(abs(x) for x in xs)
    data = array.array("h", (int(max(-1.0, min(1.0, x / top * peak)) * 32767) for x in xs)).tobytes()
    path = os.path.join(OUT, name + ".wav")
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(RATE)
        w.writeframes(data)
    if loop:   # a smpl chunk, which is how a WAV says that it loops; Godot goes by it
        smpl = struct.pack("<9I", 0, 0, 1000000000 // RATE, 60, 0, 0, 0, 1, 0) + struct.pack("<6I", 0, 0, 0, len(xs) - 1, 0, 0)
        with open(path, "r+b") as f:
            f.seek(0, 2)
            f.write(b"smpl" + struct.pack("<I", len(smpl)) + smpl)
            size = f.tell() - 8
            f.seek(4)
            f.write(struct.pack("<I", size))
    print("%-14s %.2f s%s" % (name, len(xs) / RATE, "  loops" if loop else ""))


def seamless(xs, over):
    """The end faded into the beginning, over this many seconds, so that it goes round without a join."""
    n = int(over * RATE)
    keep = len(xs) - n
    out = xs[:keep]
    for i in range(n):
        k = i / n * math.pi / 2
        out[i] = xs[i] * math.sin(k) + xs[keep + i] * math.cos(k)
    return out


def noise(seconds, band, width, rng):
    """Noise through a band-pass whose middle follows band(t), in Hz. width: 0 for a whistle, 1 for wide."""
    low = mid = one = two = 0.0
    out = []
    for i in range(int(seconds * RATE)):
        hz = min(band(i / RATE), RATE / 7.0)
        f = 2.0 * math.sin(math.pi * hz / RATE)
        low += f * mid
        mid += f * (rng.uniform(-1.0, 1.0) - low - (0.15 + 1.6 * width) * mid)
        k = 1.0 - math.exp(-TAU * hz * 1.8 / RATE)   # twice through a low-pass, or it's all hiss
        one += k * (mid - one)
        two += k * (one - two)
        out.append(two)
    return out


def tone(t, hz, parts):
    return sum(a * math.sin(TAU * hz * k * t) for k, a in parts)


def hum(seconds, parts):
    """Steady tones, (Hz, loudness) each. Every one goes round a whole number of times, so there's no join; two that are nearly the same
    swell and sink slowly."""
    out = [0.0] * int(seconds * RATE)
    for hz, loud in parts:
        turn = TAU * round(hz * seconds) / len(out)
        start = hz * 1.7
        for i in range(len(out)):
            out[i] += loud * math.sin(turn * i + start)
    return out


def swell(t, length, rise, fall):
    """An envelope: up over rise, down over the last fall, seconds."""
    return max(0.0, min(1.0, t / rise, (length - t) / fall))


def beeps(notes, parts, rise=0.004, fall=0.03, gap=0.0):
    """notes: (Hz, seconds), one after another; 0 Hz is a rest."""
    out = []
    for hz, length in notes:
        n = int(length * RATE)
        for i in range(n):
            t = i / RATE
            out.append(tone(t, hz, parts) * swell(t, length - gap, rise, fall) if hz else 0.0)
    return out


def generated():
    rng = random.Random(7)
    hard = [(1, 1.0), (2, 0.35), (3, 0.3), (5, 0.12)]
    soft = [(1, 1.0), (2, 0.18), (3, 0.06)]
    # A missile has been fired at you: quick and high, up and down.
    save("launched", beeps([(1245, 0.075), (932, 0.075)] * 5, hard, fall=0.012))
    # And it's coming: one of these over and over, closer together the nearer it is.
    save("closing", beeps([(1568, 0.065)], hard, fall=0.03))
    # Someone's after you: slower, lower and falling, not to be taken for a missile.
    save("hostile", beeps([(587, 0.17), (440, 0.26), (0, 0.07), (587, 0.17), (440, 0.34)], soft + [(1.012, 0.6)], rise=0.012, fall=0.09))
    # A laser: a buzz with an edge to it. Every part goes round a whole number of times in the second it lasts.
    fizz = seamless(noise(1.2, lambda t: 3200.0, 0.5, rng), 0.2)
    beam = []
    for i in range(RATE):
        t = i / RATE
        saw = sum(math.sin(TAU * 146 * k * t + k * k) / k for k in range(1, 9)) + 0.7 * sum(math.sin(TAU * 149 * k * t) / k for k in range(1, 9))
        beam.append(saw * (0.8 + 0.2 * math.sin(TAU * 31 * t)) + 0.35 * math.sin(TAU * 1752 * t) + 0.5 * fizz[i])
    save("beam", beam, loop=True)
    # Engines: a low hum. The big one is an octave under the small one, so that they go together in any ship, and has little of its lowest
    # note, which small speakers can't play. No noise in either: that makes an airplane of it.
    save("engine_small", hum(8.0, [(104, 1.0), (104.25, 0.6), (156, 0.22), (156.375, 0.16), (208, 0.2), (312, 0.05)]), loop=True)
    save("engine_big", hum(8.0, [(52, 0.8), (52.125, 0.5), (78, 0.3), (78.25, 0.2), (104, 0.8), (104.25, 0.45), (156, 0.16), (208, 0.08)]), loop=True)
    # And working harder: more of the same, and a tremble.
    push = hum(8.0, [(104, 1.0), (104.5, 0.7), (156, 0.5), (156.75, 0.35), (208, 0.3), (260, 0.12)])
    save("thrust", [x * (0.85 + 0.15 * math.sin(TAU * 5 * i / RATE)) for i, x in enumerate(push)], loop=True)
    # Speed on the Lattice and the hop lanes: air that isn't there, a long way down.
    wide = noise(6.5, lambda t: 210.0 + 40.0 * math.sin(TAU * t / 6.5 * 2) + 25.0 * math.sin(TAU * t / 6.5 * 5 + 1.0), 0.7, rng)
    save("rush", seamless(wide, 1.5), loop=True, peak=0.7)
    # A missile leaving: up, and away.
    length = 1.5
    whoosh = noise(length, lambda t: 350.0 + 2600.0 * math.exp(-((t - 0.22) / 0.2) ** 2) + 500.0 * math.exp(-t), 0.55, rng)
    save("whoosh", [x * min(1.0, i / RATE / 0.05) * math.exp(-2.6 * i / RATE) * swell(i / RATE, length, 0.01, 0.3) for i, x in enumerate(whoosh)])
    # Through a gate: a rush that rises, and a chord that falls away behind.
    length = 1.8
    air = noise(length, lambda t: 200.0 + 1900.0 * math.exp(-((t - 0.4) / 0.28) ** 2), 0.4, rng)
    gate = []
    turn = [0.0, 0.0, 0.0]
    for i, x in enumerate(air):
        t = i / RATE
        chord = 0.0
        for k, hz in enumerate((110.0, 165.0, 247.0)):
            turn[k] += hz * (0.7 + 0.6 * math.exp(-1.5 * t)) / RATE
            chord += math.sin(TAU * turn[k]) + 0.3 * math.sin(2 * TAU * turn[k])
        gate.append((x * math.exp(-((t - 0.38) / 0.3) ** 2) * 1.6 + 0.22 * chord * min(1.0, t / 0.12) * math.exp(-2.2 * t)) * swell(t, length, 0.01, 0.4))
    save("gate", gate)


def loops(folder):
    found = {os.path.splitext(f)[0]: os.path.join(d, f) for d, _, fs in os.walk(folder) for f in fs if f.endswith(".ogg")}
    for name, source in LOOPS.items():
        raw = subprocess.run(["ffmpeg", "-nostdin", "-v", "error", "-i", found[source], "-ac", "1", "-ar", str(RATE), "-f", "s16le", "-"], check=True, capture_output=True).stdout
        save(name, seamless([x / 32768.0 for x in array.array("h", raw)], 1.0), loop=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    generated()
    if "--loops" in sys.argv:
        loops(sys.argv[sys.argv.index("--loops") + 1])
