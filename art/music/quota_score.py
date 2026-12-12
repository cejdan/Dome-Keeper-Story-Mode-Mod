"""The music of the Fill Quota ending (#482), on synth.py's and pact_score.py's
instruments.

Halcyon Minerals has a jingle, four notes up a C major chord:

    C  E  G  C'        (an advert's ding-ding-ding-DING)

It plays bright when the memo comes and the hauler arrives, as a music box
gone thin when they leave the keeper, sour (C Eb Gb C') in the hold, as
lounge music in the boardroom and as a game show at the dial. The manager's
coda plays it bright again, the next keeper's welcome. When the company
closes the jingle runs down like a tape and a warm, human tune takes over.

Cues (music/quota_*.ogg):
  memo    once   the memo at night over the dome
  arrive  once   the hauler comes down (data/quota.gd DESCEND_S)
  left    once   KEEPER RETRIEVAL: NOT IN BUDGET
  lift    loop   clinging to the crate, up the beam into the bay
  plink   note   one glass note, D5, pitched by the game (gems up the beam)
  hold    loop   the furnace and the belts
  pods    loop   the sleepers' hall
  wall    once   up the memorial wall
  reclaim loop   the reclamation deck: the pump, the hooks, the vat
  board   loop   the boardroom: lounge music in a tomb
  dial    loop   setting the next quota
  coda    once   the next keeper goes down
  closed  once   the company closes; the sleepers wake
Run from the Dome Keeper folder: ../tools/art-venv/Scripts/python.exe art/music/quota_score.py [cue ...]
"""
import os
import sys
import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import synth as S  # noqa: E402
import pact_score as P  # noqa: E402
from score import write_ogg  # noqa: E402

SR = S.SR
OUT = "mods-unpacked/flantor-StoryMode/music/"

JINGLE = [72, 76, 79, 84]
SOUR = [72, 75, 78, 84]
MAJOR = [[48, 55, 60, 64], [45, 52, 57, 60], [41, 48, 53, 57], [43, 50, 55, 59]]          # C Am F G
MINOR = [[48, 55, 60, 63], [44, 51, 56, 60], [41, 48, 53, 56], [43, 50, 55, 59]]          # Cm Ab Fm G
LOUNGE = [[48, 52, 55, 59, 62], [45, 52, 55, 60, 64], [50, 53, 57, 60, 64], [43, 53, 55, 59, 62]]  # Cmaj9 Am7 Dm9 G13


def save(name, x):
    write_ogg(os.path.join(OUT, "quota_%s.ogg" % name), x)
    print("quota_%s %.2fs rms %.3f peak %.3f" % (name, x.shape[0] / SR, np.sqrt((x ** 2).mean()), np.abs(x).max()))


def loop(track, name, room=3.0, rms=0.12):
    l = track.render(room)
    l, _ = S.master(l, target_rms=rms)
    save(name, sum(l.values()))


def once(track, name, room=3.0, rms=0.15, tail=5.0, fade=0.0):
    mix = sum(track.dry[k] + S.reverb(track.wet[k], room) for k in track.dry)
    n = min(mix.shape[0], track.length + int(tail * SR))
    x = S.hp(mix[:n].T, 28).T
    body = x[: track.length]
    g = rms / max(1e-9, np.sqrt((body ** 2).mean()))
    x = np.tanh(x * g / 0.93) * 0.93
    f = int(max(0.6, fade) * SR)
    x[-f:] *= (np.linspace(1, 0, f) ** 1.5)[:, None]
    save(name, x)


# ---- instruments ---------------------------------------------------------

def glock(midi, vel=1.0, ring=1.6, p=0.0):
    """The jingle's glockenspiel: bright, a little cheap."""
    n = int(ring * SR)
    t = np.arange(n) / SR
    f = S.hz(midi)
    x = np.sin(2 * np.pi * f * t) * np.exp(-t / (ring * 0.35))
    x += 0.5 * np.sin(2 * np.pi * f * 2.76 * t) * np.exp(-t / (ring * 0.12))
    x += 0.25 * np.sin(2 * np.pi * f * 5.4 * t) * np.exp(-t / 0.05)
    x += S.bp(S._rng.standard_normal(n), 3000, 9000) * np.exp(-t / 0.004) * 0.3
    return S.pan2(x * vel * 0.16, p)


def musicbox(midi, vel=1.0, p=0.0, detune=0.0):
    """A music box running down: thin, a little out of tune."""
    n = int(2.4 * SR)
    t = np.arange(n) / SR
    f = S.hz(midi + detune)
    x = np.sin(2 * np.pi * f * t) * np.exp(-t / 0.9)
    x += 0.3 * np.sin(2 * np.pi * f * 4.02 * t) * np.exp(-t / 0.2)
    x += 0.12 * np.sin(2 * np.pi * f * 7.1 * t) * np.exp(-t / 0.06)
    x += S.bp(S._rng.standard_normal(n), 2500, 7000) * np.exp(-t / 0.003) * 0.15
    return S.pan2(x * vel * 0.13, p)


def organ(midis, dur, vel=1.0, wow=0.0, p=0.0):
    """A cheap combo organ with a slow wobble (an old tape, a tired speaker)."""
    n = int((dur + 0.2) * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for m in midis:
        f = S.hz(m) * (1 + wow * 0.006 * np.sin(2 * np.pi * 0.7 * t + m))
        ph = 2 * np.pi * np.cumsum(f) / SR
        x += np.sin(ph) + 0.45 * np.sin(2 * ph) + 0.2 * np.sin(3 * ph) + 0.1 * np.sin(4 * ph)
    x *= (1 + 0.25 * np.sin(2 * np.pi * 5.6 * t))
    e = S.env(n, 0.02, 0.1, 0.8, 0.12, hold=dur)
    return S.pan2(S.lp(x * e, 2400) * vel * 0.05, p)


def rhodes(midi, vel=1.0, ring=2.0, p=0.0):
    n = int(ring * SR)
    t = np.arange(n) / SR
    f = S.hz(midi)
    x = np.sin(2 * np.pi * f * t + 0.6 * np.sin(2 * np.pi * f * t) * np.exp(-t / 0.3)) * np.exp(-t / (ring * 0.45))
    x += 0.1 * np.sin(2 * np.pi * f * 7 * t) * np.exp(-t / 0.02)
    return S.pan2(x * vel * 0.12, p)


def brush(vel=1.0, p=0.2):
    n = int(0.25 * SR)
    t = np.arange(n) / SR
    x = S.bp(S._rng.standard_normal(n), 2000, 7000) * np.clip(t / 0.03, 0, 1) * np.exp(-t / 0.08)
    return S.pan2(x * vel * 0.06, p)


def furnace(dur, vel=1.0):
    """The furnace's roar: low noise breathing."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    x = S.lp(S._rng.standard_normal(n), 220, 2) * (0.7 + 0.3 * np.sin(2 * np.pi * 0.23 * t))
    x += S.bp(S._rng.standard_normal(n), 400, 1200) * 0.15 * (0.5 + 0.5 * np.sin(2 * np.pi * 0.11 * t + 1))
    e = np.clip(t / 1.5, 0, 1) * np.clip((dur - t) / 1.5, 0, 1)
    return S.pan2(x * e * vel * 0.6, 0.0)


def clank(vel=1.0, pitch=1.0, p=0.0):
    """Metal on metal far off in the hold."""
    n = int(1.6 * SR)
    t = np.arange(n) / SR
    x = np.zeros(n)
    for r, g in ((1.0, 1.0), (2.37, 0.6), (3.91, 0.4), (5.6, 0.25)):
        x += g * np.sin(2 * np.pi * 310 * pitch * r * t) * np.exp(-t / (0.5 / r))
    x += S.bp(S._rng.standard_normal(n), 1500, 6000) * np.exp(-t / 0.01) * 0.4
    return S.pan2(x * vel * 0.12, p)


def tape_stop(x, secs):
    """Slows the end of `x` down to nothing over `secs`, like a tape stopping."""
    n = x.shape[0]
    m = int(secs * SR)
    rate = np.ones(n)
    rate[n - m:] = np.linspace(1.0, 0.0, m) ** 1.3
    pos = np.cumsum(rate)
    pos = pos[pos < n - 1]
    out = np.stack([np.interp(pos, np.arange(n), x[:, c]) for c in range(2)], 1)
    return out


def jingle(T, beat, notes=JINGLE, inst=glock, vel=0.9, step=0.5, send=0.4, last=1.6):
    for i, m in enumerate(notes):
        T.put("m", beat + i * step, inst(m, vel * (1.15 if i == 3 else 1.0), ring=last if i == 3 else 1.2) if inst is glock else inst(m, vel), send)


# ---- the cues ------------------------------------------------------------

def memo():
    T = S.Track(120, 5, ["m"])
    jingle(T, 0)
    T.put("m", 1.5, S.brass([60, 64, 67], 1.2, 0.55, 0.03, 0.4, 900, 3000), 0.4)
    T.put("m", 1.5, S.sub(36, 1.0, 0.7), 0)
    for bar in range(1, 5):
        ch = MAJOR[bar - 1]
        P.arp(T, "m", bar, ch, P.pluck, 0.55, 0.5, 12, 0.3)
        T.put("m", bar * 4, P.pad(ch, 3.8, 0.35, 2600, 0.1, 0.6), 0.3)
        T.put("m", bar * 4, S.sub(ch[0] - 12, 1.6, 0.6), 0)
        for b in range(4):
            T.put("m", bar * 4 + b + 0.5, P.shaker(0.6), 0.1)
    jingle(T, 16, vel=0.8)
    T.put("m", 17.5, S.brass([60, 64, 67, 72], 2.0, 0.6, 0.03, 0.8, 900, 3200), 0.5)
    once(T, "memo", 2.4, 0.14, 3.0, 2.5)


def arrive():
    # the jingle as a fanfare, slowed to the hauler's size, over a low pedal
    T = S.Track(72, 5, ["m"])
    T.put("m", 0, S.riser(4.0, 0.6), 0.3)
    T.put("m", 0, S.sub(24, 18.0, 1.0), 0)
    T.put("m", 0, P.pad([36, 43, 48], 18.0, 0.7, 700, 2.0, 3.0), 0.5)
    for i, m in enumerate(JINGLE):
        b = 4 + i * 2
        T.put("m", b, S.brass([m - 24, m - 12], 1.8 if i < 3 else 6.0, 0.8, 0.05, 0.6, 600, 1800), 0.6)
        T.put("m", b, S.taiko(0.9, 0.8), 0.4)
        T.put("m", b, S.choir([m - 12], 1.8 if i < 3 else 6.0, 0.25, 0.2, 1.0, "ah"), 0.8)
    T.put("m", 10, S.boom(1.1), 0.5)
    T.put("m", 10, S.crash(0.8), 0.6)
    for b in range(10, 20):
        T.put("m", b, S.tick(0.35, 0.3), 0.2)
    # and under the last note, the minor third creeps in
    T.put("m", 13, P.pad([39, 51], 6.0, 0.35, 900, 3.0, 2.5), 0.6)
    once(T, "arrive", 3.4, 0.16, 5.0, 3.0)


def left():
    T = S.Track(60, 4, ["m"])
    T.put("m", 0, P.pad([36, 43], 14.0, 0.45, 500, 1.5, 4.0), 0.5)
    for i, (b, m, d) in enumerate(((1, 72, 0.0), (2, 76, -0.15), (3, 79, -0.3), (5, 84, -0.55), (8, 72, -0.6), (9.2, 75, -0.8), (10.6, 78, -1.0))):
        T.put("m", b, musicbox(m, 0.8 - i * 0.07, detune=d), 1.0)
    T.put("m", 12, musicbox(84, 0.3, detune=-1.4), 1.2)
    once(T, "left", 4.0, 0.10, 6.0, 4.0)


def lift():
    T = S.Track(90, 8, ["m"])
    for bar in range(8):
        ch = MINOR[bar % 4] if bar < 4 else MINOR[(bar + 1) % 4]
        T.put("m", bar * 4, S.tremolo([ch[0], ch[1] + 12], 3.9, 0.35 + bar * 0.04, 12.0), 0.4)
        T.put("m", bar * 4, S.sub(ch[0] - 12, 3.0, 0.7), 0)
        for b in range(8):
            T.put("m", bar * 4 + b * 0.5, S.tick(0.35 if b % 2 else 0.55, 0.35), 0.15)
        T.put("m", bar * 4, S.tom(0.5, 0.8), 0.3)
        T.put("m", bar * 4 + 2.5, S.tom(0.35, 0.9), 0.3)
    for k, b in enumerate((8, 16, 24)):
        notes = SOUR if k == 1 else JINGLE
        for i, m in enumerate(notes):
            T.put("m", b + i, S.strings_stacc(m - 12, 0.6, 0.3), 0.6)
    loop(T, "lift", 2.6, 0.11)


def plink():
    T = S.Track(60, 1, ["m"])
    T.put("m", 0, glock(74, 0.9, 1.2), 0.5)
    once(T, "plink", 2.0, 0.08, 0.0, 1.0)


def hold():
    T = S.Track(60, 8, ["m"])
    T.put("m", 0, furnace(32.0, 1.0), 0.2)
    T.put("m", 0, P.pad([36, 43], 32.0, 0.55, 500, 3.0, 3.0), 0.4)
    for bar in range(8):
        ch = MINOR[bar % 4]
        for b in range(4):
            T.put("m", bar * 4 + b, S.sub(24, 0.5, 0.9 if b % 2 == 0 else 0.5), 0)
            T.put("m", bar * 4 + b + 0.5, S.tick(0.25, -0.3), 0.2)
        T.put("m", bar * 4 + 1.75, clank(0.6, 0.9 + 0.1 * (bar % 3), -0.6 + 0.4 * (bar % 4)), 0.8)
        if bar % 2 == 1:
            T.put("m", bar * 4, P.pad([ch[1], ch[3]], 3.8, 0.25, 900, 1.5, 1.5), 0.6)
    for b, notes in ((8, SOUR), (24, SOUR)):
        for i, m in enumerate(notes):
            T.put("m", b + i * 1.5, S.brass([m - 24], 1.4, 0.4, 0.2, 0.8, 400, 900), 0.6)
    loop(T, "hold", 3.4, 0.10)


def pods():
    T = S.Track(54, 8, ["m"])
    for bar in range(0, 8, 2):
        ch = MINOR[(bar // 2) % 4]
        T.put("m", bar * 4, P.pad([c + 12 for c in ch], 8.0, 0.5, 1400, 2.5, 3.0), 0.7)
        T.put("m", bar * 4, S.choir([ch[2] + 12, ch[3] + 12], 8.0, 0.22, 2.5, 3.0, "oh"), 1.2)
        T.put("m", bar * 4, S.sub(ch[0] - 12, 7.0, 0.6), 0)
    # the jingle as a lullaby: slow, glass, the sour third
    for k, b in enumerate((2, 18)):
        for i, m in enumerate(JINGLE if k == 0 else SOUR):
            T.put("m", b + i * 2, P.glass(m, 0.5, 5.5), 1.2)
    for b in range(0, 32, 2):
        T.put("m", b + 1, P.glass(96 + (b % 6), 0.08, 2.0, 0.6), 1.3)
    loop(T, "pods", 5.0, 0.09)


def wall():
    # up the wall: the choir climbs with the camera; at the top, the bells
    T = S.Track(60, 7, ["m"])
    T.put("m", 0, S.sub(24, 26.0, 0.8), 0)
    T.put("m", 0, P.pad([36, 43, 48], 26.0, 0.5, 600, 2.0, 4.0), 0.5)
    for i, ch in enumerate(([48, 55, 63], [51, 58, 63, 67], [53, 60, 65, 68], [55, 62, 67, 71])):
        T.put("m", i * 2, S.choir([c + 12 for c in ch], 2.4 if i < 3 else 6.0, 0.25 + i * 0.07, 0.6, 1.4, "ah"), 1.2)
        T.put("m", i * 2, P.pad([c + 12 for c in ch], 2.4 if i < 3 else 6.0, 0.35, 1600, 0.6, 1.2), 0.8)
    T.put("m", 7.5, S.bell(48, 0.8, 9.0), 1.0)
    T.put("m", 7.5, S.gong(0.4, 8.0), 0.9)
    for i, m in enumerate(SOUR):
        T.put("m", 10 + i * 1.5, S.bell(m - 12, 0.45, 6.0), 1.0)
    T.put("m", 17, S.choir([60, 63, 67], 8.0, 0.25, 2.0, 4.0, "oh"), 1.2)
    once(T, "wall", 5.0, 0.12, 8.0, 5.0)


def squelch(vel=1.0, pitch=1.0, p=0.0):
    """Something wet going under: a falling pitch in low, thick noise."""
    n = int(0.7 * SR)
    t = np.arange(n) / SR
    f = 140 * pitch * np.exp(-t * 5.0) + 40
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) * np.exp(-t / 0.18)
    x += S.lp(S._rng.standard_normal(n), 500, 2) * np.exp(-t / 0.09) * 0.8
    x += S.bp(S._rng.standard_normal(n), 900, 2500) * np.exp(-t / 0.03) * 0.3 * (t > 0.04)
    return S.pan2(np.tanh(x * 1.6) * vel * 0.22, p)


def pump(vel=1.0):
    """The vat's pump: a heavy stroke and its hiss."""
    n = int(1.2 * SR)
    t = np.arange(n) / SR
    x = np.sin(2 * np.pi * (48 + 30 * np.exp(-t * 18)) * t) * np.exp(-t / 0.22)
    x += S.hp(S._rng.standard_normal(n), 3000) * np.clip((t - 0.25) / 0.05, 0, 1) * np.exp(-np.clip(t - 0.25, 0, None) / 0.25) * 0.18
    return S.pan2(x * vel * 0.5, 0.0)


def reclaim():
    # the works: the pump's stroke, the line's clank, something going under,
    # the lounge organ gone sour, the jingle slowed on a music box, and a low
    # choir that never settles
    T = S.Track(60, 8, ["m"])
    T.put("m", 0, S.sub(26, 32.0, 0.6), 0)
    T.put("m", 0, P.pad([38, 39], 32.0, 0.35, 420, 3.0, 3.0), 0.4)
    for bar in range(8):
        for b in (0, 2):
            T.put("m", bar * 4 + b, pump(0.9 if b == 0 else 0.65), 0.15)
        T.put("m", bar * 4 + 1.5, clank(0.35, 0.7 + 0.05 * (bar % 4), -0.5), 0.8)
        T.put("m", bar * 4 + 3.25, clank(0.25, 1.3, 0.5), 0.8)
        for k in range(8):
            T.put("m", bar * 4 + k * 0.5 + 0.25, S.tick(0.12 if k % 2 else 0.2, 0.4), 0.1)
        if bar % 2 == 1:
            T.put("m", bar * 4 + 2.6, squelch(0.8, 0.9 + 0.1 * (bar % 3), -0.2), 0.5)
        ch = MINOR[bar % 4]
        T.put("m", bar * 4, organ([ch[0], ch[1] + 1, ch[2]], 3.8, 0.55, wow=3.0, p=-0.2), 0.7)
    for k, b in enumerate((4, 20)):
        for i, m in enumerate(SOUR):
            T.put("m", b + i * 1.75, musicbox(m - 12, 0.7, 0.3, detune=-0.35 - 0.1 * i), 1.0)
    T.put("m", 8, S.choir([50, 51, 57], 8.0, 0.18, 3.0, 3.0, "oh"), 1.3)
    T.put("m", 24, S.choir([49, 50, 56], 8.0, 0.18, 3.0, 3.0, "oh"), 1.3)
    loop(T, "reclaim", 3.2, 0.11)


def board():
    # lounge music in a tomb: a tired organ, an electric piano, brushes
    T = S.Track(92, 8, ["m"])
    for bar in range(8):
        ch = LOUNGE[bar % 4]
        T.put("m", bar * 4, organ(ch[1:], 3.8, 0.7, wow=1.0), 0.3)
        T.put("m", bar * 4, rhodes(ch[0] - 12, 0.9, 1.8), 0.2)
        T.put("m", bar * 4 + 2.5, rhodes(ch[0] - 5, 0.6, 1.2), 0.2)
        for b in range(4):
            T.put("m", bar * 4 + b, brush(0.8 if b % 2 else 0.5), 0.15)
            T.put("m", bar * 4 + b + 0.66, brush(0.35, -0.2), 0.15)
    for k, b in enumerate((4, 20)):
        for i, m in enumerate(JINGLE):
            T.put("m", b + i * 0.75, rhodes(m, 0.8, 1.6, 0.2), 0.5)
        T.put("m", b + 3.5, rhodes(83 if k else 81, 0.6, 2.0, 0.2), 0.5)
    loop(T, "board", 2.2, 0.09)


def dial():
    # a game show: the clock ticks, the jingle asks again and again
    T = S.Track(112, 4, ["m"])
    for bar in range(4):
        ch = MAJOR[bar % 4]
        T.put("m", bar * 4, S.tremolo([ch[1], ch[2], ch[3]], 3.9, 0.4, 14.0), 0.3)
        T.put("m", bar * 4, S.sub(ch[0] - 12, 1.0, 0.7), 0)
        T.put("m", bar * 4 + 2, S.sub(ch[0] - 12, 1.0, 0.5), 0)
        for b in range(4):
            T.put("m", bar * 4 + b, S.tick(0.7 if b % 2 == 0 else 0.45, 0.0), 0.1)
        jingle(T, bar * 4, inst=glock, vel=0.45 + 0.08 * bar, step=0.25, last=1.0)
    loop(T, "dial", 1.6, 0.11)


def coda():
    # the next keeper's welcome: the memo's music, bright as ever, on and on
    T = S.Track(120, 9, ["m"])
    T.put("m", 0, P.pad([48, 55, 60, 64], 7.0, 0.3, 1800, 2.0, 2.0), 0.5)
    for i, m in enumerate(JINGLE):
        T.put("m", 2 + i * 1.0, P.glass(m, 0.6, 3.0), 1.0)
    for bar in range(2, 9):
        ch = MAJOR[bar % 4]
        P.arp(T, "m", bar, ch, P.pluck, 0.55, 0.5, 12, 0.3)
        T.put("m", bar * 4, P.pad(ch, 3.8, 0.35, 2600, 0.1, 0.6), 0.3)
        T.put("m", bar * 4, S.sub(ch[0] - 12, 1.6, 0.6), 0)
        for b in range(4):
            T.put("m", bar * 4 + b + 0.5, P.shaker(0.6), 0.1)
        if bar in (4, 6):
            jingle(T, bar * 4, vel=0.85)
            T.put("m", bar * 4 + 1.5, S.brass([60, 64, 67], 1.2, 0.5, 0.03, 0.4, 900, 3000), 0.4)
    jingle(T, 36, vel=0.9)
    T.put("m", 37.5, S.brass([60, 64, 67, 72], 2.5, 0.6, 0.03, 1.0, 900, 3200), 0.5)
    once(T, "coda", 2.4, 0.13, 4.0, 3.0)


def closed():
    # the jingle runs down with the lights; then, in the dark, a human tune
    J = S.Track(120, 2, ["m"])
    jingle(J, 0)
    jingle(J, 2, vel=0.8)
    for b in range(8):
        J.put("m", b, P.pluck(MAJOR[0][b % 4] + 12, 0.5), 0.3)
    run = sum(J.dry[k] + S.reverb(J.wet[k], 2.0) for k in J.dry)[: J.length + int(1.0 * SR)]
    run = tape_stop(run, 2.6)
    T = S.Track(66, 12, ["m"])
    n = min(run.shape[0], T.dry["m"].shape[0])
    T.dry["m"][:n] += run[:n] * 0.8
    T.put("m", 6, S.sub(36, 6.0, 0.5), 0)
    T.put("m", 8, P.pad([36, 43, 48], 10.0, 0.4, 600, 3.0, 3.0), 0.5)
    # the sleepers wake: the jingle's notes, slow, warm, and at last a home
    tune = [(12, 72, 2.0), (14, 76, 2.0), (16, 79, 3.0), (20, 77, 1.0), (21, 76, 1.0), (22, 74, 2.0), (24, 72, 6.0)]
    for b, m, l in tune:
        T.put("m", b, P.whistle(m, l * T.beat * 0.9, 0.5, breath=0.08), 0.8)
        T.put("m", b, S.strings_long([m - 12], l * T.beat * 0.95, 0.35, 3000, 0.3, 0.8), 0.7)
    for b, ch in ((12, [48, 55, 60, 64]), (16, [45, 52, 57, 60]), (20, [41, 48, 53, 57]), (22, [43, 50, 55, 59]), (24, [48, 55, 60, 64, 67])):
        T.put("m", b, P.pad(ch, 4.0 if b < 24 else 14.0, 0.5, 2200, 1.2, 3.0), 0.6)
        T.put("m", b, S.sub(ch[0] - 12, 3.5, 0.6), 0)
    for b in range(12, 40, 1):
        T.put("m", b, P.glass(84 + [0, 4, 7, 12][b % 4], 0.12 + 0.01 * (b - 12), 3.0, 0.5), 1.2)
    T.put("m", 24, S.choir([60, 67, 72], 12.0, 0.25, 3.0, 5.0, "oh"), 1.2)
    once(T, "closed", 4.0, 0.12, 8.0, 5.0)


CUES = {"memo": memo, "arrive": arrive, "left": left, "lift": lift, "plink": plink, "hold": hold, "pods": pods, "wall": wall, "reclaim": reclaim, "board": board, "dial": dial, "coda": coda, "closed": closed}

if __name__ == "__main__":
    for c in sys.argv[1:] or list(CUES):
        S._rng = np.random.default_rng(sum(ord(x) * (i + 1) for i, x in enumerate(c)))
        CUES[c]()
