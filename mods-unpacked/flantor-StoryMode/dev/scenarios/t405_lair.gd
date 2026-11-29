extends "res://mods-unpacked/flantor-StoryMode/dev/scenarios/t369_lair.gd"

# #405: the rise's music into the lair. t369_lair as it is (the rise from the
# ocean, the keeper drills through the purple membrane by real input, the
# fight starts), with the music sampled every 0.25 s (t405_music_log.gd):
# the rise cue plays while it rises, the climb plays on (swell gone) from the
# lair to the fight, the fight's music takes over with no hole (the loudest
# player never under -12 dB through the hand-off, the two overlapping), the
# rise's loop gone within a few seconds, no mining music anywhere.

const MusicLog = preload("res://mods-unpacked/flantor-StoryMode/dev/scenarios/t405_music_log.gd")
const BossMusic = preload("res://mods-unpacked/flantor-StoryMode/boss/boss_music.gd")


func run(h) -> void:
	var log = MusicLog.new()
	log.run(h)
	await super.run(h)
	log.on = false
	var rising: Array = log.samples.filter(func(s): return s.get("rise", "") == "rising")
	h.check("while it rises the rise cue plays", rising.size() > 8 and rising.slice(4).all(func(s): return s.get("mode", "") == "rise" and MusicLog.layer(s, "rise", 0) != null and float(MusicLog.layer(s, "rise", 0)) >= BossMusic.GAIN_DB - 1.0), rising.slice(0, 6))
	var lair: Array = log.samples.filter(func(s): return s.get("rise", "") == "stopped" and s.get("boss", "") == "")
	# (The harness mutes the boss_chamber beat, so the fight can start within a
	# sample of the lair: then there is nothing to check here.)
	h.check("from the lair to the fight the climb plays on, the swell going", lair.size() == 0 or lair.all(func(s): return s.get("mode", "") == "rise" and s.get("rise_phase", "") == "lair") and float(MusicLog.layer(lair[-1], "rise", 0)) >= BossMusic.RISE_LAIR_DB + BossMusic.GAIN_DB - 1.0, [lair.size(), lair.slice(0, 2), lair.slice(-2)])
	var f0: Dictionary = log.first(func(s): return s.get("mode", "") == "fight")
	if not h.check("the fight's music takes over", not f0.is_empty(), log.samples.slice(-4)):
		return
	var t0: float = float(f0["t"])
	var hand: Array = log.between(t0 - 0.3, t0 + 3.0)
	h.note("music through the hand-off", hand)
	var low: float = 99.0
	for s in hand:
		low = minf(low, float(s["loudest"]))
	h.check("no hole in the hand-off: the loudest player stays over -12 dB", low > -12.0, low)
	h.check("the two overlap a moment (both audible in one sample)", hand.any(func(s): return MusicLog.layer(s, "rise", 0) != null and float(MusicLog.layer(s, "rise", 0)) > -30.0 and MusicLog.layer(s, "fight", 0) != null and float(MusicLog.layer(s, "fight", 0)) > -30.0), hand)
	var after: Array = log.between(t0 + 4.5, t0 + 6.0)
	h.check("the rise's loop is gone, the fight's pulse at full", after.size() > 0 and after.all(func(s): return (s["layers"]["rise"] as Array).all(func(v): return v == null) and float(MusicLog.layer(s, "fight", 0)) >= BossMusic.FIGHT[0][0] + BossMusic.GAIN_DB - 0.5), after)
	var first_rise: Dictionary = log.first(func(s): return s.get("mode", "") == "rise")
	var mining: Array = log.samples.filter(func(s): return not first_rise.is_empty() and float(s["t"]) > float(first_rise["t"]) + 2.0 and s["mining_music"])
	h.check("no mining music from the rise through the fight", mining.is_empty(), mining.slice(0, 3))
	h.note("music samples", log.samples)
