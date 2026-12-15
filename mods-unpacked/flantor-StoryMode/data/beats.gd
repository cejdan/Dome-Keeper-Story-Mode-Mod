extends RefCounted

# The horror's story beats (#23): text boxes that pause the wave countdown.
# Each plays once per run. Lines and triggers live here so the story script
# (#25, loaded by #99) drops in without code changes.
#
# Fields:
#   id       unique name; code fires a beat with StoryBeats.fire(id)
#   trigger  what fires it: StoryBeats.trigger(name) plays every unplayed beat
#            whose trigger is `name`. Names in use:
#              biome:B2 .. biome:B8, lava_ocean, boss_chamber,
#              first_gem, gate_broken, lava_death:1 .. lava_death:5,
#              gas_death:1 .. gas_death:5 (#357),
#              translator:1 .. translator:3,
#              chain:1 .. chain:10 (each chain broken in the lava ocean,
#              #365; they replaced unobtainium:<n> when Unobtainium went;
#              chain_1 and chain_5 are on chain:1 and chain:5, #402, and wait
#              a moment after the break, data/anchors.gd BEAT_HOLD_S;
#              chain:10 has no beat: the 10th chain's is last_chain),
#              ending:doom, ending:too_late (the too-late ending plays
#              too_late_thanks itself, endings/ending_director.gd),
#              last_chain (#367: the last-chain cutscene plays its beat
#              itself, endgame/last_chain.gd, once the ship is set down;
#              it is the 10th chain's beat and tells the player the lava
#              is rising, which starts once the cutscene is over, #402),
#              velle_dead (#370: Velle's body is dead; endgame/maze.gd plays
#              it before the tentacle maze rises),
#              surface_breach (#406: the rising lava broke through at the
#              surface; endgame/surface_breach.gd plays it, then the few
#              seconds to board the ship),
#              metal_wall (#489: the gate's metal first comes into view;
#              credit/credit.gd gate_seen, not when a keeper owns the Blaster)
#            The user cut the biome:B4, first_gem and unobtainium beats in
#            their script pass (#285), and lava_death:2 .. :5 in the second. The code still fires those triggers (chain:<n> for the old unobtainium ones);
#            with no beat on them nothing plays, so a beat added back here
#            with one of them plays again without code changes.
#   tier     style tier (beats/BeatBox.gd, #24): 1 calm, 2 warm violet wave,
#            3 glowing with glitches, 4 awake (full-screen violet dark)
#   repeat   optional; true lets the beat play again each time its trigger
#            fires (lava_death_5: the 5th lava death and every one after)
#   lines    1 to 3 short lines, shown together; longer beats page every 3
#            lines, and a "---" line forces a page break. A line starting
#            with "> " is the narrator (#137), not the horror: plain, muted
#            and upright, in a clean sans, at one size (BeatBox NARRATOR_PX, #429), in any tier. A horror line may start with a cue in
#            braces that sizes or shakes just that line (BeatBox.gd, #285):
#            {small}, {smaller}, {big}, {huge}, and "shake" alone or after a
#            size, e.g. "{smaller shake} Only one more seal to break."
#
# Lines are the story script (docs/story/script.md, #25); dev/scenarios/
# t99_script fails if they drift from it.

const BEATS: Array = [
	{"id": "biome_b2", "trigger": "biome:B2", "tier": 1, "lines": ["> You hear a quiet voice whispering something softly. You can't quite tell if the sound is coming from deep below, or from the walls themselves.", "---", "> You strain to listen, and think you hear faintly...", "Hello digger"]},
	{"id": "biome_b3", "trigger": "biome:B3", "tier": 1, "lines": ["> You hear a voice again. You're still not sure if the sound is coming from the walls or the deep.", "---", "> You have a passing thought, but try and dismiss it.", "---", "> Maybe the voice is inside your head.", "---", "I'm so happy you're here."]},
	{"id": "biome_b5", "trigger": "biome:B5", "tier": 2, "lines": ["> The heat down here is causing sweat to build up on your face. With no way to wipe it away, the moisture fogs the inside of your visor.", "---", "> Through the fog and rock dust, you think you see something moving.", "---", "> No. Not moving.", "---", "> Something watching."]},
	{"id": "biome_b6", "trigger": "biome:B6", "tier": 2, "lines": ["> The heat is getting more intense the deeper you drill. You hope it's only from the heat and exhaustion, but you hear the voice again.", "---", "> You really hope it's the heat.", "---", "The monsters will kill you. It's what they did to the others.", "---", "The other diggers like you.", "---", "Only bones remain.", "---", "But I can help you.", "---", "I can save you."]},
	{"id": "biome_b7", "trigger": "biome:B7", "tier": 3, "lines": ["> You continue to push through the heat and the rock. As the days pass, you begin to wonder why the monster attacks are getting stronger every day.", "---", "> These thoughts are interrupted by the voice again. Only this time, the sound is sweet. Like the voice of a long-lost friend.", "---", "You're trapped here, aren't you?", "---", "Just like me.", "---", "They abandoned you.", "---", "Like a bird with broken wings. No way to fly home.", "---", "But I can heal your wings."]},
	{"id": "biome_b8", "trigger": "biome:B8", "tier": 3, "lines": ["> The heat here is suffocating. But you have no choice except to continue mining. The valuable gems down here are necessary for fending off the waves and waves of brutal assaults on your dome.", "---", "> Then the voice speaks, closer now than ever before.", "---", "Long ago, one of you diggers left a broken toy for me.", "---", "I fixed it. It was easy to do.", "---", "But I will give my toy to you.", "---", "Simply break the chains."]},
	{"id": "lava_ocean", "trigger": "lava_ocean", "tier": 3, "lines": ["> You crack the final rock, you are blown back by a wave of intense heat. Below you floats a bubbling ocean of lava.", "---", "> The voice rises from below, clearly heard over the loud churning of the lava.", "---", "I have a gift for you.", "---", "I will let you fly free.", "---", "Simply dive in and break the chains."]},
	{"id": "doom_thanks", "trigger": "ending:doom", "tier": 4, "lines": ["Oh, sweet, sweet air. I'd forgotten the air.", "---", "Thank you, now we are both free. Fly home little digger and never return.", "---", "Oh, look at all the sheep up here... I'm salivating....", "---", "It's time to", "---", "{huge shake glitch} feast."]},
	{"id": "metal_wall", "trigger": "metal_wall", "tier": 1, "lines": ["> You look down and see a solid metal wall beneath your feet.", "---", "> You aren't sure how or why all this metal got buried so deep down here.", "---", "> You think with some resources you could modify your suit to blast through this metal."]},
	{"id": "gate_broken", "trigger": "gate_broken", "tier": 2, "lines": ["> The metal shards explode in a deafening boom. You wipe the dust from your visor as an eerie silence settles on the cave.", "---", "> You hope it's your imagination, but you think you hear the faint voice again from somewhere deep in the gloom.", "---", "{small} Thank you.", "---", "{smaller shake} Only one more seal to break."]},
	{"id": "lava_death_1", "trigger": "lava_death:1", "tier": 2, "lines": ["> Your suit overheats. The temperature rises so quickly that your vision fades to black, certain this is the end.", "---", "> You open your eyes and you are back in the dome.", "---", "> Confused and dazed and not sure if you are dreaming, you can't shake the feeling someone, or something saved you."]},
	{"id": "gas_death_1", "trigger": "gas_death:1", "tier": 2, "lines": ["> Your suit's air tank is polluted by the noxious fumes, and green gas starts to fill the inside of your visor.", "---", "> You hold your breath as long as possible to avoid breathing in the toxic gas.", "---", "> Eventually, your lungs feel as though they are about to burst.", "---", "> Your body screams for oxygen and finally you are forced to inhale. Your vision begins to fade to black.", "---", "> You wake up back in the dome, confused and disoriented.", "---", "> You get the feeling someone saved you. But on this hostile planet, you're not sure who.", "---", "> Or why."]},
	{"id": "translator_1", "trigger": "translator:1", "tier": 1, "lines": ["> You bring the alien artifact back into your dome for closer study. It's covered in alien symbols and hums and sings quietly. It sounds just like the animals outside your dome.", "---", "> You struggle to understand the meaning. After some frustration, you shout: \"Please! Help me understand!\"", "---", "> The machine responds, singing back. Excited, you try again. \"Please. Help me.\" you repeat. It sings the same sounds. You realize this might be a crude translator.", "---", "> You practice and think you learn a few words.", "---", "> Just as you are getting the hang of it, the machine starts to buzz and pop, then goes quiet. With no way of knowing how to fix it, you stash it away and get back to work."]},
	{"id": "translator_2", "trigger": "translator:2", "tier": 2, "lines": ["> You find a second device, this one still seems to be working.", "---", "> You were correct on this being a translator because you've been starting to understand the creatures outside the dome.", "---", "> Excited, you practice and memorize more words.", "---", "> Eventually however this one also starts to fizz and pop and goes quiet. You are not sure why and have no way to repair it, but at least you've learned more."]},
	{"id": "translator_3", "trigger": "translator:3", "tier": 3, "lines": ["> You find a third translator, this one seems to be in better condition than the first two. The sounds are clearer and more responsive.", "---", "> With this one working so well, you are able to replay the dome's recorded sound from the daily attacks, and start to piece together every word they are saying during the attacks.", "---", "> You're not sure if knowing what they say brings you comfort, or dread."]},
	{"id": "communicator_ready", "trigger": "translator:3", "tier": 3, "lines": ["> You sit back and study the three translators.", "---", "> A thought strikes you while looking at them all together.", "---", "> Maybe with enough resources you could wire them together as an amplifier.", "---", "> Maybe you could not just listen, but speak."]},
	{"id": "chain_1", "trigger": "chain:1", "tier": 3, "lines": ["Yes...", "---", "Just a few more and it will be yours."]},
	{"id": "chain_5", "trigger": "chain:5", "tier": 3, "lines": ["So close now...."]},
	{"id": "last_chain", "trigger": "last_chain", "tier": 3, "lines": ["You've done your part, digger.", "---", "As promised, now I will do mine.", "---", "Flee now and never return.", "---", "> The earth around you begins to rumble as the horror's unleashed power causes the caldera to rise.", "---", "> At the bottom of the lava, the energy trapping the horror in its lair breaks open.", "---", "> It's now or never. You should flee and escape with your life.", "---", "> But a small part of you wonders... what will happen to the planet if you do?"]},
	{"id": "surface_breach", "trigger": "surface_breach", "tier": 3, "lines": ["> The earth shakes violently and lava begins pushing through cracks in the earth.", "---", "> The volcano is mere moments away from explosion.", "---", "> There's no time left to lose! Get to the ship now!"]},
	{"id": "boss_chamber", "trigger": "boss_chamber", "tier": 4, "lines": ["Why did you come here, little digger? We are both free now. You could have flown home.", "---", "But, now that you are here. I am so very...", "---", "{big shake} hungry."]},
	{"id": "velle_dead", "trigger": "velle_dead", "tier": 4, "lines": ["> The great eye screams in pain and a few tentacles are blown off by your final explosion.", "---", "YOU FOOLISH THING", "---", "YOU THINK I CAN BE DEFEATED??", "---", "YOU WILL NEVER ESCAPE THIS PRISON ALIVE", "---", "> The disembodied tentacles begin rushing toward you, eager to crush you in their grip.", "---", "> Run!"]},
	{"id": "too_late_thanks", "trigger": "ending:too_late", "tier": 4, "lines": ["Oh, sweet, sweet air. I'd forgotten the air.", "---", "Oh, look at all the sheep up here... I'm salivating....", "---", "It's time to", "---", "{huge shake glitch} feast."]},
]


static func by_id(id: String) -> Dictionary:
	for b: Dictionary in BEATS:
		if b["id"] == id:
			return b
	return {}


static func ids_for(trigger_name: String) -> Array:
	var out: Array = []
	for b: Dictionary in BEATS:
		if b.get("trigger", "") == trigger_name:
			out.append(b["id"])
	return out
