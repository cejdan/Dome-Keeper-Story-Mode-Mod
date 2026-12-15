extends "res://mods-unpacked/flantor-StoryMode/dev/scenario.gd"

# Ticket 478: the offer goes with the last chain. Three translators put Build
# Communicator in the shop; nine chains broken leave it there; the tenth takes
# it away, and Fill Quota and Call for Evacuation stay. Nothing else starts.

const ChainAnchors = preload("res://mods-unpacked/flantor-StoryMode/map/chain_anchors.gd")
const EndGame = preload("res://mods-unpacked/flantor-StoryMode/endgame/end_game.gd")
static var _EndGame = EndGame
const ID := "team1.storycommunicator"


func boot() -> Dictionary:
	return {"seed": 12345}


func run(h) -> void:
	h.disable_waves()
	await h.wait(1.0)
	h.set_inv("translator", 3)
	h.check("on offer with three translators", await h.until(func(): return GameWorld.upgrades.has(ID), 4.0))
	for i in 9:
		EndGame.record_break(i)
	await h.wait(1.5)
	h.check("still there with nine chains broken", _EndGame.chains_broken() == 9 and GameWorld.upgrades.has(ID), _EndGame.chains_broken())
	EndGame.record_break(9)
	h.check("gone with the last chain", await h.until(func(): return not GameWorld.upgrades.has(ID), 4.0), _EndGame.chains_broken())
	await h.wait(2.0)
	h.check("and it stays gone", not GameWorld.upgrades.has(ID))
	h.check("the rest of the section stays", GameWorld.upgrades.has("team1.storyretirerich") and GameWorld.upgrades.has("team1.storyevacuate"))
