# Boss score (#172)

The boss sequence's music (and the rising lava's, #405) is written in code: `score.py` (the notes, the cues and their layers) and `variants.py` (the finale and the other finale candidates) play instruments from `synth.py` (saw-wavetable strings and brass, a formant choir, taiko and toms, braams, church bells, a tam-tam, a drum and bass kit with a reese bass, a convolution reverb) and write seamless loops to `mods-unpacked/flantor-StoryMode/music/boss_<cue>_<layer>.ogg`. `boss/boss_music.gd` reads those OGGs from their bytes (no import step) and blends the layers with the fight.

| Cue | Tempo, length | Layers |
|---|---|---|
| fight | 132 bpm, 16 bars | 1 the pulse (phase 1), 2 war drums and brass (phase 2), 3 Velle's theme, choir, crashes (phase 3) |
| chase | 160 bpm, 16 bars | 1 the run, 2 what is behind you (louder as the tentacles close in) |
| finale ("Toll") | intro 7 bars once, then 174 bpm, 32 bars | intro: a gong and church bells ring the motif while the ground cracks, a heartbeat of kicks, a snare roll. 1 the break and reese bass, 2 dark horns, choir and bells on the theme |
| rise (#405, #431) | 75 bpm, 16 bars | made of the `lost` stinger's sound since #431: 1 the climb (a D drone in the low strings and a sub, a heartbeat of low taiko, the motif tolled by low bells, a tam-tam), 2 the swell (the choir holding a half step against itself, low string tremolo, the horns dragging the motif, braams, the drums on every beat; louder as the lava comes closer), 3 the last seconds (the heartbeat racing in 8ths, a bell tolling each bar, the half step an octave up in tremolo and choir, a tam-tam every 4 bars; the breach and the boarding window). One-shots: `out` (boarded: a hit and an open fifth on D), `lost` (too late: a tam-tam, a braam, the motif tolled low over a D/Eb choir) |

Everything is in D minor. Velle's motif is D-Eb-D-A, in every cue. The rise was a 150 bpm gallop with the harmony climbing (#405); the user asked for it much darker, close to the `lost` stinger's opening ("You just freed a horrific monster", #431). Now the bass barely moves: D for eight bars (Eb major over it for two), Bb minor, G minor, then the dominant as A7b9 for four; the bells toll the motif as the stinger does (1.2 s apart) on D, on Bb (Bb-B-Bb-F) and on A (A-Bb-A-E). Measured against the stinger's first 6.4 s (spectral centroid 181 Hz, 81% of the energy under 250 Hz): the old climb was 794 Hz and 66%, the new 165 Hz and 89%; with every layer up 261 Hz and 64% (old 674 Hz, 47%).

The finale opens with a breath of silence (#196): the intro starts when the keeper takes Battle at the console, or after 4 s walking about (the console's menu and the shop hold it off), and it pauses whenever the game does. The intro (`boss_finale_intro.ogg`) plays once; the loop starts exactly where its 7 bars end, and `boss/finale.gd` cracks the ground on each bell toll by the music's clock, so the tentacles break out on the drop. The beat map the visuals use is in `data/boss.gd` (`FINALE_TOLLS` and friends): change it together with `_toll_intro` in `variants.py`.

History, from the user's listens on 2026-11-15: the chase is loved as it is; the first finale (`finale_heroic` in `score.py`) was "too saccharine"; of four darker candidates (siege, requiem, unravel, toll) the user picked toll, then asked for a 10 s bell pause, a softer snare (the first one hurt: centred at 5 kHz), and the drums back up after that.

## Regenerate

Needs Python with `numpy`, `scipy`, `soundfile` (and `matplotlib` for `--preview`). From the `Dome Keeper` folder:

```
python art/music/score.py                            # all cues into the mod
python art/music/score.py finale                     # one cue
python art/music/score.py rise --stingers            # the rise and its one-shots again (normally kept: the committed ones are #405's)
python art/music/score.py --preview                  # also a two-loop full mix and a spectrogram per cue in art/music/preview/
python art/music/score.py siege requiem unravel toll # finale candidates, to art/music/preview/ only
```

Each cue is seeded by its name, so rendering one cue never changes another, and the same command gives the same file. (The committed fight and chase files were rendered before per-cue seeds: rendering them again gives the same music with slightly different humanising dice.)

The master step gives all layers of a cue one shared gain (so their balance holds), aiming at the game's own battle music loudness (about 0.2 RMS for the full mix); band balance was matched to the vanilla final-wave music. In the game, `boss_music.gd` plays all of it `GAIN_DB` (3 dB) above that, because the boss fights are busier with sound than a wave (the user found the music a touch quiet against them, 2026-11-15); change the in-game level there, not in the files, which already peak near full scale. Levels, balance and seams are checked by measurement and spectrogram; the user listens and decides.

## The pact (#478)

`pact_score.py` writes the pact ending's music with the same instruments: `music/pact_<cue>.ogg` (`call`, `flight`, `city`, `well`, the city's `answer1` to `answer4`, `song`, `orbit`, `home`, the one-note samples `note` and `chime`, and the city's seven bells `bell0` to `bell6`, big to small, low to high). One tune runs through it all: the sixteen notes the player sings at the well (`data/pact.gd` TUNE). The scenes keep time by the music (the city's reveal at 46.67 s of `flight`, the bars of `song`), so a changed tempo or length needs the timings at the end of `data/pact.gd` changed with it.

```
../tools/music-venv/Scripts/python.exe art/music/pact_score.py          # every cue
../tools/music-venv/Scripts/python.exe art/music/pact_score.py song     # one
```

## The quota (#482, v2 #486)

Fill Quota's ending is about the company, not the horror, so its music is the game's own mining music. `quota/quota_music.gd` plays vanilla tracks live through runtime buses (high pass, low pass, chorus, reverb) and moves those by the scene: The Engineer (the first keeper's mining theme, in D like the title themes) heard faint through the satellite's hull as the hauler docks, then from a broken speaker in the station, louder near it; in each tank the title theme of the keeper kind being built, drowned in liquid, louder as the keeper walks past; when the cleanup drone comes the speaker's song runs down like a tape and the tanks fall silent; at the pod's launch the title theme's intro of the next keeper's kind, which runs on into its loop behind the end screen (`vplay(..., {"then": loop})`). `quota_score.py` writes the few cues of its own, all in D (`music/quota_<cue>.ogg`): `arrive` (the hauler: a pedal, its drive, the company's half-step in low brass, glass bells climbing with the minerals; under the title theme at half speed), `laser` (the charge timed to `Quota.CHARGE_S`, the blast, the embers), `lift` (up the beam into the bay, a D major arpeggio climbing), `dock` (a soft chord under the hull's muffled song) and the one-note `plink`.

```
../tools/art-venv/Scripts/python.exe art/music/quota_score.py           # every cue
../tools/art-venv/Scripts/python.exe art/music/quota_score.py laser     # one
```
