# Which spell or ability causes a gain or a draw a replacement substitutes

- **Question**: Rain of Gore replaces a gain "if a spell or ability would
  cause its controller to gain life". Is a lifelink gain from noncombat damage
  one, and is the gain a replacement substitutes (Words of Worship's "you gain
  5 life instead" of a draw step draw) one? Unpredictable Cyclone replaces a
  draw "a cycling ability of another nonland card would cause you to" make. Is
  a draw another replacement substitutes for a cycling draw (Plagiarize's,
  Alhammarret's Archive's two) one? And through a chain (a gain substituted
  for a draw another replacement substituted), whose is the gain? And whose is
  a gain substituted for part of a cost (The Darkness Crystal's, for a creature
  sacrificed to activate Carrion Feeder's ability)?
- **Rules**: CR 601.2h, 602.2b, 609.1, 614.1, 614.5, 614.6, 615.5, 616.1f, 119.10,
  120.3f, 702.15b; CR of 2026-11-06. Rain of Gore's ruling (2013-04-15) excludes
  combat damage from a lifelink creature and says nothing of noncombat damage
  or of replacement effects. Firesong and Sunspeaker's ruling (2018-04-27)
  makes a spell the cause of a gain an instruction in its cost or effect
  includes, modified or not, which forces the spell cases below and says
  nothing of abilities. Guerrilla Tactics' ruling (2004-10-04) has a cost's
  discard caused by nothing. Unpredictable Cyclone's rulings say nothing of
  other replacements.
- **Decision**: Both are. A gain is caused by the spell or ability whose
  effect is being performed as it happens, so noncombat lifelink damage a
  spell deals is that spell's, controlled by its controller. A life gain,
  loss or draw a replacement substitutes keeps the cause of the event it
  replaced, through any chain of replacements, since CR 614.5, 614.6 and
  616.1f treat a chain as successive modifications of one event; for one
  nothing caused (a draw step draw) it is the effect of the ability that made
  the row (CR 609.1, 614.1), controlled by the row's controller. So
  Unpredictable Cyclone applies to Plagiarize's draw and to each of the
  Archive's two (each a new draw, as the Archive's ruling that two Archives
  draw four has it), and Firesong and Sunspeaker credits a white spell with a
  gain substituted for a draw that the Archive, Lich or Plagiarize
  substituted, whichever order CR 616.1 applies them in. A gain, loss or draw
  a row's queued instruction makes keeps that cause too (The Darkness
  Crystal's gain, Enduring Angel's life total, Phial of Galadriel's two draws,
  each of which Unpredictable Cyclone replaces). A gain, loss or draw made in
  paying a spell's or ability's cost, or substituted for part of one, is that
  spell's or ability's, a mana ability's included, controlled by its payer. So
  Rain of Gore leaves alone the Crystal's gain for a creature an opponent
  sacrifices to Carrion Feeder. A cost's moves and discards stay caused by
  nothing. What else a row
  does in an event's place (Chains of Mephistopheles' discard, dredge's
  mill, Darksteel Colossus's shuffle or Don't Blink's)
  stays the row's ability's, but for umbra armor's destruction of its Aura,
  which Hyena Umbra's ruling (2024-06-07) forces to be the replaced
  destruction's cause's, none for lethal damage's. So is a sacrifice an as-enters row performs
  (devour, Heart of Yavimaya), so Tamiyo, Collector of Tales stops neither
  when an opponent's spell puts the permanent onto the battlefield. A
  prevention's additional effect (CR 615.5) is the instruction of the spell
  that made the shield, so Reverse Damage's gain is Reverse Damage's.
- **Rejected**: Reading only an instruction to gain life as the cause, which
  Rain of Gore's ruling's naming combat damage alone would make redundant;
  reading every substituted gain as the row's, which Firesong and Sunspeaker's
  ruling refutes for a spell's instruction; and reading a substituted draw as
  the row's ability's, which makes a chained gain's cause depend on the order
  CR 616.1 applies the replacements in, though CR 614.5 and 614.6 make the
  chain one modified event. And reading a gain in an activation cost's place as
  the row's ability's, which would treat an ability's cost otherwise than
  Firesong and Sunspeaker's ruling treats a spell's, though CR 602.2b pays the two alike.
- **Site**: `Parun.Engine.Event.Propose.resolveLifeGain`,
  `Parun.Engine.Event.Caused`'s `candidateCause` and `substitutedCause`,
  `Parun.Engine.Game.gainOrDrawCause`, for a cost
  `Parun.Engine.Cost.payingToward`, for a queued instruction
  `Parun.Engine.Resolve.Effect`'s `runDamageRewriteEffect`, and for a
  prevention's additional effect `Parun.Engine.Resolve.Effect`'s `runRider` and
  `Parun.Engine.Resolve.Common`'s `causeOf`, proved by the scenarios
  `cr-609-1-rain-of-gore-turns-a-lifelink-gain-from-its-controller-s-fight-spell-into-a-loss`,
  `cr-614-1-rain-of-gore-turns-the-gain-words-of-worship-substitutes-for-a-draw-step-draw-into-a`
  and
  `firesong-and-sunspeaker-triggers-on-the-gain-words-of-worship-substitutes-for-revitalize-s-draw`
  and
  `firesong-and-sunspeaker-triggers-on-the-life-reverse-damage-gains-from-a-prevented-bolt`,
  for queued instructions by
  `firesong-and-sunspeaker-triggers-on-the-darkness-crystal-s-gain-for-a-fateful-absence-kill`,
  `firesong-and-sunspeaker-triggers-on-enduring-angel-s-gain-for-an-anguished-unmaking-loss`
  and
  `rain-of-gore-leaves-the-darkness-crystal-s-gain-for-an-opponent-s-wrath-of-god-kill`,
  for costs by
  `firesong-and-sunspeaker-triggers-on-the-darkness-crystal-s-gain-for-a-worthy-cause-sacrifice`,
  `firesong-and-sunspeaker-triggers-on-enduring-angel-s-gain-for-apostle-s-blessing-s-life`,
  `rain-of-gore-leaves-the-darkness-crystal-s-gain-for-an-opponent-s-carrion-feeder-sacrifice`
  and
  `rain-of-gore-leaves-the-darkness-crystal-s-gain-for-an-opponent-s-ashnod-s-altar-sacrifice`,
  for chains by
  `firesong-and-sunspeaker-credits-revitalize-with-words-of-worship-s-gain-for-an-archive-draw`,
  `firesong-and-sunspeaker-credits-revitalize-with-words-of-worship-s-gain-ahead-of-an-archive`,
  `firesong-and-sunspeaker-credits-revitalize-with-words-of-worship-s-gain-for-a-lich-draw`
  and
  `firesong-and-sunspeaker-credits-revitalize-with-words-of-worship-s-gain-for-a-plagiarized-draw`,
  and for draws by
  `unpredictable-cyclone-replaces-a-draw-plagiarize-takes-from-a-cycling-opponent`,
  `unpredictable-cyclone-replaces-each-draw-alhammarret-s-archive-makes-of-a-cycling-draw`,
  `unpredictable-cyclone-replaces-each-draw-phial-of-galadriel-makes-of-a-cycling-draw`,
  `unpredictable-cyclone-replaces-the-draws-blood-scrivener-makes-of-a-phial-of-galadriel-draw`
  and
  `unpredictable-cyclone-replaces-the-draw-alms-collector-leaves-of-phial-of-galadriel-s-two`,
  and for sacrifices by
  `tamiyo-collector-of-tales-lets-a-gorger-wurm-an-opponent-exhumes-devour`
  and
  `tamiyo-collector-of-tales-lets-heart-of-yavimaya-sacrifice-a-forest-under-omen-machine`,
  and for shuffles by
  `widespread-panic-triggers-for-a-darksteel-colossus-an-opponent-s-edict-shuffles-in`
  and
  `widespread-panic-ignores-an-opponent-s-blink-don-t-blink-turns-into-a-shuffle`.
- **Issue**: #5810, #10296, #10402, #10529, #10530, #10534, #10535, #15592, #15637, #15980.
