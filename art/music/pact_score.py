"""The music of the Build Communicator ending (#478), on synth.py's instruments.

The tune is Velle's motif let out: D-Eb-D-A, the half-step the horror's music
never gets past, becomes D-E-D-A and goes on:

    D  E  D  A  |  B  A  F# E  |  D  E  F# B  |  A  F# E  D
    (D)            (G   A)        (Bm)           (G   A   D)

Cues (music/pact_*.ogg):
  call    loop   the communicator and the parley: a drone, far choir, bells
                 that ask with the motif's dark half-step
  flight  once   over the clouds. Bar REVEAL_BAR is the city (data/pact.gd
                 FLIGHT_REVEAL_S)
  city    loop   the walk: kalimba, harp, a little drum
  well    loop   under the call and answer at the well
  answer1..4     the city's reply to each line of the song
  bell0..6       the city's seven bells, big to small: low to high
  note / chime   one whistled note and one bell, D5, pitched by the game
  song    once   the Long Song: solo, city, everything, down through the
                 rock, and to sleep (data/pact.gd SONG_*)
  orbit   once   the planet from above, and the company
  home    once   years later
Run from the Dome Keeper folder: python art/music/pact_score.py [cue ...]
"""
import os
import sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import synth as S  # noqa: E402
from score import write_ogg  # noqa: E402

SR = S.SR
OUT = "mods-unpacked/flantor-StoryMode/music/"

D, E, FS, G, A, B, CS = 62, 64, 66, 67, 69, 71, 73
TUNE = [[74, 76, 74, 81], [83, 81, 78, 76], [74, 76, 78, 83], [81, 78, 76, 74]]
# two chords a bar
CHORDS = [([50, 57, 62, 66], [50, 57, 62, 69]), ([55, 59, 62, 67], [57, 61, 64, 69]), ([47, 54, 62, 66], [47, 54, 59, 66]), ([55, 59, 62, 67], [50, 57, 62, 66])]
BASS = [(38, 38), (43, 45), (35, 35), (43, 38)]


# ---- gentler instruments -------------------------------------------------

def pluck(midi, vel=1.0, ring=2.2, p=0.0, soft=1.0):
    """A harp string: partials that die faster the higher they are."""
    n = int(ring * SR)
    t = np.arange(n) / SR
    f = S.hz(midi)
    x = np.zeros(n)
    for k in range(1, 9):
        if f * k > 12000:
            break
        x += np.sin(2 * np.pi * f * k * (1 + 0.0003 * k * k) * t) * np.exp(-t * (1.6 + k * 1.3 * soft) / ring * 2.0) / k ** (1.25 * soft)
    x += S.bp(S._rng.standard_normal(n), 900, 4000) * np.exp(-t / 0.006) * 0.12
    return S.pan2(x * vel * 0.17, p)


def kalimba(midi, vel=1.0, p=0.0):
    n = int(1.6 * SR)
    t = np.arange(n) / SR
    f = S.hz(midi)
    x = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.42)
    x += 0.35 * np.sin(2 * np.pi * f * 2.0 * t) * np.exp(-t / 0.16)
    x += 0.16 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t / 0.05)
    x += S.bp(S._rng.standard_normal(n), 400, 2000) * np.exp(-t / 0.008) * 0.2
    return S.pan2(x * vel * 0.2, p)


def glass(midi, vel=1.0, ring=3.4, p=0.0):
    """A small glass bell, sweet: no minor tierce, so it sits in a major tune."""
    n = int(ring * SR)
    t = np.arange(n) / SR
    f = S.hz(midi)
    x = np.zeros(n)
    for r, g, d in ((1.0, 1.0, 1.0), (2.0, 0.42, 0.55), (3.01, 0.2, 0.3), (4.2, 0.12, 0.16), (6.8, 0.06, 0.08)):
        x += g * np.sin(2 * np.pi * f * r * t + S._rng.uniform(0, 6)) * np.exp(-t / (d * ring * 0.32))
    x *= np.clip(t / 0.002, 0, 1)
    y = np.stack([x, np.roll(x, 31)], 1) * 0.75 + S.pan2(x, p) * 0.35
    return y * vel * 0.13


def whistle(midi, dur, vel=1.0, frm=None, p=0.0, breath=0.05, attack=0.07):
    """The keeper's voice: a whistle in a helmet. `frm`: slides from there."""
    n = int((dur + 0.35) * SR)
    t = np.arange(n) / SR
    m = np.full(n, float(midi))
    if frm is not None:
        m = midi + (frm - midi) * np.exp(-t / 0.035)
    vib = 0.16 * np.sin(2 * np.pi * 5.1 * t) * np.clip((t - 0.22) / 0.4, 0, 1)
    f = 440.0 * 2 ** ((m + vib - 69) / 12)
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + 0.16 * np.sin(2 * ph) + 0.05 * np.sin(3 * ph)
    air = S.bp(S._rng.standard_normal(n), max(200, S.hz(midi) * 0.8), min(9000, S.hz(midi) * 2.6)) * breath * 3
    e = S.env(n, attack, 0.6, 0.85, 0.3, hold=dur)
    return S.pan2((x + air) * e * vel * 0.17, p)


def pad(midis, dur, vel=1.0, bright=1500, attack=1.2, release=1.8):
    return S.strings_long(midis, dur, vel, bright=bright, attack=attack, release=release)


def shaker(vel=1.0, p=0.3):
    n = int(0.11 * SR)
    t = np.arange(n) / SR
    x = S.bp(S._rng.standard_normal(n), 3500, 8500) * np.clip(t / 0.02, 0, 1) * np.exp(-t / 0.025)
    return S.pan2(x * vel * 0.09, p)


def drum(vel=1.0, pitch=1.0, p=0.0):
    """A hand drum, warm."""
    n = int(0.6 * SR)
    t = np.arange(n) / SR
    f = (88 + 50 * np.exp(-t / 0.03)) * pitch
    x = np.sin(2 * np.pi * np.cumsum(f) / SR) * np.exp(-t / 0.16)
    x += S.bp(S._rng.standard_normal(n), 200, 1400) * np.exp(-t / 0.014) * 0.35
    return S.pan2(x * vel * 0.34, p)


# ---- rendering ------------------------------------------------------------

def loop(track, name, room=3.4, rms=0.13):
    l = track.render(room)
    l, _ = S.master(l, target_rms=rms)
    save(name, sum(l.values()))


def once(track, name, room=3.4, rms=0.17, tail=5.0, fade=0.0):
    mix = sum(track.dry[k] + S.reverb(track.wet[k], room) for k in track.dry)
    n = min(mix.shape[0], track.length + int(tail * SR))
    x = S.hp(mix[:n].T, 28).T
    body = x[: track.length]
    g = rms / max(1e-9, np.sqrt((body ** 2).mean()))
    x = np.tanh(x * g / 0.93) * 0.93
    f = int(max(0.6, fade) * SR)
    x[-f:] *= (np.linspace(1, 0, f) ** 1.5)[:, None]
    save(name, x)


def save(name, x):
    write_ogg(os.path.join(OUT, "pact_%s.ogg" % name), x)
    print("pact_%s %.2fs rms %.3f peak %.3f" % (name, x.shape[0] / SR, np.sqrt((x ** 2).mean()), np.abs(x).max()))


def arp(T, layer, bar, chord, inst, vel, step=0.5, up=12, send=0.35, pattern=(0, 1, 2, 3, 2, 1, 3, 2), beats=4, start=0.0):
    i = 0
    b = 0.0
    while b < beats - 1e-6:
        m = chord[pattern[i % len(pattern)] % len(chord)] + up
        T.put(layer, bar * 4 + start + b, inst(m, vel * (1.0 if i % 4 == 0 else 0.72), p=-0.4 + 0.8 * ((i * 3) % 8) / 7.0), send)
        b += step
        i += 1


def tune_bar(T, layer, bar, k, inst, vel, oct_=0, send=0.4, lens=(1, 1, 1, 1)):
    for i, m in enumerate(TUNE[k % 4]):
        T.put(layer, bar * 4 + i, inst(m + oct_, lens[i], vel), send)


# ---- the cues -------------------------------------------------------------

def call():
    T = S.Track(60, 8, ["m"])
    for bar in range(0, 8, 4):
        T.put("m", bar * 4, pad([38, 45, 50], 15.0, 0.8, 900, 3.0, 3.5), 0.5)
        T.put("m", bar * 4 + 4, S.choir([62, 69], 8.0, 0.30, 2.6, 3.4, "oh"), 0.9)
        T.put("m", bar * 4, S.sub(26, 15.0, 0.9), 0.0)
    ask = [(1, 74), (2, 75), (3, 74), (5, 69)]
    for b, m in ask:
        T.put("m", b, glass(m, 0.75, 4.5), 1.0)
    for b, m in [(17, 74), (18, 76), (19, 74), (21, 81)]:
        T.put("m", b, glass(m, 0.65, 4.5), 1.0)
    for b, m in [(9, 86), (11.5, 81), (25, 90), (27.5, 88), (29, 81)]:
        T.put("m", b, glass(m, 0.28, 4.0, 0.5), 1.2)
    T.put("m", 24, whistle(57, 5.0, 0.30, frm=55, breath=0.25, attack=1.2), 1.2)
    loop(T, "call", 4.2, 0.10)


REVEAL_BAR = 14


def flight():
    T = S.Track(72, 24, ["m"])
    # off the ground
    for bar in range(0, 4):
        ch = CHORDS[bar % 4]
        T.put("m", bar * 4, pad(ch[0], 1.9, 0.5 + bar * 0.1, 1500 + bar * 400, 0.6, 0.8), 0.4)
        T.put("m", bar * 4 + 2, pad(ch[1], 1.9, 0.5 + bar * 0.1, 1500 + bar * 400, 0.4, 0.8), 0.4)
        arp(T, "m", bar, ch[0], pluck, 0.6 + bar * 0.08, 0.5, 12)
        T.put("m", bar * 4, S.sub(BASS[bar][0], 1.6, 0.7), 0)
    T.put("m", 12, S.riser(3.2, 0.5), 0.3)
    # over the clouds
    for bar in range(4, 12):
        k = bar % 4
        ch = CHORDS[k]
        for h in (0, 1):
            T.put("m", bar * 4 + h * 2, pad(ch[h], 1.7, 0.75, 2600, 0.25, 0.7), 0.35)
            T.put("m", bar * 4 + h * 2, S.sub(BASS[k][h], 1.5, 1.0), 0)
            arp(T, "m", bar, ch[h], pluck, 0.75, 0.25, 12 if h == 0 else 24, beats=2, start=h * 2, pattern=(0, 1, 2, 3, 2, 3, 1, 2))
        tune_bar(T, "m", bar, k, lambda m, l, v: whistle(m, l * 0.80, v, breath=0.09), 0.55 if bar < 8 else 0.5, 0, 0.6)
        if bar >= 8:
            tune_bar(T, "m", bar, k, lambda m, l, v: S.strings_long([m, m - 12], l * 0.85, v, 3600, 0.08, 0.3), 0.75, 0, 0.45)
            for b in (0, 1.5, 2, 3.5):
                T.put("m", bar * 4 + b, S.taiko(0.34 if b in (0, 2) else 0.2, 1.1), 0.35)
        else:
            T.put("m", bar * 4, S.taiko(0.28, 1.0), 0.4)
    T.put("m", 16, S.crash(0.5), 0.5)
    T.put("m", 32, S.crash(0.7), 0.5)
    # into the cloud: everything falls away
    T.put("m", 48, pad([50, 57, 62], 6.6, 0.6, 800, 0.8, 0.6), 0.6)
    T.put("m", 48, S.choir([62, 69, 74], 6.3, 0.25, 2.5, 0.5, "oh"), 1.0)
    for i, m in enumerate([74, 76, 74]):
        T.put("m", 50 + i, glass(m + 12, 0.7, 4), 1.2)
    T.put("m", 52, S.riser(3.3, 1.2), 0.4)
    # THE CITY
    R = REVEAL_BAR * 4
    T.put("m", R, S.boom(1.2), 0.3)
    T.put("m", R, S.crash(1.5), 0.6)
    T.put("m", R, S.gong(0.6, 8), 0.4)
    for j in range(8):
        bar = REVEAL_BAR + j
        k = j % 4
        ch = CHORDS[k]
        v = 1.0 if j < 4 else 0.85
        for h in (0, 1):
            T.put("m", bar * 4 + h * 2, S.choir([c + 12 for c in ch[h]], 1.8, 0.75 * v, 0.12, 0.9, "ah"), 0.8)
            T.put("m", bar * 4 + h * 2, S.brass(ch[h][:3], 1.7, 0.42 * v, 0.1, 0.5, 700, 1900), 0.4)
            T.put("m", bar * 4 + h * 2, pad([c + 12 for c in ch[h]], 1.8, 0.6, 4200, 0.12, 0.8), 0.4)
            T.put("m", bar * 4 + h * 2, S.sub(BASS[k][h], 1.7, 1.4), 0)
            arp(T, "m", bar, ch[h], pluck, 0.6, 0.25, 24, beats=2, start=h * 2)
        tune_bar(T, "m", bar, k, lambda m, l, vv: S.strings_long([m, m + 12], l * 0.95, vv, 5200, 0.05, 0.4), 0.95 * v, 0, 0.5)
        tune_bar(T, "m", bar, k, lambda m, l, vv: S.choir([m], l * 0.95, vv, 0.06, 0.4, "ah"), 0.75 * v, 0, 0.8)
        tune_bar(T, "m", bar, k, lambda m, l, vv: glass(m + 12, vv, 3), 0.7, 0, 0.7)
        for b, tv in ((0, 0.8), (1.5, 0.3), (2, 0.6), (3, 0.35), (3.5, 0.35)):
            T.put("m", bar * 4 + b, S.taiko(tv * v, 0.9), 0.4)
    T.put("m", R + 16, S.crash(1.2), 0.6)
    # and it stays
    T.put("m", R + 32, S.choir([62, 66, 69, 74], 6.0, 0.6, 0.2, 3.2, "ah"), 0.9)
    T.put("m", R + 32, pad([38, 50, 57, 62, 66], 6.0, 0.8, 2600, 0.2, 3.5), 0.5)
    for i, m in enumerate([86, 88, 86, 93]):
        T.put("m", R + 34 + i, glass(m, 0.6, 4), 1.0)
    once(T, "flight", 3.8, 0.17, 5.0, 4.0)


def city():
    T = S.Track(84, 16, ["m"])
    r = np.random.default_rng(4)
    CH = [[50, 57, 62, 66], [47, 54, 59, 62], [43, 55, 59, 62], [45, 57, 61, 64]]
    for bar in range(16):
        ch = CH[bar % 4]
        arp(T, "m", bar, [c + 12 for c in ch], kalimba, 0.62, 0.5, 12, 0.3, (0, 2, 1, 3, 2, 1, 3, 1) if bar % 2 == 0 else (0, 1, 3, 2, 1, 3, 2, 3))
        T.put("m", bar * 4, pluck(ch[0], 0.8, 3.0), 0.3)
        T.put("m", bar * 4 + 2.5, pluck(ch[1], 0.5, 2.4), 0.3)
        T.put("m", bar * 4, pad(ch, 2.6, 0.32, 1400, 0.7, 0.9), 0.4)
        for b in (0, 1.5, 2.5):
            T.put("m", bar * 4 + b, drum(0.5 if b == 0 else 0.28, 1.0 if b != 2.5 else 1.35, 0.15), 0.25)
        for b in np.arange(0, 4, 0.5):
            T.put("m", bar * 4 + b, shaker(0.5 if b % 1 else 0.3), 0.1)
    # scraps of the tune, passed about
    say = [(8, 0, kalimba, 0.9, 0), (10, 1, None, 0.5, 0), (12, 2, None, 0.5, 0), (14, 3, kalimba, 0.9, 0), (4, 0, None, 0.4, -12), (6, 3, None, 0.4, -12)]
    for bar, k, inst, v, o in say:
        for i, m in enumerate(TUNE[k]):
            if inst is None:
                T.put("m", bar * 4 + i, whistle(m + o, 0.62, v, breath=0.2, p=-0.3), 0.8)
            else:
                T.put("m", bar * 4 + i, inst(m, v, p=0.3), 0.6)
    T.put("m", 32, S.choir([62, 66, 69], 5.0, 0.20, 1.5, 2.0, "oh"), 1.0)
    T.put("m", 48, S.choir([59, 62, 67], 5.0, 0.20, 1.5, 2.0, "oh"), 1.0)
    loop(T, "city", 2.8, 0.12)


def well():
    T = S.Track(66, 8, ["m"])
    for j, ch in enumerate(([38, 50, 57, 62], [38, 50, 57, 64], [38, 50, 55, 62], [38, 50, 57, 62])):
        T.put("m", j * 8, pad(ch, 7.0, 0.7, 1100, 2.0, 2.5), 0.5)
        T.put("m", j * 8, S.sub(26, 6.8, 0.9), 0)
        T.put("m", j * 8 + 2, S.choir([ch[2] + 12], 4.0, 0.16, 1.8, 2.2, "oh"), 1.0)
    for b, m in [(6, 93), (14.5, 90), (22, 86), (29.5, 93)]:
        T.put("m", b, glass(m, 0.22, 4), 1.4)
    for b in range(0, 32, 4):
        T.put("m", b, S.taiko(0.14, 0.7, 1.4), 0.4)
    loop(T, "well", 4.0, 0.09)


def answers():
    for k in range(4):
        T = S.Track(96, 2, ["m"])
        v = 0.7 + 0.12 * k
        for i, m in enumerate(TUNE[k]):
            c = CHORDS[k][0 if i < 2 else 1]
            T.put("m", i, S.choir([m, m - 12], 0.75 if i < 3 else 2.4, v, 0.08, 0.8, "oh" if k < 2 else "ah"), 0.8)
            T.put("m", i, glass(m + 12, 0.5, 3), 0.8)
            T.put("m", i, S.choir([n + 12 for n in c[1:3]], 0.75 if i < 3 else 2.4, v * 0.55, 0.1, 0.8, "oh"), 0.8)
            if k >= 1:
                T.put("m", i, pluck(c[0], 0.8, 2.4), 0.3)
        if k >= 2:
            T.put("m", 0, S.taiko(0.4, 0.8), 0.5)
            T.put("m", 2, S.taiko(0.3, 0.8), 0.5)
        if k == 3:
            T.put("m", 0, S.riser(2.4, 0.5), 0.4)
        once(T, "answer%d" % (k + 1), 3.4, 0.10 + 0.012 * k, 2.6, 2.0)


def samples():
    T = S.Track(60, 1, ["m"])
    T.put("m", 0, whistle(74, 0.75, 1.0, breath=0.06), 0.5)
    T.put("m", 0, glass(86, 0.35, 2.5), 0.4)
    once(T, "note", 2.6, 0.09, 0.0, 1.0)
    T = S.Track(60, 1, ["m"])
    T.put("m", 0, S.bell(62, 0.35, 4.0) + 0, 0.4)
    T.put("m", 0, glass(74, 1.0, 4.0), 0.5)
    once(T, "chime", 2.6, 0.08, 0.5, 1.5)


BELLS = [50, 57, 59, 62, 64, 66, 69]      # D major, so they ring true over any bar of `city`


def bells():
    for i, m in enumerate(BELLS):
        T = S.Track(60, 1, ["m"])
        ring = 5.2 - i * 0.35
        T.put("m", 0, S.bell(m, 0.55, ring), 0.35)
        T.put("m", 0, glass(m + 12, 1.1, ring), 0.45)
        T.put("m", 0, glass(m, 0.9, ring), 0.3)
        once(T, "bell%d" % i, 2.8, 0.15 - 0.006 * i, 2.6, 2.2)


def song():
    """24 bars at 66: 0 solo, 4 the city joins, 8 everything, 16 down through
    the rock, 20 asleep."""
    T = S.Track(66, 24, ["m"])
    beat = T.beat
    for bar in range(24):
        k = bar % 4
        ch = CHORDS[k]
        if bar < 4:
            tune_bar(T, "m", bar, k, lambda m, l, v: whistle(m, l * beat * 0.82, v, breath=0.07), 0.85, 0, 0.8)
            tune_bar(T, "m", bar, k, lambda m, l, v: glass(m, v, 3), 0.35, 0, 0.8)
            for h in (0, 1):
                T.put("m", bar * 4 + h * 2, pad(ch[h], 1.9, 0.30 + 0.06 * bar, 1300, 0.6, 1.0), 0.5)
        elif bar < 8:
            tune_bar(T, "m", bar, k, lambda m, l, v: whistle(m, l * beat * 0.82, v, breath=0.07), 0.7, 0, 0.7)
            tune_bar(T, "m", bar, k, lambda m, l, v: S.choir([m, m - 12], l * beat * 0.92, v, 0.1, 0.5, "oh"), 0.65, 0, 0.8)
            for h in (0, 1):
                T.put("m", bar * 4 + h * 2, pad(ch[h], 1.8, 0.7, 2200, 0.3, 0.8), 0.45)
                T.put("m", bar * 4 + h * 2, S.sub(BASS[k][h], 1.7, 1.0), 0)
                arp(T, "m", bar, ch[h], pluck, 0.65, 0.5, 12, beats=2, start=h * 2)
            T.put("m", bar * 4, S.taiko(0.3 + 0.06 * k, 0.9), 0.4)
            T.put("m", bar * 4 + 2, S.taiko(0.2 + 0.06 * k, 0.9), 0.4)
        elif bar < 16:
            big = 1.0 if bar < 12 else 1.12
            tune_bar(T, "m", bar, k, lambda m, l, v: S.choir([m, m + 12, m - 12], l * beat * 0.96, v, 0.06, 0.5, "ah"), 1.05 * big, 0, 0.75)
            tune_bar(T, "m", bar, k, lambda m, l, v: S.strings_long([m, m + 12], l * beat * 0.96, v, 5200, 0.05, 0.4), 0.9 * big, 0, 0.45)
            tune_bar(T, "m", bar, k, lambda m, l, v: glass(m + 12, v, 3), 0.7, 0, 0.7)
            for h in (0, 1):
                T.put("m", bar * 4 + h * 2, S.choir([c + 12 for c in ch[h]], 1.75, 0.8 * big, 0.1, 0.8, "ah"), 0.8)
                T.put("m", bar * 4 + h * 2, S.brass(ch[h][:3], 1.7, 0.48 * big, 0.08, 0.5, 700, 2000), 0.4)
                T.put("m", bar * 4 + h * 2, S.sub(BASS[k][h], 1.7, 1.5), 0)
                arp(T, "m", bar, ch[h], pluck, 0.7, 0.25, 24, beats=2, start=h * 2)
            if bar >= 12:    # a descant over the top
                for i, m in enumerate([[86, 88, 90, 93], [95, 93, 90, 88], [90, 93, 95, 98], [93, 90, 88, 86]][k]):
                    T.put("m", bar * 4 + i, S.choir([m], beat * 0.95, 0.5, 0.08, 0.6, "ah"), 1.0)
                    T.put("m", bar * 4 + i, whistle(m, beat * 0.85, 0.35, breath=0.04), 0.9)
            for b, tv in ((0, 0.9), (1.5, 0.3), (2, 0.65), (3, 0.35), (3.5, 0.4)):
                T.put("m", bar * 4 + b, S.taiko(tv * big, 0.85, 1.2), 0.4)
        elif bar < 20:
            # under the ground: the tune an octave and two down, the rock's own voice
            f = 1.0 - (bar - 16) * 0.12
            tune_bar(T, "m", bar, k, lambda m, l, v: S.choir([m - 24, m - 12], l * beat * 0.98, v, 0.14, 0.9, "oh"), 1.0 * f, 0, 0.9)
            tune_bar(T, "m", bar, k, lambda m, l, v: pluck(m - 12, v, 3.0), 0.7 * f, 0, 0.6)
            for h in (0, 1):
                T.put("m", bar * 4 + h * 2, pad([c - 12 for c in ch[h][1:]], 1.9, 0.6 * f, 800, 0.4, 1.2), 0.5)
                T.put("m", bar * 4 + h * 2, S.sub(BASS[k][h] - (0 if BASS[k][h] < 40 else 12), 1.8, 1.2 * f), 0)
            T.put("m", bar * 4, S.taiko(0.5 * f, 0.6, 1.6), 0.7)
        else:
            # a lullaby on one glass bell; the last bar waits before its last note
            for i, m in enumerate(TUNE[k]):
                late = 0.0 if bar < 23 else [0, 0.15, 0.5, 1.2][i]
                T.put("m", bar * 4 + i + late, glass(m, 0.75 - (bar - 20) * 0.10, 4.5), 1.0)
            T.put("m", bar * 4, pad([ch[0][0], ch[0][1], ch[0][2]], 3.0, 0.22, 700, 1.0, 1.6), 0.6)
    T.put("m", 30, S.riser(1.8, 1.1), 0.4)
    T.put("m", 32, S.crash(1.7), 0.6)
    T.put("m", 32, S.boom(1.3), 0.3)
    T.put("m", 32, S.gong(0.8, 8), 0.4)
    T.put("m", 48, S.crash(1.3), 0.7)
    T.put("m", 64, S.boom(1.5), 0.5)
    T.put("m", 64, S.gong(0.5, 8), 0.6)
    once(T, "song", 4.0, 0.16, 6.0, 4.0)


def orbit():
    T = S.Track(60, 11, ["m"])
    T.put("m", 0, pad([50, 57, 62, 69], 11.0, 0.6, 1800, 2.0, 3.0), 0.7)
    T.put("m", 12, pad([47, 54, 62, 66], 7.5, 0.6, 1800, 1.0, 2.0), 0.7)
    T.put("m", 0, S.choir([74, 81], 9.0, 0.22, 3.0, 3.0, "oh"), 1.2)
    for i, m in enumerate(sum(TUNE[:2], [])):
        T.put("m", 4 + i * 2, glass(m + 12, 0.5, 5.0), 1.2)
        T.put("m", 4 + i * 2, S.strings_long([m], 1.8, 0.35, 4200, 0.4, 0.8), 0.9)
    # the company (its relay drifts in at 20): the warm chords stop, a cold one
    # comes up from under them, D with the half-step and the tritone in it; the
    # old half-step climbs in the brass over a slow pulse and a machine's tick
    T.put("m", 19.2, S.boom(0.55), 0.6)
    T.put("m", 19.5, pad([38, 39, 45], 17.0, 0.75, 620, 2.5, 4.0), 0.6)
    T.put("m", 23, pad([50, 56, 63], 15.0, 0.42, 1100, 4.0, 4.0), 0.9)
    T.put("m", 21, S.choir([62, 63], 17.0, 0.16, 5.0, 4.0, "oh"), 1.3)
    for b in np.arange(20, 42, 2.0):
        T.put("m", b, S.sub(26, 1.1, 0.95), 0)
        T.put("m", b + 0.4, S.sub(26, 0.5, 0.55), 0)
    for b in np.arange(22, 42, 1.0):
        T.put("m", b, S.tick(0.5, 0.4), 0.3)
    for b, m, d in ((24, 38, 1.8), (26, 39, 1.8), (28, 38, 1.8), (30, 44, 3.0), (34, 39, 1.6), (36, 38, 3.0), (40, 39, 3.0)):
        T.put("m", b, S.brass([m, m + 12], d, 0.58, 0.25, 0.8, 350, 900), 0.7)
    T.put("m", 35, S.boom(0.7), 0.5)
    once(T, "orbit", 4.4, 0.12, 4.0, 4.0)


def home():
    T = S.Track(72, 18, ["m"])
    beat = T.beat
    for bar in range(16):
        k = bar % 4
        ch = CHORDS[k]
        v = 0.55 if bar < 4 else 0.7 if bar < 12 else 0.5
        for h in (0, 1):
            arp(T, "m", bar, ch[h], pluck, v, 0.5, 12, 0.5, beats=2, start=h * 2)
            T.put("m", bar * 4 + h * 2, pluck(BASS[k][h] + 12, v, 3.0), 0.4)
            if bar >= 4:
                T.put("m", bar * 4 + h * 2, pad(ch[h], 1.8, 0.45 if bar < 12 else 0.3, 2000, 0.4, 0.8), 0.5)
        if 2 <= bar < 6 or 12 <= bar < 16:
            tune_bar(T, "m", bar, (bar - 2) % 4 if bar < 6 else k, lambda m, l, vv: kalimba(m, vv), 0.0, 0)
        if 4 <= bar < 8:
            tune_bar(T, "m", bar, k, lambda m, l, vv: whistle(m, l * beat * 0.84, vv, breath=0.08), 0.6, 0, 0.8)
        if 8 <= bar < 12:
            tune_bar(T, "m", bar, k, lambda m, l, vv: S.strings_long([m, m - 12], l * beat * 0.95, vv, 3600, 0.1, 0.5), 0.75, 0, 0.6)
            tune_bar(T, "m", bar, k, lambda m, l, vv: S.choir([m], l * beat * 0.95, vv, 0.1, 0.6, "oh"), 0.35, 0, 0.9)
        if 12 <= bar < 15:
            tune_bar(T, "m", bar, k, lambda m, l, vv: glass(m, vv, 4), 0.6, 0, 0.9)
    # the last line slows, and the last two notes wait for each other
    for b, m in ((60, 81), (61, 78), (62.4, 76), (64.6, 74)):
        T.put("m", b, glass(m, 0.65, 5), 1.0)
        T.put("m", b, whistle(m, 0.9 if m != 74 else 3.0, 0.45, breath=0.1), 0.9)
    T.put("m", 64.6, pad([38, 50, 57, 62, 66], 5.0, 0.6, 1800, 0.5, 3.0), 0.7)
    once(T, "home", 3.6, 0.13, 4.0, 3.5)


CUES = {"call": call, "flight": flight, "city": city, "well": well, "answers": answers, "samples": samples, "bells": bells, "song": song, "orbit": orbit, "home": home}

if __name__ == "__main__":
    for c in sys.argv[1:] or list(CUES):
        S._rng = np.random.default_rng(sum(ord(x) * (i + 1) for i, x in enumerate(c)))
        CUES[c]()
