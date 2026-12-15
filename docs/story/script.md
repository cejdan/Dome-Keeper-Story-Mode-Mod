# Story Mode: Script

Notes for implementers:
- Company name: Halcyon Minerals Inc. (Halcyon Minerals in running text). Only the data logs mention it.
- The horror's name for the keeper: 'you' through the descent, 'digger' at b2 and the last chain, 'little digger' in the boss chamber and the doom thanks.
- The logs come from other keepers before you (Dale Okafor, Ines Varga, Jay Nguyen, Uki Akamora, Daemin Barnet, Sol Haddad, Pavi Khan), by dig day, plus the company's memos (keeper_welcome, log_b2).
- Narration: a line starting with '> ' is the narrator, not the horror (#137). The user rewrote the beats, logs, endings and boss text by hand (2026-11-13 to 2026-11-19, #285; the End game 2.0 lines on 2026-11-29; the welcome memo and logs B2 and B6 on 2026-11-30, #453); the pleas are still the first draft.
- Line cues: a horror line may open with {small}, {smaller}, {big} or {huge}, and/or shake and glitch ({smaller shake}, {huge shake glitch}), to size, shake or glitch just that line (beats/BeatBox.gd).
- Data logs: one paragraph per line; the log box puts a blank line between paragraphs and pages long logs.

## Horror's name

- Velle: Latin for 'to want'. It's soft, two syllables, almost a girl's name, and it's the same word as the keeper's greed. The horror and the keeper want the same thing.
- Somna: from sleep, and it sounds like a lullaby. Too on the nose, though: it tells players what it is before they're scared of it.
- Lume: light, a lamp in the dark. It fits the glowing tier-3 text, and it's what draws the keeper down. Pretty, but it doesn't feel ancient.
- Ommoreth: heavy, old and grinding. It sounds like a god under a planet, but also like every fantasy villain, and it fights the sweetness.
- Hush: what the monsters sing to keep it asleep. It's chilling, but the word turns up in normal speech too often to work as a reveal.

Chosen: Velle

## Story beats

Cut in the user's passes (#285), triggers kept in code so a beat can come back: biome_b4, first_gem, unobtainium_1, _3, _5, _7, _10 (2026-11-18; Unobtainium itself was removed in #365, and its per-piece triggers became `chain:<n>`, one per chain broken; chain_1 and chain_5 are back on chain:1 and chain:5, #402), lava_death_2 to _5 (2026-11-19).

### biome_b2 (tier 1)
> You hear a quiet voice whispering something softly. You can't quite tell if the sound is coming from deep below, or from the walls themselves.
---
> You strain to listen, and think you hear faintly...
Hello digger

### biome_b3 (tier 1)
> You hear a voice again. You're still not sure if the sound is coming from the walls or the deep.
---
> You have a passing thought, but try and dismiss it.
---
> Maybe the voice is inside your head.
---
I'm so happy you're here.

### biome_b5 (tier 2)
> The heat down here is causing sweat to build up on your face. With no way to wipe it away, the moisture fogs the inside of your visor.
---
> Through the fog and rock dust, you think you see something moving.
---
> No. Not moving.
---
> Something watching.

### biome_b6 (tier 2)
> The heat is getting more intense the deeper you drill. You hope it's only from the heat and exhaustion, but you hear the voice again.
---
> You really hope it's the heat.
---
The monsters will kill you. It's what they did to the others.
---
The other diggers like you.
---
Only bones remain.
---
But I can help you.
---
I can save you.

### biome_b7 (tier 3)
> You continue to push through the heat and the rock. As the days pass, you begin to wonder why the monster attacks are getting stronger every day.
---
> These thoughts are interrupted by the voice again. Only this time, the sound is sweet. Like the voice of a long-lost friend.
---
You're trapped here, aren't you?
---
Just like me.
---
They abandoned you.
---
Like a bird with broken wings. No way to fly home.
---
But I can heal your wings.

### biome_b8 (tier 3)
> The heat here is suffocating. But you have no choice except to continue mining. The valuable gems down here are necessary for fending off the waves and waves of brutal assaults on your dome.
---
> Then the voice speaks, closer now than ever before.
---
Long ago, one of you diggers left a broken toy for me.
---
I fixed it. It was easy to do.
---
But I will give my toy to you.
---
Simply break the chains.

### lava_ocean (tier 3)
> You crack the final rock, you are blown back by a wave of intense heat. Below you floats a bubbling ocean of lava.
---
> The voice rises from below, clearly heard over the loud churning of the lava.
---
I have a gift for you.
---
I will let you fly free.
---
Simply dive in and break the chains.

### metal_wall (tier 1)
> You look down and see a solid metal wall beneath your feet.
---
> You aren't sure how or why all this metal got buried so deep down here.
---
> You think with some resources you could modify your suit to blast through this metal.

### gate_broken (tier 2)
> The metal shards explode in a deafening boom. You wipe the dust from your visor as an eerie silence settles on the cave.
---
> You hope it's your imagination, but you think you hear the faint voice again from somewhere deep in the gloom.
---
{small} Thank you.
---
{smaller shake} Only one more seal to break.

### lava_death_1 (tier 2)
> Your suit overheats. The temperature rises so quickly that your vision fades to black, certain this is the end.
---
> You open your eyes and you are back in the dome.
---
> Confused and dazed and not sure if you are dreaming, you can't shake the feeling someone, or something saved you.

### gas_death_1 (tier 2)
> Your suit's air tank is polluted by the noxious fumes, and green gas starts to fill the inside of your visor.
---
> You hold your breath as long as possible to avoid breathing in the toxic gas.
---
> Eventually, your lungs feel as though they are about to burst.
---
> Your body screams for oxygen and finally you are forced to inhale. Your vision begins to fade to black.
---
> You wake up back in the dome, confused and disoriented.
---
> You get the feeling someone saved you. But on this hostile planet, you're not sure who.
---
> Or why.

### translator_1 (tier 1)
> You bring the alien artifact back into your dome for closer study. It's covered in alien symbols and hums and sings quietly. It sounds just like the animals outside your dome.
---
> You struggle to understand the meaning. After some frustration, you shout: "Please! Help me understand!"
---
> The machine responds, singing back. Excited, you try again. "Please. Help me." you repeat. It sings the same sounds. You realize this might be a crude translator.
---
> You practice and think you learn a few words.
---
> Just as you are getting the hang of it, the machine starts to buzz and pop, then goes quiet. With no way of knowing how to fix it, you stash it away and get back to work.

### translator_2 (tier 2)
> You find a second device, this one still seems to be working.
---
> You were correct on this being a translator because you've been starting to understand the creatures outside the dome.
---
> Excited, you practice and memorize more words.
---
> Eventually however this one also starts to fizz and pop and goes quiet. You are not sure why and have no way to repair it, but at least you've learned more.

### translator_3 (tier 3)
> You find a third translator, this one seems to be in better condition than the first two. The sounds are clearer and more responsive.
---
> With this one working so well, you are able to replay the dome's recorded sound from the daily attacks, and start to piece together every word they are saying during the attacks.
---
> You're not sure if knowing what they say brings you comfort, or dread.

### communicator_ready (tier 3)
> You sit back and study the three translators.
---
> A thought strikes you while looking at them all together.
---
> Maybe with enough resources you could wire them together as an amplifier.
---
> Maybe you could not just listen, but speak.

### chain_1 (tier 3)
Yes...
---
Just a few more and it will be yours.

### chain_5 (tier 3)
So close now....

### last_chain (tier 3)
You've done your part, digger.
---
As promised, now I will do mine.
---
Flee now and never return.
---
> The earth around you begins to rumble as the horror's unleashed power causes the caldera to rise.
---
> At the bottom of the lava, the energy trapping the horror in its lair breaks open.
---
> It's now or never. You should flee and escape with your life.
---
> But a small part of you wonders... what will happen to the planet if you do?

### surface_breach (tier 3)
> The earth shakes violently and lava begins pushing through cracks in the earth.
---
> The volcano is mere moments away from explosion.
---
> There's no time left to lose! Get to the ship now!

### boss_chamber (tier 4)
Why did you come here, little digger? We are both free now. You could have flown home.
---
But, now that you are here. I am so very...
---
{big shake} hungry.

### velle_dead (tier 4)
> The great eye screams in pain and a few tentacles are blown off by your final explosion.
---
YOU FOOLISH THING
---
YOU THINK I CAN BE DEFEATED??
---
YOU WILL NEVER ESCAPE THIS PRISON ALIVE
---
> The disembodied tentacles begin rushing toward you, eager to crush you in their grip.
---
> Run!

### too_late_thanks (tier 4)
Oh, sweet, sweet air. I'd forgotten the air.
---
Oh, look at all the sheep up here... I'm salivating....
---
It's time to
---
{huge shake glitch} feast.

## Pleas

### Stage A (B1 to B2): warning

#### arrive
- *Stop*. Go home, small digger.
- Ground is *sleeping*. Let it sleep.
- You dig *wrong* place. *Leave*.
- Not for you. Go *away*, please.
- We *warn*. We only warn.
- Quiet the drill. Something *listens*.

#### fight
- *Why* you *dig*? Why?
- No more *holes*. No more!
- *Stop* the drill!
- We not want *hurt*. Just *stop*.
- Down is *bad*. Down is bad!
- You *hear* it? Do not *listen*.
- Go *up*. Go *home*.
- Leave the stones. Stones keep it *asleep*.

#### death
- Please... *stop*...
- Tell it... we *tried*...
- *Warned* you. Warned you...
- Not us... *it*... it wakes...
- Go *home*, digger...
- So *quiet*... soon so quiet...

### Stage B (B3 to B5): begging

#### arrive
- *Please*. We beg you. *Please*.
- *Stop* digging. We give anything.
- It *sleeps* under you. Please!
- Small digger, *listen*. Only listen.
- We bring no anger. Bring *fear*.
- Every hole you make, it *breathes*.

#### fight
- *Please*! Please stop!
- It *talks* to you. It *lies*.
- Warm rock is *it*. Not warm. *It*!
- Do not go *deeper*!
- We have *children* up here!
- It *whispers*? Cover your *ears*!
- You are *helping* it!
- *Stop*, stop, stop!

#### death
- Please... *please*...
- My *children*... keep them...
- It says... *deeper*... do not...
- You... *heard*... us?
- Not angry... *afraid*...
- *Sorry*... sorry we hit dome...

### Stage C (B6 to B8): despair

#### arrive
- Too *deep*. You are too deep.
- Others came *down*. *Never* came up.
- *Why*? Why you not stop?
- We fight. Nothing *else* left.
- *Bright* stone holds it *down*.
- Leave the *seal*. It is last.

#### fight
- *Turn* back! Still time!
- It does not *love*. It *eats*.
- We are *dying* for this!
- Last *seal*! Last one!
- Not *hate* you. *Fear*!
- Hear *us*! Not it. Us!
- *Bones* below. Miner *bones*. Look!
- For *shiny*? All this for shiny?

#### death
- No more... *time*...
- It *smiles*... we feel it smile...
- Was our *home*... was home...
- You will... *wake* it...
- *Remember* us...
- Go *up*... while sky still...

### Stage D (lava ocean and below): grief

#### arrive
- *Too* *late*. Too late now.
- It is *waking*. You did this.
- We came to say *goodbye*.
- No fight left. Only *sing*.
- We sing it to *sleep*. It not listen.
- The *ground* is *breathing*.

#### fight
- Was there *nothing* we could say?
- *Shiny*. All this for shiny.
- Our young hide. *Nowhere* to hide.
- Hit dome. *Nothing* else to do.
- Stop *now*? Please? Even now?
- It *sings* to you. We *hear* it.
- You were *warned*. Every day, warned.
- *Sky* goes *dark* soon.

#### death
- *Goodbye*... digger...
- At least... I *sleep* first...
- I *forgive*... I try to...
- *Home*... was so *pretty*...
- You took... *everything*...
- *Dark* now... very dark...

## Data logs

### keeper_welcome
Title: MEMO: Keeper Onboarding and Welcome
Congratulations on your new assignment and safe landing, Keeper!
From everyone here at Halcyon Minerals, thank you! You are the CORE of what we do!
Be aware that local fauna are agitated by mining operations. They can be easily managed with your company-issued Dome Defense™ equipment.
We are looking forward to a long and productive dig.
— Halcyon Minerals Inc.

### evac_refused
Title: RE: Evacuation Request
Thank you for contacting Halcyon Minerals Keeper Support.
Evacuations are not authorized at this time. We apologize for the inconvenience. Please continue working until your assigned mineral quota is fulfilled.
A pickup will be arranged once your quota is met. We appreciate your hard work and dedication!
— Halcyon Minerals Inc.

### credit_blaster
Title: MEMO: Equipment Dispatch
We've received intelligence that mining operations have been impeded by dense metals found in the mine.
A drone had been dispatched with an updated suit design that will allow you to bypass the blockage. Please continue mining.
Thank you Keeper, and remember, you are the CORE of what we do!
Note: The delivery drone will collect the upgrade cost plus a 50% delivery fee. You are responsible for timely repayment of any missing minerals.

### log_b1
Title: Personal Keeper Log // Dale Okafor // Dig Day 3
The bugs hit the dome again. More bugs today than yesterday. The company-issued laser held them off, but one hit the dome and caused a small crack.
I'm worried if more bugs come, I'll need to use some minerals to upgrade the laser power. Technically against the rules. But I don't want to imagine what will happen if the dome crack spreads.

### log_b2
Title: Halcyon Minerals Inc // Keeper Memo // Alien Artifact Policy
MEMO - ALL KEEPERS: We have received reports of unknown alien artifacts discovered during some Keeper digs. These artifacts may be dangerous, do not extract or investigate.
For your own safety, under no circumstances should you bring them into the dome.
Your safety is our number one priority!
We have also received reports of some Keepers using company minerals to modify their Dome Defense™ equipment. As a reminder, mined minerals are company property and any unauthorized usage will be docked from your pay.
Safe mining Keepers!
— Halcyon Minerals Inc.

### log_b3
Title: Personal Keeper Log // Ines Varga // Dig Day 7
It's been a week of mining. The bugs keep getting stronger. I'm starting to hear their screams even in my dreams. Been hard to sleep.
I'm probably just tired but I'm starting to hear voices down in the mine.
The company said not to waste resources on the dome, they said the dome is strong enough to hold.
But they can't hear the screams.

### log_b4
Title: Personal Keeper Log // Jay Nguyen // Dig Day 9
I found something down here. Not just gems or minerals. It was some type of alien machine.
I read the company memo about not researching alien artifacts. But I also read the company memo about not using minerals on dome defenses, what a joke. The waves of bugs are getting really strong now, I would be long dead if I hadn't fixed up the dome. Still probably need to make it stronger.
Anyway, the artifact seems to let me understand the creatures, a little bit at least. I think they are saying "help" and "please". It doesn't make sense. They are trying to kill me.
Will continue further research on the artifacts.

### log_b5
Title: Personal Keeper Log // Uki Akamora // Dig Day 14
It's creepy down here. Not to mention hot. The suit's heat shielding is barely keeping up anymore. Is this an old volcano or something?
I've just got this sense of dread with every rock I drill. Can't shake the feeling I'm being watched. Starting to think about calling for the evacuation soon.
Between the monster attacks, the intense heat, and this... voice. The pay just doesn't seem worth it.

### log_b6
Title: Personal Keeper Log // Daemin Barnet // Dig Day 16
Ok that's it, I'm calling for the evacuation. Today's my last day digging. Don't care if they dock my pay or fire me. This dig is too much.
Plus I heard that voice again. It was clear this time, not whispers like before. It said the monsters will rip me apart.
There are monsters tearing at my dome above me. And there is something down here with me. I'm out of here!

### log_b7
Title: Personal Keeper Log // Sol Haddad // Dig Day 18
No? No, no, no, no!
I called for evacuation. Request denied? What the hell do they mean request denied?
There's... something down there, and there's monsters beating at my dome. It's barely intact. The cracks have spread across the entire dome.
Request denied??
I'm not going down there. But I can't stay here.
What do I do?

### log_b8
Title: Personal Keeper Log // Pavi Khan // Dig Day 21
This will be my last log.
My dome was breached. The monsters kept getting more aggressive the deeper I went. I couldn't hold them off. I'm sheltering down here, hoping, praying they, or IT won't find me.
I won't last long without my dome. There's no food, no water. The heat is unbearable. I'm low on oxygen. But I would rather die down here than be ripped to pieces.
If you are reading this, I finally finished the translator. The bugs are pleading me to stop mining, that if I keep going I'll awaken IT. But if I stay here I'll die.
I don't really have a choice but to keep going and see what's down there.

## Doom ending

The flee ending (#368, #433): a keeper boards the ship before the horror's body dies. The ship lifts off, the lava breaks through round the dome, the tentacles and the great eye burst out of the ground, then the horror speaks (horror_thanks, the story beat doom_thanks) and the monsters' last words float over the dome.

### horror_thanks
Oh, sweet, sweet air. I'd forgotten the air.
---
Thank you, now we are both free. Fly home little digger and never return.
---
Oh, look at all the sheep up here... I'm salivating....
---
It's time to
---
{huge shake glitch} feast.

### monsters_last
- Why, digger, *why*?
- We *tried*. We tried so hard.
- *Sleep* now, little ones. Close your *eyes*.

## Saved ending

### saved
The horror falls with a huge thud.
The local creatures race in and tear the beast apart.
You board the ship, now loaded with minerals.
As you depart, you hear the songs of joy.

## Ship

The ship by the dome (#368, `data/endings.gd` SHIP_BOARD, SHIP_LOCKED): no pickup is scheduled any more, the ship takes the keeper home.

### ship_board
Board the ship

### ship_locked
Can't escape with that thing here!

## Boss

The boss sequence (`data/boss_text.gd`).

### monsters_thanks
- We are finally *free*.
- The *hunger* is *still*. We *thank* you.
- *Sleep* now, deep one. Go in *peace*, digger.

### fallen
You are gripped and squeezed tight by the horror's tentacles.
The last things you see before everything goes dark
Is the great eye.
Then, the teeth.

## Too late

The rising lava's loss (#369, `data/endings.gd` TOO_LATE_*): after the last chain a suit death no longer recalls the keeper to the dome, and when the lava reaches the surface and nobody boards the ship in the few seconds after the warning (#406), the run ends too. Both are one ending (#434): the cameras go up to the dome, the lava breaks through and takes the ship (#403), the tentacles and the great eye burst out of the ground, the horror speaks (story beat too_late_thanks), then the card and the end screen. (The suit death's own card, "The rising lava overheated your suit. No one saved you this time.", was retired with it.)

### too_late
The volcano erupted and took the ship and the dome with it.

## Build Communicator

ALL DRAFT (#478): written by the builder, waiting for the user's rewrite. The secret ending (`data/pact.gd`): the third translator puts Build Communicator in the shop; buying it plays the pact. The keeper's lines are blue, the creatures' red (they arrive in runes and turn to English). The shop's name and description are the user's own. With two players or more every keeper is there and `pact_team`'s lines take the place of the ones they echo; the rest read the same (its last line is the user's).

### pact_call
Keeper: Stop. Please.
Keeper: Please. No fight.
Keeper: Please talk?

### pact_parley_a
Creature: You speak like a hatchling. Badly.
Creature: But you speak.
Creature: Every day we pleaded you to stop digging. Every day you answered with death from the dome.
Keeper: I'm sorry.

### pact_no_chains
Creature: Something sleeps deep below. With every stone you take, its eye opens wider.

### pact_one_chain
Creature: Something sleeps under your feet. Ten chains held it. You have broken one.

### pact_chains
Creature: Something sleeps under your feet. Ten chains held it. You have broken {n}.

### pact_parley_b
Creature: Stop digging. That is all we ever asked.
Keeper: If I stop, the company leaves me here. For good.
Creature: Yes.
Creature: Stay.

### pact_parley_c
Keeper: Where will I go? Just live forever in my dome?
Creature: No.
Creature: Come, small digger. No digger has ever seen what we will show you.

### pact_flight
Keeper: Where are we going?
Creature: Up.
Keeper: I never once looked up.
Creature: Home.

### pact_gate
Keeper: What does the sign say?
Creature: It is very old. We made it for the first digger but they did not listen.
Creature: It says: "Welcome"

### pact_market
Creature: You may eat the blue one. Do not eat the red one.
Keeper: Why not?
Creature: You would float for days.

### pact_wall
Creature: The first of us sang the great eye to sleep. Then they bound it. Ten chains.
Creature: These were the diggers who came before you. We kept what we could.
Keeper: There's an empty place.
Creature: It was yours.

### pact_nest
Keeper: One of the little ones is following me.
Creature: It has decided. You do not get a say.

### pact_well
Creature: Chains are not enough. Every night we sing it back to sleep. All of us, everywhere.
Creature: Tonight, you begin.
Keeper: I can't sing.
Creature: This is the most important task of all.
Creature: Every new hatchling must learn.
Creature: You are one of us now.
Creature: Sing.

### pact_later
Several Months Later

### pact_company
HALCYON MINERALS  /  RELAY 07
KEEPER STATUS: NO SIGNAL
REPLACEMENT KEEPER DISPATCHED

### pact_home
Creature: Another light falls from the sky.
Keeper: The company. They've sent someone new.
Creature: They will dig. They always dig.
Creature: We must stop them, before the sleeper hears.
Keeper: Let me talk to them first. Maybe they'll listen.
Creature: You did not listen.
Keeper: Not at first. And if they don't either, I'll fight beside you.
Creature: Then we go together, small digger.

### pact_team
You speak like hatchlings. Badly.
We're sorry.
If we stop, the company leaves us here. For good.
Where will we go? Just live forever in our dome?
Come, small diggers. No digger has ever seen what we will show you.
We never once looked up.
One of the little ones is following us.
We can't sing.
Let us talk to them first. Maybe they'll listen.
Not at first. And if they don't either, we'll fight beside you.
Let us go together, small keepers.

## Fill Quota

ALL DRAFT (#486, v2 of #482): the story is the user's (#486), the words the builder's until the user rewrites them. Fill Quota's ending, "Quota Fulfilled" (`data/quota.gd`), told in pictures: the hauler takes the minerals, counting as they go, then says it is preparing to recycle the dome; the keeper grabs one of the last minerals going up as the laser burns the dome and rides it up the beam into the hauler, dropping into a crate of the minerals ("extraction complete"), which docks at the deployment satellite HS-01. The keeper walks the cloning room (four tanks, a keeper being built in each, skeletons of the staff on the floor), talking to itself, the bridge (skeletons in and fallen out of the chairs), and replays the system's logs; once they close, a force field closes round the keeper, a cleanup robot drops through the ceiling at the far end of the room, walks up and its cannon unmakes the keeper. It leaps back up the way it came, a little cleaner takes up the ashes and scurries home, and the room is as the keeper found it. On black the system writes its last lines, and a relay over the planet drops the next keeper's pod. The company's lines are amber capitals, the keeper's blue.

`quota_extraction` shows one line at a time as the minerals go up the beam (the last of them, the keeper's ride, still to come); `quota_complete` once the keeper is aboard. `quota_walk` the keeper says as it walks the station (receiving, the first tank, its own tank, the bridge's chairs, near the console; the user's words); `quota_purge` in the force field, before the robot lands, after, as it walks up, and as it charges. With two players or more every keeper is there and `quota_team`'s lines take the place of the ones they echo. `quota_hints` are the keys' words at the foot of the screen. `quota_signs` are the tanks' names (with how far each is built: Engineer 40%, Assessor 30%, Infiltrator 60%, Beastmaster 95%; the leading player's own kind takes the 95% tank), then the signs over the doors. `quota_logs` is the bridge's terminal, its header and command, then the lines oldest first, one at a time; `quota_after_logs` the lines the system writes on black after the robot. Each reads `[SYSTEM] <date>.<time> - <level> - <text>`; `prev` is 2241-01-16 (the last keeper's deployment), `deploy` 2241-03-02 (this one's), `quota` that plus a day a wave of the run. `{keeper}` is "Keeper" ("Keepers" with two players or more); `{prev}`, `{me}`, `{next}` are 23111, 23112, 23113 (the team's numbers with more players).

### quota_memo
Company: QUOTA REACHED. EXTRACTION SEQUENCE INITIATED.

### quota_extraction
Company: EXTRACTION 80%
Company: EXTRACTION 90%
Company: EXTRACTION 95%

### quota_preparing
Company: PREPARING TO RECYCLE DOME.

### quota_panic
Keeper: Wait!

### quota_complete
Company: EXTRACTION 100%
Company: EXTRACTION COMPLETE.

### quota_walk
Keeper: Hello?
Keeper: Are those... Keepers?
Keeper: Is that... me?
Keeper: Everyone's dead....
Keeper: Is this whole ship still running all by itself?

### quota_purge
Keeper: What-?!
Keeper: Let me out!
Keeper: No... no, no, no.
Keeper: Please!

### quota_team
Let us out!

### quota_hints
- Grab on
- Walk
- Replay most recent logs
- Close

### quota_signs
- ENGINEER
- ASSESSOR
- INFILTRATOR
- BEASTMASTER
- RECEIVING
- CLONING
- DEPLOYMENT
- BRIDGE

### quota_logs
- HALCYON MINERALS  //  DEPLOYMENT SATELLITE HS-01  //  SYSTEM
- > replay --recent
- prev 111202 INFO - Successful deployment of {keeper} {prev}
- deploy 104817 INFO - {keeper} {prev} signal lost.
- deploy 124601 INFO - Successful deployment of {keeper} {me}
- quota 053806 INFO - Quota reached by {keeper} {me}, initiating extraction sequence.
- quota 053912 INFO - Dome recycling complete.
- quota 053913 ERROR - {keeper} {me} signal detected!
- quota 054013 ERROR - {keeper} {me} signal detected!
- quota 054113 ERROR - {keeper} {me} signal detected!
- quota 054114 INFO - Cleanup drone dispatched.

### quota_after_logs
- quota 055208 INFO - {keeper} {me} signal lost.
- quota 055210 INFO - Initiating deployment of {keeper} {next}

## End screen titles

Doom title: You Saved Yourself
Doom subtitle: You can still hear the screams below.

Saved title: The Planet Is Saved
Saved subtitle: Saved by the hands that nearly ended it.

Fallen title: The Planet Is Lost
Fallen subtitle: You woke it. Nobody was left to stop it.

Too late title: Too Late
Too late subtitle: Your ship was right there waiting.

Pact title: You Stayed
Pact subtitle: But someone new is digging, and something whispers to them from the deep...

Quota title: Quota Fulfilled
Quota subtitle: {keeper} {next} has been deployed.
Quota team subtitle: {keeper} {next} have been deployed.
