"""Our own music for the Fill Quota ending (#482, v2 #486), on synth.py's
and pact_score.py's instruments. Most of the ending's music is the game's
own, played live through effects (quota/quota_music.gd): the company's sound
is vanilla's mining music. These cues sit under and between it, all in D, the
key of the title themes and of The Engineer:

  arrive  once   the hauler comes down: a pedal on D, its drive pulsing, the
                 company's half-step (D, Eb) in low brass, and glass bells
                 as the minerals go up the beam; under the title theme at
                 half speed (collect.gd), cut by the tape stop
  plink   note   one glass note, D5, pitched by the game (gems up the beam)
  laser   once   the laser's charge, timed to hit at Quota.CHARGE_S, the
                 blast, and the dome's embers: D with the half-step
  lift    once   up the beam under the crate into the hauler's bay: wonder
                 more than fear, a D major arpeggio climbing; the clang of
                 the dock at RISE_S
  dock    once   the hauler goes home to HS-01: a wide, soft D chord under
                 The Engineer heard faint from inside the satellite
  purge   once   the station's climax (#486 notes 2): the cleanup robot. 120
                 bpm, D minor, every hit on the scene's clock (data/quota.gd
                 PURGE_*): the field slams down, a ticking heartbeat and
                 spiccato under the panic, the robot's landing, its visor,
                 war drums on its steps and the company's half-step in the
                 horns, then the charge (a snare roll and the strings
                 climbing), half a second of nothing, the blast, and a bell
                 tolling over the smoke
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

D_UP = [50, 54, 57, 62, 64, 66, 69, 74, 76, 78, 81, 86]       # D major, add9, climbing
CHARGE_S = 2.6       # data/quota.gd: the laser fires this long after its cue starts
# data/quota.gd PURGE_*: the robot's timeline, seconds from the logs closing
P_LAND = 6.5
P_EYE = 8.0
P_WALK = 9.0
P_AIM = 15.0
P_CHARGE = 16.0
P_HUSH = 19.0
P_FIRE = 19.5
RISE_S = 10.5        # quota/scene_ascent.gd: the crate reaches the bay


def save(name, x):
    write_ogg(os.path.join(OUT, "quota_%s.ogg" % name), x)
    print("quota_%s %.2fs rms %.3f peak %.3f" % (name, x.shape[0] / SR, np.sqrt((x ** 2).mean()), np.abs(x).max()))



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










# ---- the cues ------------------------------------------------------------

def whine(dur, lo, hi, vel=1.0):
    """The laser's charge: a sine climbing from `lo` to `hi`, a beating
    second voice, grit growing."""
    n = int(dur * SR)
    t = np.arange(n) / SR
    u = t / dur
    f = S.hz(lo) * (S.hz(hi) / S.hz(lo)) ** (u ** 1.6)
    ph = 2 * np.pi * np.cumsum(f) / SR
    x = np.sin(ph) + 0.5 * np.sin(ph * 1.007) + 0.25 * u * np.sin(2 * ph)
    x += S.bp(S._rng.standard_normal(n), 1500, 6000) * u ** 3 * 0.5
    e = np.clip(t / 0.3, 0, 1) * (0.25 + 0.75 * u ** 2)
    return S.pan2(np.tanh(x * e * 1.2) * vel * 0.12, 0.0)


def arrive():
    T = S.Track(60, 9, ["m"])
    T.put("m", 0, S.riser(5.0, 0.5), 0.3)
    # the pedal and the hauler's drive
    T.put("m", 0, P.pad([38, 45, 50], 34.0, 0.6, 620, 3.0, 4.0), 0.5)
    for b in np.arange(1, 34, 2.0):
        T.put("m", b, S.sub(26, 1.2, 0.8 if b < 9 else 0.6), 0)
        T.put("m", b + 0.5, S.sub(26, 0.4, 0.45), 0)
    # the company: the half-step in the low brass
    for b, m, d in ((4, 38, 2.6), (7, 39, 1.8), (9, 38, 3.0), (13, 45, 2.0), (16, 39, 2.0), (19, 38, 3.5), (24, 39, 2.2), (27, 38, 5.0)):
        T.put("m", b, S.brass([m, m + 12], d, 0.55, 0.3, 0.9, 380, 1000), 0.7)
    # it sets down over the dome (DESCEND_S)
    T.put("m", 9, S.boom(1.0), 0.5)
    T.put("m", 9, S.taiko(0.8, 0.7), 0.5)
    T.put("m", 11, S.choir([62, 69], 20.0, 0.18, 4.0, 4.0, "oh"), 1.2)
    # the beam: the minerals going up in glass, climbing
    for i, b in enumerate(np.arange(11.5, 30, 0.75)):
        m = D_UP[i % len(D_UP)] + 12
        T.put("m", b, P.glass(m, 0.22 + 0.1 * min(1.0, i / 10), 3.0, 0.4 * ((i % 3) - 1)), 1.1)
    for b in range(12, 34):
        T.put("m", b, S.tick(0.3, 0.35), 0.2)
    once(T, "arrive", 3.6, 0.14, 5.0, 3.0)


def plink():
    T = S.Track(60, 1, ["m"])
    T.put("m", 0, glock(74, 0.9, 1.2), 0.5)
    once(T, "plink", 2.0, 0.08, 0.0, 1.0)


def laser():
    T = S.Track(60, 4, ["m"])
    T.put("m", 0, whine(CHARGE_S, 50, 86, 1.0), 0.2)
    T.put("m", 0, S.riser(CHARGE_S, 1.0), 0.3)
    T.put("m", 0, S.tremolo([50, 57, 62], CHARGE_S, 0.5, 16.0), 0.4)
    # it fires
    T.put("m", CHARGE_S, S.boom(1.4), 0.6)
    T.put("m", CHARGE_S, S.crash(1.0), 0.8)
    T.put("m", CHARGE_S, S.braam(38, 2.8, 1.0), 0.6)
    T.put("m", CHARGE_S, S.taiko(1.0, 0.6, 1.4), 0.6)
    T.put("m", CHARGE_S, S.sub(26, 4.0, 1.0), 0)
    # the embers: D with the half-step, a bell tolling
    T.put("m", CHARGE_S + 1.0, P.pad([38, 39, 45], 11.0, 0.6, 520, 2.0, 4.0), 0.6)
    T.put("m", CHARGE_S + 2.0, S.choir([50, 51], 9.0, 0.14, 3.0, 4.0, "oh"), 1.3)
    for b in (CHARGE_S + 3.0, CHARGE_S + 7.0, CHARGE_S + 11.0):
        T.put("m", b, S.bell(50, 0.35, 6.0), 1.0)
    once(T, "laser", 3.8, 0.15, 5.0, 4.0)


def lift():
    beat = 60.0 / 80.0
    T = S.Track(80, 9, ["m"])
    # the beam's hum, opening as it rises
    T.put("m", 0, P.pad([50, 57, 62], 13.0, 0.45, 900, 2.0, 2.0), 0.5)
    T.put("m", 6, P.pad([54, 62, 66, 69], 10.0, 0.4, 2400, 3.0, 3.0), 0.7)
    for b in np.arange(0, 14, 2.0):
        T.put("m", b, S.sub(38, 1.4, 0.6), 0)
    # the arpeggio climbing, a little higher each bar
    for i in range(28):
        m = D_UP[min(len(D_UP) - 1, i // 3 + (i % 3) * 2)]
        T.put("m", i * 0.5, P.pluck(m + 12, 0.35 + i * 0.012, 2.4, 0.3 * ((i % 2) * 2 - 1)), 0.6)
    T.put("m", 2, S.choir([74], 10.0, 0.14, 3.0, 2.0, "ah"), 1.2)
    # the bay: the hatch shuts under them
    dock = RISE_S / beat
    T.put("m", dock, S.taiko(0.7, 0.9), 0.5)
    T.put("m", dock, S.brass([50, 57, 62], 2.5, 0.5, 0.05, 1.2, 700, 2000), 0.6)
    for k, m in enumerate((78, 74, 69, 66)):
        T.put("m", dock + 2 + k * 1.5, P.glass(m, 0.3, 3.4), 1.0)
    T.put("m", dock + 1, P.pad([50, 57, 64, 66], 8.0, 0.35, 1400, 1.0, 3.0), 0.7)
    once(T, "lift", 3.4, 0.13, 4.0, 3.0)


def dock():
    T = S.Track(60, 4, ["m"])
    T.put("m", 0, P.pad([38, 50, 57, 64, 66], 13.0, 0.5, 1500, 3.0, 4.0), 0.8)
    T.put("m", 1, S.choir([69, 74], 11.0, 0.14, 4.0, 4.0, "oh"), 1.3)
    for b, m in ((2.0, 81), (4.5, 78), (7.0, 74), (9.5, 76)):
        T.put("m", b, P.glass(m, 0.28, 4.0, 0.3), 1.2)
    T.put("m", 8.4, S.sub(26, 2.0, 0.5), 0)
    once(T, "dock", 4.2, 0.09, 4.0, 4.0)


def purge():
    """In seconds: 120 bpm, so a beat is half a second (T.put takes beats)."""
    T = S.Track(120, 16, ["m"])

    def at(sec, snd, send=0.3):
        T.put("m", sec * 2.0, snd, send)

    # --- the field slams down: the lock ---------------------------------
    at(0.0, S.boom(1.0), 0.4)
    at(0.0, S.braam(38, 2.2, 0.9), 0.5)
    at(0.0, S.crash(0.8), 0.6)
    at(0.0, S.taiko(1.0, 0.8, 1.3), 0.5)
    at(0.0, S.sub(26, 2.0, 0.9), 0)
    # the panic: a heartbeat, a clock, the spiccato pacing the cage
    pace = [50, 50, 50, 51, 50, 50, 50, 48]
    for i, sec in enumerate(np.arange(0.5, 6.45, 0.125)):
        u = (sec - 0.5) / 6.0
        at(sec, S.strings_stacc(pace[i % 8], 0.35 + 0.5 * u, 0.1, 1400 + 1800 * u), 0.15)
    for sec in np.arange(1.0, 6.4, 1.0):
        at(sec, S.taiko(0.55, 0.85), 0.3)
        at(sec + 0.22, S.taiko(0.38, 0.95), 0.3)
    for sec in np.arange(0.5, 6.45, 0.25):
        at(sec, S.tick(0.5, 0.35 if int(sec * 4) % 2 else -0.35), 0.05)
    for sec, m in ((2.0, 38), (3.0, 39), (4.0, 38), (4.5, 39), (5.0, 38), (5.5, 39)):
        at(sec, S.brass([m, m + 12], 0.35, 0.7, 0.02, 0.2, 500, 1600), 0.4)
    at(3.0, S.tremolo([74, 75, 81], 3.4, 0.45), 0.4)
    at(3.1, S.riser(3.4, 0.9), 0.2)
    for k in range(8):
        at(5.5 + k * 0.125, S.tom(0.5 + 0.06 * k, 1.3 - 0.06 * k, -0.4 + 0.1 * k), 0.3)

    # --- it lands ---------------------------------------------------------
    at(P_LAND, S.boom(1.3), 0.5)
    at(P_LAND, S.braam(38, 2.6, 1.1), 0.6)
    at(P_LAND, S.braam(26, 2.6, 0.6), 0.4)
    at(P_LAND, S.gong(1.1, 8.0), 0.6)
    at(P_LAND, S.taiko(1.2, 0.6, 1.6), 0.5)
    at(P_LAND + 0.04, S.taiko(1.0, 0.7, 1.4), 0.5)
    at(P_LAND, S.crash(1.0), 0.6)
    at(P_LAND, S.sub(26, 2.4, 1.1), 0)
    at(P_LAND + 0.4, S.strings_long([38, 45], 2.0, 0.4, bright=600, attack=0.6), 0.5)
    # its eye opens
    at(P_EYE, S.anvil(1.0), 0.5)
    at(P_EYE, S.brass([38, 45, 50], 1.0, 0.8, 0.25, 0.3, 600, 2200), 0.5)
    at(P_EYE, S.choir([50, 57], 1.0, 0.5, 0.3, 0.4, "oh"), 0.6)
    for k in range(4):
        at(P_EYE + 0.5 + k * 0.125, S.snare(0.5 + 0.12 * k), 0.3)

    # --- it comes: a step every second -------------------------------------
    chords = [(P_WALK, 2.0, [50, 53, 57], 38), (P_WALK + 2, 2.0, [51, 55, 58], 39),
              (P_WALK + 4, 1.0, [50, 53, 58], 46), (P_WALK + 5, 1.0, [49, 52, 57], 45)]
    for sec0, dur, ch, root in chords:
        at(sec0, S.choir(ch, dur * 0.97, 0.7, 0.15, 0.4, "oh"), 0.45)
        at(sec0, S.strings_long(ch, dur * 0.97, 0.4, bright=2400, attack=0.1), 0.4)
        at(sec0, S.reese(root, dur * 0.95, 0.8), 0.1)
        for sec in np.arange(sec0, sec0 + dur - 0.01, 0.125):
            at(sec, S.strings_stacc(root + 12 if int(sec * 8) % 2 == 0 else root + 24, 0.8, 0.09, 3200), 0.12)
    for sec in np.arange(P_WALK, P_AIM - 0.01, 1.0):
        # the step: the floor taking its weight
        at(sec, S.taiko(1.15, 0.7, 1.4), 0.4)
        at(sec, S.boom(0.45), 0.2)
        at(sec + 0.375, S.taiko(0.6, 1.0), 0.3)
        at(sec + 0.5, S.snare(0.9), 0.3)
        at(sec + 0.75, S.taiko(0.7, 1.05), 0.3)
        at(sec + 0.875, S.tom(0.5, 1.2, 0.3), 0.3)
        for e in range(8):
            at(sec + e * 0.125, S.tick(0.45 if e % 2 else 0.7, 0.4 if e % 2 else -0.4), 0.05)
    at(P_WALK, S.crash(0.9), 0.5)
    at(P_WALK + 4, S.crash(0.9), 0.5)
    # the company in the horns: its half-step, then down to the dark fifth
    for sec, m, d in ((P_WALK, 62, 0.9), (P_WALK + 1.0, 63, 0.4), (P_WALK + 1.5, 62, 0.4), (P_WALK + 2.0, 63, 1.4),
                      (P_WALK + 3.5, 65, 0.4), (P_WALK + 4.0, 62, 0.9), (P_WALK + 5.0, 57, 0.9)):
        at(sec, S.brass([m - 12, m], d, 0.95, 0.04, 0.3, 900, 2800), 0.4)
    at(P_WALK + 5.0, S.tremolo([69, 73, 76], 1.0, 0.5), 0.4)

    # --- the aim and the charge -------------------------------------------
    at(P_AIM, S.braam(38, 1.6, 0.9), 0.5)
    at(P_AIM, S.taiko(1.0, 0.7, 1.3), 0.4)
    at(P_AIM, S.strings_long([38, 45, 50], 1.0, 0.45, bright=900, attack=0.05), 0.4)
    span = P_HUSH - P_CHARGE
    at(P_CHARGE, whine(span, 50, 86, 1.0), 0.2)
    at(P_CHARGE, S.riser(span, 1.1), 0.25)
    at(P_CHARGE, S.choir([62, 69, 74], span, 0.4, 2.0, 0.05, "ah"), 0.5)
    for k in range(6):
        b = [62, 65, 69]
        at(P_CHARGE + k * span / 6, S.tremolo([m + k for m in b], span / 6, 0.35 + 0.08 * k), 0.4)
    # the snare roll closing in
    sec = P_AIM + 0.5
    gap = 0.25
    while sec < P_HUSH - 0.03:
        u = (sec - P_AIM) / (P_HUSH - P_AIM)
        at(sec, S.snare(0.35 + 0.6 * u), 0.25)
        sec += gap
        gap = max(0.045, gap * 0.94)
    for sec in np.arange(P_CHARGE, P_HUSH - 0.01, 0.5):
        at(sec, S.sub(26, 0.4, 0.4 + 0.4 * (sec - P_CHARGE) / span), 0)
        at(sec, S.taiko(0.5 + 0.3 * (sec - P_CHARGE) / span, 0.9), 0.3)

    # --- it fires ---------------------------------------------------------
    at(P_FIRE, S.boom(1.5), 0.5)
    at(P_FIRE + 0.02, S.boom(1.2), 0.5)
    at(P_FIRE, S.braam(38, 3.2, 1.3), 0.6)
    at(P_FIRE, S.braam(26, 3.2, 0.8), 0.5)
    at(P_FIRE, S.braam(50, 2.4, 0.7), 0.6)
    at(P_FIRE, S.gong(1.3, 10.0), 0.7)
    at(P_FIRE, S.crash(1.3), 0.7)
    at(P_FIRE, S.taiko(1.3, 0.55, 1.8), 0.5)
    at(P_FIRE, S.sub(26, 4.5, 1.3), 0)
    at(P_FIRE, S.choir([50, 57, 62, 65, 69, 74], 2.4, 1.1, 0.03, 1.6, "ah"), 0.7)
    at(P_FIRE, S.tremolo([74, 77, 81], 2.0, 0.6), 0.5)

    # --- the smoke --------------------------------------------------------
    at(P_FIRE + 2.0, S.strings_long([38, 39, 45], 8.5, 0.35, bright=520, attack=1.5, release=2.5), 0.7)
    at(P_FIRE + 3.0, S.choir([50, 51], 6.5, 0.25, 2.5, 2.5, "oh"), 0.8)
    for sec in (P_FIRE + 2.5, P_FIRE + 6.5):
        at(sec, S.bell(38, 0.45, 7.0), 0.9)

    mix = sum(T.dry[k] + S.reverb(T.wet[k], 3.4) for k in T.dry)
    n = min(mix.shape[0], int((P_FIRE + 12.0) * SR))
    x = S.hp(mix[:n].T, 28).T
    g = 0.18 / max(1e-9, np.sqrt((x[: int(P_FIRE * SR)] ** 2).mean()))
    x = np.tanh(x * g / 0.93) * 0.93
    # the breath before it fires: nothing at all
    a, b = int(P_HUSH * SR), int(P_FIRE * SR)
    ramp = int(0.03 * SR)
    x[a:a + ramp] *= np.linspace(1, 0, ramp)[:, None]
    x[a + ramp:b] = 0.0
    f = int(5.0 * SR)
    x[-f:] *= (np.linspace(1, 0, f) ** 1.5)[:, None]
    save("purge", x)


CUES = {"arrive": arrive, "plink": plink, "laser": laser, "lift": lift, "dock": dock, "purge": purge}

if __name__ == "__main__":
    for c in sys.argv[1:] or list(CUES):
        S._rng = np.random.default_rng(sum(ord(x) * (i + 1) for i, x in enumerate(c)))
        CUES[c]()
