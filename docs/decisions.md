# Decisions

Every behaviour parun commits to that nothing official forces: a question the
CR leaves undefined, ambiguous, or open to more than one reading, and no
Gatherer ruling or erratum settles. Each entry records the reading chosen so
nobody re-derives it, possibly differently, and names the rules it rests on so
a new CR can be checked against it.

An entry is owed whenever a change picks such a reading, and only when both
hold: the readings are observable, giving different game states or different
legal choices on a board printed cards can build, and nothing official picks
one. It lands in the same PR as the code, and the code site cites it by heading.
Four things are not entries: a reading the CR or an official ruling forces, whose
code site cites that rule or ruling; an implementation choice no legal board can
tell apart from the alternative; a reading only a synthetic card can observe,
which goes in `docs/synthetic-readings.md`; and an elision, which is a known gap
with an issue rather than a settled answer.

When `data/comprehensive-rules.txt` is updated, or a ruling lands on a question
here, re-read each entry against the new text. An entry it decides is either
confirmed, and dropped from here, or contradicted, and filed as
`rules-correctness`.

Each entry gives:

- **Question**: what the rules leave open.
- **Rules**: the CR rules read, and the CR date they were read against.
- **Decision**: the reading parun takes.
- **Rejected**: the other readings, and why each lost.
- **Site**: the code that implements it, and the test that proves it.
- **Issue**: where it was decided.

Entries are ordered by the first rule each cites.

## The format of a game whose lists' headers disagree

- **Question**: With no format asked for, a game between two deck lists is
  under the format their "Format:" headers name. Which, when they name two?
- **Rules**: CR 100.2, 100.2a, 100.2b; CR of 2026-11-06.
- **Decision**: Neither: the game is refused before it starts, naming each
  list's format, until one is asked for. A list with no header is checked
  against the format the other's names.
- **Rejected**: Either list's, which picks the construction rules for both
  players on one's say; no format, which silently drops a companion condition
  both decks were built for (Yorion, Sky Nomad).
- **Site**: `Parun.Play.Command.gameFormat`. Proved by `Parun.LegalitySpec`'s
  "parun play refuses lists whose headers name different formats".
- **Issue**: #6724.

## A deck-size companion in a game under no format

- **Question**: Yorion, Sky Nomad's condition counts the starting deck against
  "the minimum deck size". A game started under no format's construction
  rules has none. Is the condition met?
- **Rules**: CR 100.2a, 100.2b, 702.139a, 903.5a, 903.12d; CR of 2026-11-06.
- **Decision**: No: with no format there is no minimum to count from, so the
  condition is unmet and the card is never offered.
- **Rejected**: A minimum of zero, which offers Yorion to a twenty-card deck
  no format allows; constructed's sixty as a default, which guesses a format
  the game did not name.
- **Site**: `Parun.Engine.Companion.fulfilled`. Proved by `Parun.CompanionSpec`'s
  "CR 100.2 a game under no format has no minimum, so Yorion is never
  revealed".
- **Issue**: #3261.

## What a creature an effect makes block may block

- **Question**: "You may have it block an attacking creature of your choice"
  (False Orders). It is no declaration, so which attackers may be chosen: any,
  or only those it could block? And may a tapped creature block?
- **Rules**: CR 101.2, 506.4b, 509.1a, 509.1b, 509.4b, 702.111b; CR of
  2026-11-06. The card's one ruling is silent.
- **Decision**: Only attackers it could block: it must be untapped and free
  of a "can't block", the pair must pass CR 509.1b's restrictions (flying),
  the attacker's blockers once it joins them must pass the set-shaped ones
  (menace, Charging Rhino), and the attacker must be attacking its
  controller, a planeswalker they control or a battle they protect. Sorrow's
  Path's printed "could block" is the pairwise half of the same gate; an
  exchange keeps every attacker's blocker count, so the set-shaped half
  cannot bite there. General Jarkeld's printed "could be blocked by all
  creatures that the other is blocked by" is the whole gate, asked of each
  target's blockers after the switch.
- **Rejected**: Any attacker, reading CR 509.4b's exemption as the rule for
  every road that is not a declaration: CR 101.2 lets a "can't" beat an
  effect that directs a block, and CR 509.4b is stated for one road only.
  Asking only the pairwise restrictions: menace and "can't be blocked by more
  than one creature" are "can't"s too. Allowing a tapped creature, which CR
  506.4b lets stay blocking but nothing lets begin to block.
- **Site**: `Parun.Engine.Combat`'s `blockAttacker` and `switchBlockers`.
  `data/scenarios/combat-cost/`'s
  `cr-509-1b-a-switch-that-would-leave-charging-rhino-blocked-by-two-moves-nobody.json`
  and
  `cr-702-111b-a-switch-that-would-leave-a-menace-attacker-blocked-by-one-moves-nobody.json`;
  `data/scenarios/false-orders/`'s
  `cr-509-3a-false-orders-has-its-target-block-an-attacker-it-could-block.json`,
  `cr-509-1b-false-orders-never-has-its-target-block-charging-rhino-as-a-second-blocker.json`,
  `cr-509-1b-false-orders-never-has-its-target-block-a-menace-attacker-alone.json`
  and `cr-509-1a-false-orders-never-has-a-tapped-target-block.json`.
- **Issue**: #5005.

## Where a player's event team comes from

- **Question**: Now THIS Is Aether Racing does one thing for a player on Team
  Cloudspire and another for one on Team Speed Demons. The CR never mentions
  these teams, and Scryfall lists no rulings. Where does a player's team come
  from, and what does a player on neither get?
- **Rules**: CR 102.3, 808.1 (a different team: a seating within one game),
  601.2c; CR of 2026-11-06.
- **Decision**: A pregame setting per player, fixed before the game and never
  changed in it: a scenario seat's `eventTeam`, held as `Player.eventTeam`,
  which a restart and a subgame keep. A player on no team gets neither
  paragraph. Either way the spell has its target, since CR 601.2c drops one
  only for a cost or mode chosen.
- **Rejected**: A deck property: Winter's Demonmech's "you can't include this
  card in your deck if you're on Team Cloudspire" puts the team ahead of the
  deck. A game-wide setting (`GameSettings`): the teams are a player's, and
  two players in one game may be on different ones.
- **Site**: `Parun.Types.Quantity.OnEventTeam`, read in
  `Parun.Engine.Quantity`, proved by the scenarios
  `now-this-is-aether-racing-deals-3-damage-for-team-cloudspire` and
  `now-this-is-aether-racing-exiles-two-to-play-for-team-speed-demons`.
- **Issue**: #5304.

## Who is the active player while a turn is skipped

- **Question**: CR 733.3 has the active player break a fragmented loop, and CR
  102.1 makes that the player whose turn it is. Two tapped Time Vaults can skip
  every turn in a row, with no turn under way. Who is the active player then?
- **Rules**: CR 102.1, 500.11, 614.10, 733.3; CR of 2026-11-06. Time Vault's
  rulings don't say.
- **Decision**: The player whose turn last ended, until another turn begins.
- **Rejected**: The player whose turn is being skipped: a skipped turn never
  begins (CR 500.11), so it is never theirs. Turn order from the starting
  player (CR 103.1): it ignores where the game has got to.
- **Site**: `Parun.Engine.Event.Core`'s `PhaseR` arm for `MaySkipFor`, proved by the
  scenario `cr-733-3-two-time-vaults-skipping-each-turn-loop-and-alice-breaks-it`.
- **Issue**: #6204.

## What "since your last turn ended" spans before your first turn

- **Question**: Premature Burial targets a creature "that entered since your
  last turn ended". Which creatures qualify for a player who has had no turn
  yet?
- **Rules**: CR 102.1, 400.7, 608.2i; CR of 2026-11-06. Scryfall lists no
  rulings for the card.
- **Decision**: Every creature, whenever it entered: a window whose opening
  never happened excludes nothing.
- **Rejected**: No creature, reading a missing last turn as an empty window:
  it leaves the card without a target on a board where every creature arrived
  after the player's previous turn would have ended, had there been one.
- **Site**: `Parun.Engine.Game.arrivalSinceOwnLastTurn`, proved by the
  scenario `premature-burial-takes-a-creature-that-entered-before-alice-s-first-turn`.
  `Parun.Engine.Game.turnLog`'s `SinceOwnLastTurn` reads the same way
  (Marchesa, Resolute Monarch's "since your last turn").
- **Issue**: #7285.

## Whether a mulligan-time action can be repeated before declaring

- **Question**: CR 103.5b ends "If the player performs the action, they then
  declare". May a player take another such action first?
- **Rules**: CR 103.5, 103.5b; CR of 2026-11-06.
- **Decision**: Yes, until they decline. Each moment before the declaration is
  still "a time they would declare".
- **Rejected**: One action per declaration: "then" orders the declaration after
  the action without saying nothing may come between. Serum Powder's rulings
  and No-Regrets Egret's reminder text fit either reading.
- **Site**: `Parun.Engine.Mulligan.handWindow`, proved by
  `Parun.MulliganSpec`'s "CR 103.5b: an action that leaves its card in hand is
  offered again".
- **Issue**: none.

## Whether an added draw step on the first turn is skipped

- **Question**: CR 103.8a skips "the draw step" of the starting player's first
  turn. Is a draw step an effect adds to that turn (Sphinx of the Second Sun)
  skipped too?
- **Rules**: CR 103.8a, 500.8, 500.11, 501.1; CR of 2026-11-06.
- **Decision**: Yes: every draw step of that turn is skipped.
- **Rejected**: Only the turn's first draw step, which reads "the" as naming one
  step by position, though the rule names it only by the turn it is in. The
  card's rulings do not reach the first turn.
- **Site**: `Parun.Engine.Engine.skipsDraw`, proved by the scenario
  "CR 103.8a: the starting player skips the draw step Sphinx of the Second Sun
  adds to their first turn too".
- **Issue**: #4782.

## What a game does at a host limit

- **Question**: A loop with an optional action never ends by itself (CR
  104.4b), and nothing in the CR bounds how large a board may grow. Once a
  game holds as many objects as its host allows (`Parun.Types.Limits`), what
  happens?
- **Rules**: CR 104.4b, 117.1, 733.1b; CR of 2026-11-06.
- **Decision**: A player with priority is offered only Pass until the game
  holds fewer objects. Nothing already begun is stopped: a spell or ability
  resolves, triggers trigger and state-based actions are checked, so the game
  may overshoot the limit by what one action sets off. Conceding (CR 104.3a)
  and every choice outside the priority menu, combat's included, stay open.
- **Rejected**: (a) Ending the game, as a draw or with no result, at the
  limit: the players' game is taken from them where refusing one action would
  do. (b) Stopping an action, a resolution or a state-based action check
  halfway: it leaves a state no rule describes. (c) Refusing only actions that
  could add objects: which ones can is the open half's to say, and no
  classification answers it today.
- **Site**: `Parun.Engine.Limit.offered`, read by
  `Parun.Engine.Engine.priorityDecision`; proved by `Parun.LimitSpec`'s "a
  player at the object limit is offered only Pass, so a loop they would repeat
  forever stops there".
- **Issue**: #9339.

## A rider ability regained from one granter stays spent

- **Question**: A permanent loses a "triggers only once each turn" or "activate
  only once" ability a granter gave it, then gets it back from the SAME granter
  (Well Rested moved off and back by Aura Graft). Is it a new ability, unspent?
  The rulings on Tyvar the Bellicose, Dionus and Cursed Wombat settle only a
  new granter's grant, and only for a triggered ability.
- **Rules**: CR 113.2c, 400.7, 602.5b, 613.7e; CR of 2026-11-06.
- **Decision**: The same ability, still spent: a grant is named for its
  granter object (`Binding.acquiredFrom`), not for its timestamp. A new
  granter, including one that left and returned (CR 400.7), gives a new
  ability. The activated side reads the same, CR 113.2c being all that speaks
  to it.
- **Rejected**: A new ability on each re-grant, keyed by the grant's
  timestamp: CR 613.7e re-stamps a moved Aura without changing which object
  grants, and the rulings speak of the granting object.
- **Site**: `Parun.Engine.Projection`'s `GainAbility` arm;
  `data/scenarios/well-rested-moved-back-by-aura-graft-stays-spent.json`
  proves it.
- **Issue**: #4627.

## Whether Chorus of the Conclave's counters need Chorus as the creature enters

- **Question**: Chorus of the Conclave's static ability lets its controller pay
  any amount of mana as they cast a creature spell; "If you do, that creature
  enters with that many additional +1/+1 counters on it." If Chorus leaves the
  battlefield after the cast and before the creature enters, does it still get
  the counters?
- **Rules**: CR 601.2f, 601.2h, 611.3a, 614.1d; Chorus of the Conclave's
  rulings of 2005-10-01; CR of 2026-11-06.
- **Decision**: Yes. The counters are the payoff of the cost the caster paid,
  fixed as it is paid: the ruling has the ability apply to creature spells
  "only as they're being cast", so the replacement is created then and names
  the spell, as Guildmages' Forum's mana rider's is.
- **Rejected**: A replacement the static ability generates only while Chorus
  is on the battlefield (CR 611.3a), so a Chorus removed in response leaves
  the mana paid for nothing. The "If you do" links the counters to the
  payment, not to the source's presence, and no ruling withdraws them.
- **Site**: `Parun.Engine.Cast.installAdditionEntries`; the scenario
  `chorus-of-the-conclave-leaving-after-the-cast-still-gives-the-paid-counters`.
- **Issue**: #11867.

## Whether two "an additional time" grants stack

- **Question**: Wonder Man, Hollywood Hero lets each power-up ability of
  permanents you control be activated "an additional time". Under two such
  grants (Wonder Man and a nonlegendary Spark Double copying him), is a
  power-up ability activatable twice or three times? The card has no rulings.
- **Rules**: CR 602.5b, 702.193a; CR of 2026-11-06.
- **Decision**: Three times: each grant adds one activation to CR 702.193a's
  "only once", as each The Chain Veil resolution adds one per its rulings.
- **Rejected**: Twice, reading the grant as setting the limit, as Birgi's
  "twice rather than once" does per Oath of Teferi's ruling: Wonder Man's text
  states an increment, not a total.
- **Site**: `Parun.Engine.ActivationRestriction.relaxedBy`, proved by
  `data/scenarios/wonder-man-hollywood-hero-and-a-spark-double-copy-let-his-power-up-activate-three-times.json`.
- **Issue**: #6784.

## Whether a Chain Veil grant adds to a twice-each-turn loyalty grant

- **Question**: Kaito, Dancing Shadow's trigger lets Kaito's loyalty abilities
  be activated "twice this turn rather than only once". If The Chain Veil's
  last ability has also resolved that turn, may they be activated twice or
  three times? Neither card's rulings say.
- **Rules**: CR 606.3; CR of 2026-11-06.
- **Decision**: Three times: each Chain Veil resolution adds one activation,
  per its rulings, to whatever count the largest "twice rather than only
  once" grant sets, which Kaito's ruling says does not stack with itself.
- **Rejected**: Twice, the larger of the two counts: the Veil's rulings make
  every resolution one more activation. Four, reading the Veil's "as though
  none of its loyalty abilities have been activated" as forgetting the
  activations made before it under Kaito's count: it makes the total depend
  on the order of the two grants, as the Veil's own rulings' running count
  does not.
- **Site**: `Parun.Engine.Activatable.loyaltyOk`.
- **Issue**: #8775.

## Thick-Skinned Goblin and an echo whose permanent is gone

- **Question**: Thick-Skinned Goblin lets you pay {0} "rather than pay the
  echo cost for permanents you control". When the echo ability resolves after
  its source left the battlefield, is the {0} still offered?
- **Rules**: CR 113.7a, 608.2h, 611.3a, 702.30a; CR of 2026-11-06. The
  Goblin's ruling of 2021-03-19 speaks of "an echo ability of a permanent you
  control" resolving, and does not say when that is read.
- **Decision**: No. The Goblin's static ability applies to what its text
  indicates at the moment (CR 611.3a), and a card in a graveyard is no
  permanent; only the echo cost is offered.
- **Rejected**: Reading the source's last known information (CR 608.2h), under
  which it was a permanent you controlled. CR 608.2h governs what the
  resolving ability's own effect reads of an object, not which objects
  another permanent's static ability describes.
- **Site**: `Parun.Engine.PlayerEffect.alternativeKeywordRows`; the scenario
  `thick-skinned-goblin-offers-no-zero-for-the-echo-of-a-permanent-that-died-in-response`.
- **Issue**: #11932.

## Which objects a cast trigger's "those creatures" names

- **Question**: Storm, Windrider gives flying to "those creatures" a spell you
  cast targets. If the spell's targets change before the trigger resolves
  (Speedball, New Warrior's "choose new targets for that spell"), does it
  read the targets as cast or as they stand at resolution?
- **Rules**: CR 115.1, 115.7, 601.2c, 603.2, 608.2h (CR of 2026-11-06); the
  card has no rulings.
- **Decision**: As cast. "Those creatures" refers back to the trigger event,
  so the trigger records the spell's object targets when it triggers. Zevlor,
  Elturel Exile's "each other opponent" reads the same record, its player
  targets included: other than the opponent targeted as cast, or than the
  controller, as the trigger resolves, of the permanent targeted as cast.
- **Rejected**: As they stand at resolution: CR 608.2h reads current
  information of a specific object, but which objects are meant is fixed by
  the event the ability triggered on, not by a later change to the spell.
- **Site**: `Parun.Engine.Event.Binding.eventBindingsOver`' SpellCast arm,
  binding `Binding.castSpellTargets`. Proved by the scenario
  `storm-windrider-gives-flying-to-the-creatures-the-spell-targeted-as-it-was-cast`.
- **Issue**: #6779.

## Whether a concession restarts the pass count

- **Question**: CR 117.4 resolves the top object once all players pass in
  succession "without taking any actions in between". When a player concedes
  (the priority holder, priority moving on per CR 800.4a, or another player
  while the holder decides), do earlier passes still count?
- **Rules**: CR 117.4, 104.3a, 117.1, 117.3d, 800.4a; the glossary's Pass in
  Succession; CR of 2026-11-06.
- **Decision**: No. The pass set empties, and priority goes to the next seat
  still playing or stays with the holder.
- **Rejected**: Keeping the passes, which the glossary's "each player in the
  game ... opts not to take an action" allows if a concession is no action: it
  can resolve a spell a player would have answered after the board changed.
- **Site**: `Parun.Engine.Engine.priorityDecision`, its two concession arms,
  proved by `Parun.GameSpec`'s "CR 800.4a/117.4 priority after a concede goes
  to the next seat, and the pass cycle restarts" and "CR 104.3a/117.4 a player
  conceding while another holds priority leaves at once, the holder keeping
  priority, and the pass cycle restarts".
- **Issue**: #143.

## Whether a cost paid on resolution is an effect

- **Question**: CR 118.12 makes the "[do something]" of "If [a player] does"
  a cost paid as the spell or ability resolves. Do "if an effect would put
  counters" replacements (CR 614.16) apply to the counters that cost puts?
- **Rules**: CR 118.12, 118.12a, 609.1, 614.16, 701.63a, 122.5; Library of
  Leng's ruling of 2004-10-04 ("costs aren't effects"), Doubling Season's of
  2024-11-08 and B.O.B.'s of 2020-02-29 (activation costs only); CR of
  2026-11-06.
- **Decision**: No. It is a cost and no effect, as for a discard: Doubling
  Season does not double Grub, Notorious Auntie's or Boggart Mischief's
  blight, endure's counter, Goldberry, River-Daughter's move or Sphinx-Bone
  Wand's charge counter. A replacement naming a player (Vorinclex, Monstrous
  Raider) or any counter (Hardened Scales) still applies, and the "[effect]"
  half's tokens are still doubled.
- **Rejected**: An effect, by CR 609.1's broad definition: it equally admits an
  activation cost's result, which the rulings refuse, and needs their "costs
  aren't effects" to stop at costs paid before resolution. Splitting by moment
  (a resolution to hang an effect on): CR 118.12 already names the action a
  cost.
- **Site**: `Parun.Engine.Event.Caused.resolvingCounterCause`, and
  `Parun.Engine.Cost`'s counter-placing arms, proved by the scenarios "CR
  118.12 Doubling Season does not double Grub's blight" and "CR 118.12
  Doubling Season does not double a blight paid as the trigger resolves".
- **Issue**: #4544.

## Whether one instruction naming a recipient twice deals one damage event

- **Question**: Char aimed at its own caster deals 4 and 2 to one player. Is
  that two damage events or one of 6? CR 615.10's per-event floor observes it.
- **Rules**: CR 120.4, 608.2f, 614.5, 615.7, 615.10, 701.14c; adjacent,
  Dragonborn Champion's ruling of 2021-07-23 and Savage Alliance's of
  2016-07-13; CR of 2026-11-06.
- **Decision**: One event per recipient, source and moment; the amounts sum,
  over an instruction's aims and over a whole batch's survivors, since a
  redirect can land two proposals of one source together. A counted redirect
  aimed back at its recipient splits nothing, so a flat bonus such as
  Pyromancer's Gauntlet's applies to the one event once (CR 614.5). Parts
  redirects land on one recipient join before its replacements apply, carrying
  every effect that applied to any part, so the bonus applies once there too,
  but a row its controller may decline: Battletide Alchemist's choice is made
  for each player separately (its ruling), so a part declined or prevented
  for another player brings no answer for this one, and the row asks once on
  the joined event unless already answered there. A part moved alone onto a
  recipient whose damage from that source already settled in the batch joins
  that event too, so the answer given there covers it; onto one that source
  otherwise left unhit, it is the event the row already had its one
  opportunity on (CR 614.5), and nobody is asked. A row an earlier "no", or
  a ceiling an earlier "yes" or prevention used up (Hedron-Field Purists),
  keeps out of a part's offer had its opportunity there, so a part moved on
  from it carries the row as applied. A part moved alone onto a recipient hit
  by that source, whose damage was all moved off before the row was answered
  for it, has no answer there, so it keeps another player's answer as applied
  and nobody is asked, though joined parts there are.
- **Rejected**: Two events, which applies CR 615.10 twice; Savage Alliance's two
  events come from two instructions, which agrees with this. A key without the
  source: combat and fights have several dealers.
- **Site**: `Parun.Engine.Replacement.oneEventPerRecipient`, proved by
  the scenario `cr-120-4-one-sentence-naming-alice-twice-deals-her-one-event-of-6`
  and the scenario
  `harms-way-onto-another-recipient-of-its-source-is-one-event`; absorb's
  ceiling spans the event at `Parun.Engine.Replacement.ceilingLeft`, proved by
  `lymph-sliver-absorbs-1-of-earthquake-once-though-pariah-adds-to-it`;
  CR 615.10's floor at `Parun.Engine.Replacement.floorLeft`, proved by
  `temple-altisaur-lets-1-of-earthquake-through-once-though-pariah-adds-to-it`;
  the redirect aimed back at its recipient at
  `Parun.Engine.Event.Core.chooseAndApply`, proved by the scenarios
  `harms-way-back-onto-its-recipient-takes-pyromancers-gauntlet-once-*`; the
  join before replacements at `Parun.Engine.Event.Deal.settleThreads`, proved by
  `harms-way-twice-onto-one-recipient-takes-pyromancers-gauntlet-once`; the
  declinable row it drops at `Parun.Engine.Replacement.oneThreadPerRecipient`,
  proved by
  `battletide-alchemist-asked-again-for-a-player-whose-unasked-damage-a-move-joins`,
  and on a lone part at `Parun.Engine.Event.Damage.declinable`, proved by
  `battletide-alchemist-declined-for-another-player-gives-no-answer-to-a-part-moved-onto-hers`
  and
  `battletide-alchemist-not-asked-again-for-a-part-moved-onto-an-unhit-player`;
  the earlier "no" or spent ceiling kept as applied at
  `Parun.Engine.Event.Step.freshCandidates`, proved by
  `battletide-alchemist-declined-earlier-stays-applied-to-a-part-moved-onto-an-unhit-player`,
  `battletide-alchemist-exhausted-earlier-stays-applied-to-a-part-moved-onto-an-unhit-player`
  and
  `hedron-field-purists-spent-earlier-stay-applied-to-a-part-moved-onto-an-unhit-creature`,
  and a floor's passage read as no answer at
  `Parun.Engine.Replacement.earlierAnswer`, proved by
  `temple-altisaurs-prevent-all-of-a-part-moved-onto-a-dinosaur-they-let-1-through-to`.
- **Issue**: #2586, #6251, #6267, #11783, #11788, #11791, #11810.

## Whether damage a replacement adds joins a division already owed

- **Question**: Eye for an Eye adds a damage event as it applies, of an amount
  CR 616.1's choices fix. Bob, active, owes a CR 615.7 division over two hits,
  and alice's Eye would add a third. Does his division span it? Lifelink
  observes it. And if alice has a second effect on her event, and so a choice,
  whose question comes first? Harm's Way moving damage onto the shielded
  recipient asks the same.
- **Rules**: CR 101.4, 101.4b, 615.7, 616.1, 616.1f, 805.6; CR of 2026-11-06.
- **Decision**: A row that adds or moves damage and is its event's only effect
  asks no one anything, so it applies first and the division spans what it
  adds or moves. A row beside another effect is its chooser's choice, which
  takes its APNAP turn: earlier seats' questions and CR 616.1 choices come
  first and cannot see what it may add, and whatever of a shield they leave is
  divided afterwards. A player with neither waits, keeping a shield for the
  added damage. A row's "may" (Battletide Alchemist) is its controller's
  question, asked in that seat's turn whoever chooses for the event, unless
  the chooser has a CR 616.1 choice there, which comes first; the answer
  covers damage later joining that event, since the card's ruling makes the
  choice once per player. Under the shared team turns option the active team
  names its players' order (CR 805.6) where it decides which of them waits.
- **Rejected**: Every seat answering first over what exists: bob's shield could
  never meet damage no one had any say in. Every adding row first: bob, the
  nonactive player, would spend a shared shield ahead of alice by a choice
  nothing puts first. Expanding the batch up front: the amount depends on the
  choices. A "may" asked again for damage joining its event: two answers on
  one event. Holding a "may" back until nothing more can join: a later seat's
  choice would come first.
- **Site**: `Parun.Engine.Event.Damage.settlesFirst` and `settlingSeat`, proved by the scenarios
  `eye-for-an-eye-damage-back-joins-a-division-over-two-hits`,
  `eye-for-an-eye-waits-its-apnap-turn-behind-a-shared-shield` and
  `eye-for-an-eye-waits-behind-an-earlier-seats-own-choice`; for a move,
  `harms-way-onto-a-shielded-creature-joins-the-shields-division` and
  `harms-way-onto-a-shielded-player-joins-a-division-already-owed`; for a
  row its chooser may decline,
  `battletide-alchemist-asks-its-active-controller-before-a-later-seat-moves-damage`,
  `battletide-alchemist-asks-its-active-controller-before-a-later-seat-divides-a-shield`
  (the division asked in its seat's turn, at `Parun.Engine.Replacement.orderBatch`),
  `battletide-alchemist-on-another-player-s-damage-waits-behind-an-earlier-seat`
  and `battletide-alchemist-on-another-player-s-damage-asks-in-its-controller-s-seat`,
  its answer covering what joins at `Parun.Engine.Replacement.earlierAnswer`,
  proved by `battletide-alchemist-asks-once-per-player-though-more-damage-joins-hers`
  and `battletide-alchemist-declined-once-stays-declined-for-more-damage-joining-it`;
  for a team, the `cr-805-6` damage-choice pair in `data/scenarios/team`,
  `cr-805-6-damage-a-teammate-s-own-battletide-alchemist-raises-the-order` and
  `cr-805-6-damage-a-teammate-s-alchemist-on-an-opponent-s-damage-raises-the-order`.
- **Issue**: #5991, #6047, #9273, #11775, #11780, #11783.

## Which seat's simultaneous as-enters effects apply first

- **Question**: Alice's Ixidron and bob's Clone enter together with Grizzly
  Bears out. Each entering object has one effect, so neither player has a CR
  616.1 choice. Does one seat's effect apply first, so the Clone copies a
  face-down 2/2 or face-up Bears by turn, or are the choices made against the
  board before either applies, so the Clone copies face-up Bears whoever is
  active?
- **Rules**: CR 101.4, 614.1c, 614.12a, 616.1, 616.1g, 805.6; CR of
  2026-11-06. Ixidron's and Clone's rulings say only that neither reaches an
  object entering beside it.
- **Decision**: The seats apply their members' effects in turn, in APNAP
  order, each member's effects run before the next member's entry applies:
  the turn that CR 616.1g's Voice of All example gives one player's two
  entries, and the order "Whether damage a replacement adds joins a division
  already owed" settles lone rows in, since there every row that is its
  event's only effect applies in the batch's APNAP order. The Clone's copy is
  a CR 614.12a choice made as its row applies, not a CR 616.1 choice, so it
  gives the row no turn of its own. Under the shared team turns option the
  active team names its seats' order (CR 805.6).
- **Rejected**: Every choice made over the pre-batch board, then every action
  at once (CR 101.4's "Then the actions happen simultaneously", and CR
  805.6's "Once all choices have been made, the actions happen
  simultaneously"). Neither rule is about replacement effects, and CR 616.1g's
  Voice of All example, whose two choices commute, settles no order between
  actions; sequential application is preferred because an as-enters action
  happens as its effect is applied (CR 614.1c), so the next member's choice
  sees it, and because the damage entry already applies lone rows that way.
  Rows with no question first: whether an as-enters row asks anything
  depends on the effects it runs, where the damage entry's lone row is known
  by its event's shape alone.
- **Site**: `Parun.Engine.Event.Record.orderEntries`, proved by the scenarios "CR
  616.1 / 101.4: Ixidron and a Clone of different players returning together
  on Ixidron's controller's turn apply in APNAP order" and its control, on
  Resolve's move by the two `cr-616-1` Exhume scenarios, and for a team by
  the `cr-805-6` Exhume pair in `data/scenarios/team`.
- **Issue**: #9259, #9265.

## Whether "each creature and each planeswalker" reaches a permanent twice

- **Question**: Magmaquake deals X damage "to each creature without flying
  and each planeswalker". A creature planeswalker without flying is in both
  sets: is it dealt X, or 2X as Char's caster is dealt both amounts?
- **Rules**: CR 120.1, 120.3c, 120.3e, 120.4, 608.2f; CR of 2026-11-06.
- **Decision**: X. One damage instruction over a union of descriptions
  ("each Y and each Z") deals its amount once to each object matching either
  or both; two instructions ("Deal X to each Y. Deal X to each Z.") deal it
  twice. This governs any card dealing one amount to a union of descriptions,
  such as Sarkhan's Unsealing, and any later card of this wording (Storm's
  Wrath, Star of Extinction). No ruling
  forces it; the counting rulings read a union the same way: Asari Captain ("A
  creature that is both a Samurai and a Warrior is only counted once"), Aysen
  Crusader ("A permanent with both creature types is counted only once"),
  Chaotic Backlash and Kithkin Zealot ("Each permanent is counted only once"),
  Royal Decree (once per permanent "even if that permanent meets multiple
  criteria").
- **Rejected**: 2X, one amount per description summed per recipient: Char
  names its recipients by two different amounts, where one amount over a
  union names each member once. War Report's "Each artifact creature on the
  battlefield is counted twice" is the contrast: there two counts are added.
- **Site**: `data/cards/magmaquake.json`, one damage part over an `Or`
  filter. The scenario "CR 120.3c/120.3e: Magmaquake deals a creature
  planeswalker without flying X once, not once per description" proves it on
  a Chandra Nalaar that Liquimetal Coating and March of the Machines animate.
- **Issue**: none.

## How a life floor treats a loss in the same damage event

- **Question**: CR 120.4d's Worship example judges a floor on what the whole event
  leaves, counting a gain. A damage event's results can also include a loss that
  is not damage, as when Tainted Remedy replaces a lifelink gain. Bob at 8 with
  Elderscale Wurm is dealt 5 and loses 2. How much does the damage take?
- **Rules**: CR 119.3, 120.4c, 120.4d; Elderscale Wurm's ruling of 2012-07-01,
  "doesn't affect the loss or payment of life"; Worship's of 2004-10-04; CR of
  2026-11-06.
- **Decision**: The event's other results count first, as the example counts a
  gain, and the damage may take the total no lower than the floor. A total already
  below it takes nothing. Bob ends at 6.
- **Rejected**: 5, flooring the damage alone and then taking the loss, which
  ignores the event's other results as the example does not. 7, flooring the whole
  event, which affects a loss the rulings say it doesn't.
- **Site**: `Parun.Engine.Replacement.breaches` and `Parun.Engine.Event.Core`'s
  `LeaveAtLeast` arm, proved by the scenario
  `cr-120-4c-elderscale-wurm-reads-the-life-before-tainted-remedy-s-loss-from-the-same-damage`.
- **Issue**: #5809.

## How teammates' life floors share one damage event

- **Question**: In Two-Headed Giant the team at 4 is dealt 3 at alice and 1 at
  bob at once, and each controls Worship. Each floor reads the team's total (CR
  810.9a) and the event's other results. Whose loss does the floor cut?
- **Rules**: CR 101.4, 120.4d, 616.1, 805.6, 810.9, 810.9a; CR of 2026-11-06.
- **Decision**: The players settle in APNAP order, each counting a teammate's
  loss as settled if that teammate came first and as proposed if not. Alice's
  3 is cut to 2 and bob loses his 1; the team ends at 1. A lone floor each is
  no CR 616.1 choice, so CR 805.6 asks no team for an order.
- **Rejected**: Each floor against the other's proposed loss alone, which cuts
  alice's 3 to 2 and bob's 1 to 0 and leaves the team at 2, above the floor
  neither Worship needed. Asking the team the order: no player has a choice
  to make.
- **Site**: `Parun.Engine.Damage.processDamage`, proved by the scenario
  `cr-120-4d-two-teammates-worships-settle-in-seat-order`.
- **Issue**: #9254.

## Whether a lifelink gain's replacement loss joins the damage's loss

- **Question**: Alice controls Ob Nixilis, Captive Kingpin, Exquisite Blood and
  Tainted Remedy. In one combat damage step bob is dealt 1 and his lifelinker
  deals 1, so he loses 1 to the damage and 1 in place of the gain. One loss of
  2, or two of 1?
- **Rules**: CR 119.3, 120.3f, 120.4d, 614.6; CR of 2026-11-06. Ob
  Nixilis's ruling (2023-05-12) totals combat damage and says nothing of a loss
  that is no damage.
- **Decision**: Two. The loss Tainted Remedy makes happens in the gain's place
  (CR 614.6), a life change of its own beside the damage's. It is still a
  result of the damage event for a floor's read: "How a life floor treats a
  loss in the same damage event". Exquisite Blood triggers twice and Ob
  Nixilis sees bob lose exactly 1.
- **Rejected**: One loss of 2, summing every loss a player takes in the step,
  which also leaves Exquisite Blood seeing two.
- **Site**: `Parun.Engine.Event.Match`'s `LifeChanges` arm, proved by the
  scenario
  `cr-702-15e-tainted-remedy-s-loss-of-a-lifelink-gain-is-its-own-exactly-1-for-ob-nixilis`.
- **Issue**: #9254.

## How much life a replaced payment pays

- **Question**: Alice controls Font of Agonies and pays 2 life on Bob's turn
  while he controls Bloodletter of Aclazotz, so she loses 4. Does Font count
  the 2 the cost charged or the 4 she lost?
- **Rules**: CR 119.4, 614.1, 614.6; CR of 2026-11-06. No ruling.
- **Decision**: The 4. CR 119.4 calls paying life losing that much life, and
  the payment's loss event is the one the replacement modified. Ashiok, Wicked
  Manipulator's ruling ("You can't choose to pay life instead of exiling
  cards") reads a payment replaced away as no life paid, which the same rule
  gives.
- **Rejected**: The 2 the cost charged, which would separate a payment's
  amount from the loss CR 119.4 says it is.
- **Site**: `Parun.Engine.Event.Core.payLife`, proved by the scenario
  `font-of-agonies-counts-the-doubled-loss-bloodletter-of-aclazotz-makes-of-a-payment`.
- **Issue**: #10424.

## Whether infect and toxic from one source give poison once

- **Question**: CR 120.3b and 702.164c each give poison counters for one source's
  damage to a player. Tainted Strike on a toxic creature gives both. Is that one
  placement of the sum, or two?
- **Rules**: CR 120.3b, 120.3g, 702.164c, 616.1; CR of 2026-11-06.
- **Decision**: One placement of the sum.
- **Rejected**: Two placements, a CR 616.1 loop each, which under an opponent's
  Vorinclex, Monstrous Raider halves 3 infect and 1 toxic to 1 rather than 2.
  Neither rule says.
- **Site**: `Parun.Engine.Damage`'s `counterResults`. `Parun.DamageSpec`'s "CR
  120.3b/120.3g infect and toxic stack: poison is amount plus N, and no life is
  lost" proves the sum; no test tells one placement from two.
- **Issue**: none.

## Whether a card a restart leaves in exile keeps its stickers

- **Question**: CR 728.5 exempts a card from the restart, so it never moves and
  CR 123.5 has nothing to say. Karn Liberated's ruling has it that no action
  taken in the restarted game applies to the new one, and putting on a sticker
  was one.
- **Rules**: CR 123.5, 728.1, 728.5; Karn Liberated's ruling, "No actions taken
  in the game that was restarted apply to the new game"; adjacent, Tug of War's
  ruling of 2022-10-07, "removes all stickers from it", on a commander going
  into a subgame; CR of 2026-11-06.
- **Decision**: It keeps them. It stays the same object, as its CR 728.4 "those
  cards" read needs. Every other card's stickers come off.
- **Rejected**: it loses them under the ruling, whose example is an effect
  carrying over rather than a change to a card that stays where it was.
- **Site**: `Parun.Engine.Setup.restartGame`, proved by `Parun.StickerSpec`'s
  "CR 728.5/123.2c a card left in exile keeps its stickers, one off an undrawn
  sheet still applying and one off a drawn sheet still used".
- **Issue**: #4887.

## Where a name sticker's word goes in an object with several names

- **Question**: CR 123.6b speaks of one name, but a split card off the stack and
  a creature with Spy Kit have several, which may differ in length.
- **Rules**: CR 123.6b, 123.6c, 612.7, 709.4; It Came from Planet Glurg's ruling
  of 2022-10-07, "it looks at all its names ... it has six words in its name";
  Solaflora's of 2022-10-07 is per position and does not settle this; CR of
  2026-11-06.
- **Decision**: One position, offered up to the longest name's word count, and
  the word goes into every name: after that many words, or at the end of a
  shorter name as CR 123.6c has it.
- **Rejected**: one position per name, since CR 123.6b has the controller choose
  one position and a Spy Kit host's names cannot be asked one by one; capping at
  the shortest name, which refuses positions CR 123.6b allows in a longer one;
  the names as one concatenated list, which CR 123.6b's position in a name does
  not describe. Offering up to the total word count, as CR 123.6b's "any number
  of the other words that are currently in its name" reads under Glurg's ruling,
  was not taken; the cap refuses those positions, which shows only if a name
  later lengthens (CR 123.6c).
- **Site**: `Parun.Engine.Sticker.namePosition` and
  `Parun.Engine.Projection.applyModification`'s `InsertNameWords` arm, proved by
  `Parun.StickerSpec`'s "CR 123.6b/612.7 positions run to the longest name and a
  shorter name takes the word at its end".
- **Issue**: #4901.

## Who orders the cards a cost puts on the bottom of a library

- **Question**: Gurzigost's upkeep cost puts two cards from your graveyard on
  the bottom of your library. CR 401.4 lets the owner arrange cards that an
  effect puts in one position, but a cost is no effect. In what order do they
  go?
- **Rules**: CR 401.4, 118.12, 118.12a; Library of Leng's ruling of 2004-10-04
  ("costs aren't effects"); Gurzigost's rulings don't say; CR of 2026-11-06.
- **Decision**: CR 401.4's order: the owner, who is also the payer, arranges
  them.
- **Rejected**: an order the engine fixes, such as the graveyard's or the
  choosing order: no rule picks one, so it would make the player's choice.
- **Site**: `Parun.Engine.Cost`'s `payPayable` arm for
  `MoveCardsFromGraveyard`, proved by the scenario
  `gurzigost-puts-two-graveyard-cards-on-the-bottom-of-your-library-to-stay`.
- **Issue**: #5472.

## Whether a library's held-back top card is its top card

- **Question**: CR 401.5 holds back a library's new top card while a spell is
  cast, an ability activated or a special action taken: it isn't revealed and
  can't be looked at. Does Vampire Nocturnus' "the top card of your library is
  black" read it meanwhile?
- **Rules**: CR 401.5, 601.2i; Vampire Nocturnus' ruling, the new top card
  "won't be revealed until you finish doing so"; adjacent, Conspicuous Snoop's
  ruling of 2020-06-23; CR of 2026-11-06.
- **Decision**: No. Until the window closes the library has no top card to any
  Scope position read, as Snoop has no ability of it.
- **Rejected**: the live top card, which would let a payment read power or
  flying off a card nobody may see, and Snoop's ruling refuses the like.
- **Site**: `Parun.Engine.Game.atPosition` through `Game.shownTop`, proved by
  `Parun.CastSpec`'s "Vampire Nocturnus reads no top card the cast itself
  exposed"; `Parun.Engine.SourceContext.framedWith`'s library-top pool
  (Skybreen) reads `Game.shownTop` too.
- **Issue**: #6408.

## Whether a reversed cast turns a face-down card back down

- **Question**: CR 406.3a turns a face-down exiled card up "just before" the
  announcement. Does CR 734.1 undo that when the cast is reversed?
- **Rules**: CR 406.3a, 601.2, 734.1; CR of 2026-11-06.
- **Decision**: No. The turn precedes the action reversed, so the card stays up,
  and Riftsweeper may now target it.
- **Rejected**: Turning it back down, because CR 734.1's list of the irreversible
  omits it. The 2026-11-04 audit preferred this, moderate confidence, on that
  closed list.
- **Site**: `Parun.Engine.Cast.castSpellWith`, the `turnedUpForPlay` step ahead of
  `before`. No test names it.
- **Issue**: none.

## Whether a mana ability that would remove Karn's Sylex reopens the life route

- **Question**: Alice controls Karn's Sylex and Krark-Clan Ironworks, with
  Mutagenic Growth in hand and no green source. She could announce the {G/P}
  life route, sacrifice the Sylex to the Ironworks in the mana window, and pay
  2 life with nothing forbidding it. Is that cast offered?
- **Rules**: CR 119.4b, 601.2b, 601.2g, 601.2h; Karn's Sylex's 2022-09-09
  ruling, a spell whose cost requires paying life can't be cast; CR of
  2026-11-06.
- **Decision**: No. The prohibition is read on the board as the cast is
  proposed, so the life route is not offered; CR 601.2h's payment reads it
  again on the board the window left.
- **Rejected**: offering every route some mana-window sequence could clear.
  CR 601.2h reads the prohibition only at payment, but the ruling says the
  spell can't be cast, and the offer would have to search the window's
  activations for one that removes the source.
- **Site**: `Parun.Engine.Mana.canPayCommittingGiven`'s
  `PlayerEffect.prohibitsPayingLife` guard; the scenario
  `cant-pay-life/cr-601-2b-karn-s-sylex-a-mana-ability-could-sacrifice-leaves-mutagenic-growth-uncastable`.
- **Issue**: #8908.

## Whether a card outside a narrowed search can be cast while searching

- **Question**: Aven Mindcensor has an opponent search only the top four cards
  of their library. May that player cast a Panglacial Wurm lying below them?
- **Rules**: CR 601.3, 400.2, 701.23a, 701.23f; Aven Mindcensor's ruling of
  2021-03-19, the other cards can't be looked at; CR of 2026-11-06.
- **Decision**: No. The Wurm is offered only among the cards being searched.
- **Rejected**: Anywhere in the library, on the Wurm's unqualified "from your
  library": the player would cast a card of a hidden zone they are not looking
  at, so nothing shows the card they move is the Wurm.
- **Site**: `Parun.Engine.Cast.castableWhileSearching`'s `portion`. Proved by
  the scenario
  `aven-mindcensor-keeps-panglacial-wurm-below-the-top-four-from-being-cast`.
- **Issue**: #4342.

## How many copies Discord, Lord of Disharmony's permission casts

- **Question**: "Until your next end step, you may cast a copy of a spell with
  that name". One copy over the duration, or any number of them?
- **Rules**: CR 601.3, 611.2a, 707.12, 707.12a; Scryfall lists no ruling; CR
  of 2026-11-06.
- **Decision**: One. The cast spends the permission.
- **Rejected**: Any number until the duration ends. The sentence names "a
  copy" and its rider "a spell", where CR 707.12a's repeated choice is for an
  effect that creates multiple copies; and each further cast would copy the
  ability again, a loop the card's own "if you cast a spell this way" would
  not need to bound.
- **Site**: `Parun.Engine.Event.Move.castFromOutside`'s `spendRow`. Proved by the
  scenario
  `cr-601-3-discord-s-permission-outlives-it-is-spent-by-one-cast-and-copies-nothing-once-it-has`.
- **Issue**: #5303.

## What Hotel of Fears' "another creature" excludes

- **Question**: Hotel of Fears' chaos ability puts counters on "target
  creature you control" and then has you "sacrifice another creature". Its
  source is a plane, never a creature: is "another" other than the target, or
  vacuous, letting the target be sacrificed?
- **Rules**: CR 701.21a, 901.6; the card has no ruling; CR of 2026-11-06.
- **Decision**: Other than the target: the sentence's only other creature is
  the one it just named.
- **Rejected**: Reading "another" against the source, which a plane can never
  match, so the word would say nothing and the target could be the
  sacrifice.
- **Site**: `data/cards/hotel-of-fears.json`'s `Not (IsBound "target")`;
  `data/scenarios/planechase/hotel-of-fears-chaos-counts-devotion-to-the-chosen-colour-then-sacrifices-another-creature.json`.
- **Issue**: #10015.

## Whether a search printed over a portion of a library searches that library

- **Question**: Assemble the Team says "search the top third of your library".
  Is that a search of the library, for an ability that triggers on one, a
  prohibition of one, or a replacement of one?
- **Rules**: CR 701.23a, 701.23f; CR of 2026-11-06. The card is digital-only
  and has no ruling.
- **Decision**: Yes. Ob Nixilis, Unshackled triggers, Leonin Arbiter stops it,
  Aven Mindcensor replaces it, and Panglacial Wurm may be cast from the
  portion.
- **Rejected**: No, the portion being no zone: CR 701.23f keeps a search
  replaced with one of a portion a search of the library, and a printed
  portion is the same look at the same cards.
- **Site**: `Parun.Engine.Resolve.Arms.Damage.search`'s `printedTop`, which
  narrows `portion` and nothing else. Proved by the scenario
  `assemble-the-team-s-search-of-a-top-third-is-a-search-of-the-library`.
- **Issue**: #7326.

## What a replaced search leaves of a search printed over a portion

- **Question**: Aven Mindcensor replaces an opponent's search of a library
  with one of its top four cards. What does that opponent's Assemble the Team
  search, when the top third is more than four cards, or fewer?
- **Rules**: CR 614.1a, 614.6, 701.23f; CR of 2026-11-06.
- **Decision**: The lesser of the two: the top four where the third is more,
  the top third where it is fewer.
- **Rejected**: Always the top four, on the replacement's own words: fewer
  than four in the top third would have Aven Mindcensor show its opponent
  more of the library. Always the top third, the search being of no whole
  library: the entry above.
- **Site**: `Parun.Engine.Resolve.Arms.Damage.search`'s `portion`. Proved by
  the scenarios
  `aven-mindcensor-narrows-assemble-the-team-s-top-third-to-the-top-four` and
  `aven-mindcensor-leaves-assemble-the-team-s-top-third-of-three-at-three`.
- **Issue**: #7326.

## Whether a player with an empty library clashes

- **Question**: To clash, a player reveals the top card of their library. Has
  a player with no library card clashed, so that Entangling Trap's "whenever
  you clash" triggers?
- **Rules**: CR 701.30a-d, 609.3, 701.22d, 701.25d, 701.44b; CR of
  2026-11-06. No clash card has a ruling on an empty library.
- **Decision**: Yes. CR 701.30b instructs both players to clash, and CR 609.3
  does as much of it as possible; the player reveals nothing, so wins nothing
  (CR 701.30d), but still clashed. Scry, surveil and explore each state that
  they happen "even if some or all of those actions were impossible".
- **Rejected**: No, nothing being revealed: it reads "reveal" as the whole of
  the action, where those three siblings say the opposite, and only scry 0 and
  surveil 0 (CR 701.22b, 701.25c) are carved out as no event.
- **Site**: `Parun.Engine.Resolve.Common.clash`'s final `forM_ clashers`. Proved
  by the scenario
  `cr-701-30b-a-player-with-an-empty-library-still-clashes-and-nobody-wins-a-tie`.
- **Issue**: #11832.

## What an additional copy of a spell targets

- **Question**: Twinning Staff makes a copy instruction copy "that many times
  plus an additional time". Where the copying effect states its copies'
  targets (Ivy, Gleeful Spellthief's "the copy targets Ivy"; Precursor
  Golem's "each copy targets a different one of those Golems"), what does the
  additional copy target before the Staff's new-target offer?
- **Rules**: CR 614.1a, 707.10, 707.10c, 707.10d, 707.10e; CR of 2026-11-06.
  Twinning Staff's rulings speak only to the offer.
- **Decision**: The original's targets: the additional copy is one CR 707.10
  makes, copying every decision, and the effect's re-aim names only the copies
  it counts. The Staff's offer then lets the copier keep or change them under
  CR 707.10c.
- **Rejected**: The effect's stated target for the additional copy too: the
  Staff adds a copy to the instruction, not one of the effect's own, and
  Precursor Golem's "a different one of those Golems" leaves no Golem for it.
  The readings differ where the original's target is one the copier could not
  choose anew, such as an opponent's hexproof creature.
- **Site**: `Parun.Engine.Resolve.Arms.Objects.copyStackObject`'s
  `additionalCopies`, proved by the scenario
  `twinning-staff-s-additional-copy-of-ivy-s-copy-keeps-the-original-s-target`.
- **Issue**: #4343.

## Who on a winning team takes the ante

- **Question**: CR 407.2 gives the ante to "the winner", but a team win (CR
  104.2c) makes several winners, and CR 805.2's primary player exists only
  under the shared team turns option.
- **Rules**: CR 407.2, 104.2c, 805.2; CR of 2026-11-06.
- **Decision**: The team chooses card by card, and its first seat still
  playing speaks for it. Not asked for a team of one.
- **Rejected**: One winner taking all: CR 407.2's "the winner" has several (CR
  104.2c). The card's owner keeping it.
- **Site**: `Parun.Engine.Ante.payOut`, proved by the scenario "CR 407.2 /
  104.2c the winning team's primary player shares out the ante".
- **Issue**: none.

## What ends a duration until combat on your next turn when it has no combat phase

- **Question**: Brazen Cannonade's "until end of combat on your next turn", when
  False Peace leaves that turn no combat phase. The stated endpoint never comes.
  (With a combat phase, CR 500.5 and 500.5a end it at the first to end, and "your
  next turn" excludes an opponent's.)
- **Rules**: CR 500.5, 500.5a, 500.8, 511.2, 611.2a, 800.4m; CR of 2026-11-06.
- **Decision**: That turn's end: its cleanup step, or after its last step
  where Topsy Turvy puts that step early (the next entry).
- **Rejected**: The point combat would have ended, before the postcombat main.
  Carrying it to a later turn of theirs. CR 800.4m's "neither expire immediately
  nor last indefinitely" is for a departed player only, and Brazen Cannonade's
  rulings of 2022-12-02 are silent.
- **Site**: `Parun.Engine.Expiry`'s `AtEndOfCombatOn` drop arm, proved by
  `Parun.ExpirySpec`'s "CR 500.5a / 500.8 only a combat PHASE of a later turn
  of that player ends it" and "CR 611.2a a next turn with no combat phase
  takes it at its cleanup".
- **Issue**: #525.

## When a duration until the end of a turn whose phases are reversed ends

- **Question**: Topsy Turvy puts a turn's cleanup step second. Reckless
  Impulse's "until the end of your next turn" during that turn: does it end at
  that cleanup step, where CR 514.2 ends "until end of turn" effects, or when
  the turn ends after its beginning phase?
- **Rules**: CR 500.1, 514.2, 611.2a, 725.1f; Topsy Turvy's rulings of
  2020-02-29 are silent. CR of 2026-11-06.
- **Decision**: When the turn ends: at a cleanup step only when nothing but
  cleanup steps follows it, otherwise after the turn's last step. "This turn"
  and "until end of turn" effects still end at the early cleanup step.
- **Rejected**: The early cleanup step, as for "until end of turn": CR 514.2
  names only "until end of turn" and "this turn" effects, and a duration naming
  a turn's end lasts as stated (CR 611.2a) while that turn has phases to take.
- **Site**: `Parun.Engine.Expiry.endsAt`'s `turnEnding`, proved by the
  scenario `reckless-impulse-s-permission-outlasts-the-early-cleanup-step-of-a-reversed-turn`.
- **Issue**: #8635.

## Which draw is the first one drawn in a draw step

- **Question**: Chains of Mephistopheles, Alhammarret's Archive and Orcish
  Bowmasters' trigger except "the first one [they/you] draw in each of
  [their/your] draw steps". When a replacement
  took the drawer's CR 504.1 draw (dredge, a paid Zur's Weirding), is the next draw
  of that step the exempt one?
- **Rules**: CR 504.1, 121.1, 614.6; Chains' rulings of 2004-10-04 and 2007-09-16;
  CR of 2026-11-06.
- **Decision**: No. The exempt draw is the drawer's own CR 504.1 draw, on every
  card with this wording, so a replaced normal draw still uses the exemption up.
- **Rejected**: Counting the cards actually drawn, which the Oracle text, CR 614.6
  and Chains' 2004 ruling all allow: alice dredges her normal draw and Think
  Twice's draw is then the first she draws. It lost to Chains' 2007 ruling, "All
  other draws will be affected", which never mentions a replaced draw and so
  doesn't settle it.
- **Site**: `Parun.Engine.Replacement.matchesPrinted`'s `DrawR` arm, and
  `Parun.Engine.Event.Match`'s `PlayerDrawsNthCard` arm off `Drew.turnBased`.
  The scenarios
  `cr-504-1-chains-of-mephistopheles-takes-alice-s-think-twice-draw-after-she-dredged-her-normal`
  and
  `cr-504-1-orcish-bowmasters-shoots-on-think-twice-after-bob-dredged-his-draw-step-s-draw`
  prove it.
- **Issue**: #4781.

## Bedtime story's lore counter is a turn-based action

- **Question**: Bedtime story (Night of the Flying Merfolk, a Mystery Booster
  2 playtest card) puts the Saga's lore counter on "at the beginning of your
  end step rather than your main phase". No rule names the keyword. Is that
  CR 715.3c's turn-based action moved to the end step, or a triggered
  ability? A trigger uses the stack and can be countered, and its placement
  is a resolving ability's, which Doubling Season doubles (CR 614.16).
- **Rules**: CR 505.4, 513.1, 603.2, 609.1, 614.16, 703.4f, 715.3a, 715.3c
  (CR of 2026-11-06). The card's rulings are the general playtest notes.
- **Decision**: The turn-based action, moved. "Rather than your main phase"
  relocates CR 715.3c's action, as read ahead's reminder "Add one after your
  draw step" restates that same action; the end step gets it as its one
  turn-based action, before priority, and the placement stays `ByRule`.
- **Rejected**: A triggered ability. The words are reminder text for a keyword
  that only modifies CR 715.3c, and nothing in them creates a second ability.
- **Site**: `Parun.Engine.Saga.loreStepOf`, run by
  `Parun.Engine.Engine.runTurnBasedActions`; proved by the scenario
  night-of-the-flying-merfolk-enters-with-no-lore-and-gets-one-at-the-end-step-under-doubling.
- **Issue**: #5290.

## Whose combat phase its controller's next combat phase is after a control change

- **Question**: Sizzling Soloist's target "attacks during its controller's next
  combat phase if able". If that creature changes control after the ability
  resolves and before its controller's combat phase comes, is the window the
  old controller's next combat phase or the new one's?
- **Rules**: CR 506.1, 508.1d, 611.2a; Gideon, Battle-Forged's 2015-06-22
  ruling on "its controller's next turn" and Elvish Hunter's on "its
  controller's next untap step"; CR of 2026-11-06.
- **Decision**: The new controller's: the controller is read as each combat
  phase begins, and the first one beginning on a turn of the creature's
  controller then is the window.
- **Rejected**: Sampling the controller as the ability resolves. Both rulings
  read "its controller" as whoever controls it when the window comes, and
  nothing in the combat-phase wording sets it apart.
- **Site**: `Parun.Engine.Expiry.reachCombatPhase`'s
  `DuringCombatPhaseOfControllerOf` arm, proved by the scenario
  `sizzling-soloist-s-requirement-follows-its-target-to-a-new-controller`.
- **Issue**: #8974.

## Whether a combat phase under way is its controller's next

- **Question**: Sizzling Soloist's target "attacks during its controller's next
  combat phase if able". If the ability resolves after a combat phase of that
  controller's has begun and before attackers are declared (a flash creature
  cast in their beginning of combat step), is the window that combat phase or
  their next one to begin?
- **Rules**: CR 500.11, 506.1, 508.1d, 611.2a; Moment of Silence's 2004-10-04
  ruling, "It must be used before the combat phase starts or it has no
  effect"; Stonehorn Dignitary's 2021-03-19 ruling that one entering during
  combat "won't affect that combat"; CR of 2026-11-06.
- **Decision**: The next one to begin. A combat phase under way as the ability
  resolves is not its controller's next, so declining to attack in it stands.
- **Rejected**: The phase under way, its declare attackers step still ahead.
  Both rulings are on skipping, and a phase that has begun "can't be
  skipped" (Stonehorn's ruling), so neither forces this; but both read "next
  combat phase" as one not yet begun, and nothing sets the attack wording
  apart.
- **Site**: `Parun.Engine.Expiry.arm`'s `NextWindow.CombatPhase` arm, pinned
  by `Parun.Engine.Expiry.reachCombatPhase`, proved by the scenario
  `sizzling-soloist-resolving-in-its-target-s-controller-s-combat-names-his-next-turn-s`.
- **Issue**: #8993.

## The seat of a departed attacker's planeswalker

- **Question**: Mangara, the Diplomat rechecks, as its trigger resolves, how
  many of "those creatures" are attacking you and/or planeswalkers you control.
  Its ruling reads an attacker that has left by "the player or planeswalker they
  were attacking before they left". Is "you control" read of that planeswalker
  as the attacker left, or now, when the planeswalker has since changed
  controllers? Bob attacks alice's planeswalker with two creatures, both die,
  bob takes the planeswalker: a draw, or none? Carol attacks alice with one and
  bob's planeswalker with another, that one dies, alice takes the planeswalker:
  does it make two?
- **Rules**: CR 506.4, 506.4c, 508.1b, 603.4, 608.2h; Mangara's ruling of
  2020-06-23; CR of 2026-11-06.
- **Decision**: As it left. The attacker's last known information is what it
  was attacking under whom, so the first board draws and the second counts one.
- **Rejected**: Now. CR 608.2h gives it a footing, current information of a
  planeswalker still on the battlefield, but only by reading "you control" as a
  question about the planeswalker rather than about the attack. It answers with
  a state no attacker can be in: CR 506.4 ends an attack on a planeswalker whose
  controller changes, so a creature still attacking would read as attacking
  nothing, and one that left a moment earlier would read as attacking the new
  controller, on the second board a player it never attacked.
- **Site**: `Parun.Engine.Count.lastKnownView`, reading
  `Combat.removedDefending`. Proved by the scenarios
  mangara-draws-though-your-planeswalker-is-taken-after-both-of-its-attackers-died
  and
  mangara-counts-a-departed-attackers-planeswalker-under-whoever-controlled-it-as-the-attacker.
- **Issue**: #5890.

## What Jin Sakai's "no other creatures are attacking that player" asks

- **Question**: Jin Sakai, Ghost of Tsushima's intervening "if no other
  creatures are attacking that player", re-checked on resolution: is it CR
  506.6's "attacking a player alone", false once the triggering creature is
  removed from combat, or true of a creature no longer attacking so long as
  nothing else attacks that player?
- **Rules**: CR 506.4, 506.6, 603.4, 608.2a (CR of 2026-11-06); the card has
  no rulings.
- **Decision**: CR 506.6's "attacking a player alone",
  `Filter.IsAttacking (Just AttackersOfItsPlayer)` over the triggering
  creature: "that player" is the player it is attacking, and a creature
  removed from combat attacks no one.
- **Rejected**: The literal negative, under which a creature removed from
  combat (Reconnaissance) before resolution still gains double strike or
  "can't be blocked" for a later combat this turn.
- **Site**: data/cards/jin-sakai-ghost-of-tsushima.json's intervening "if",
  proved by the scenario
  `jin-sakai-ghost-of-tsushima-loses-its-trigger-once-another-creature-attacks-that-player`.
- **Issue**: #6873.

## Whether a myriad token attacks an opponent who is not a defending player

- **Question**: CR 702.116a's token is "attacking that player or a planeswalker
  they control", for each opponent other than defending player. Where CR 506.2a
  has the attacking player choose one defending player, the others are not. CR
  508.4 lets an effect say what a creature attacks, and CR 508.4a speaks of a
  player no longer in the game.
- **Rules**: CR 506.2a, 508.4, 508.4a, 702.116a; Warchief Giant's rulings of
  2015-11-04 are silent; CR of 2026-11-06.
- **Decision**: The token enters, not attacking, by analogy with CR 508.4a.
- **Rejected**: Attacking that player as written: it makes an attack on a player
  CR 506.2a left out of combat.
- **Site**: `Parun.Engine.Keyword`'s `myriad` and
  `Parun.Engine.Combat.putOntoBattlefieldAttacking`'s narrowing. No test yet: the
  myriad tests run under CR 802's option.
- **Issue**: none.

## Who may block a creature attacking nothing

- **Question**: CR 506.4c's creature, its planeswalker or battle removed from
  combat, attacks nothing but "may be blocked". CR 802.4a lets a player block
  only creatures attacking them, their planeswalker or their battle. With
  several defending players, which may block it?
- **Rules**: CR 506.4c, 509.1a, 802.2a, 802.4a, 802.4b; CR of 2026-11-06.
- **Decision**: Only the player it attacked before the removal: the
  planeswalker's controller or the battle's protector, extending CR 802.2a's
  "before it was removed from combat" by analogy.
- **Rejected**: Every defending player: it has no tie to the attack, and CR
  802.4b would then judge each player's block separately, so two players could
  block it at once. Nobody: contradicts CR 506.4c.
- **Site**: `Parun.Engine.Combat.attackersOn`, proved by
  `Parun.PlaneswalkerCombatSpec`'s "CR 802.4a once the planeswalker is gone,
  only ITS controller may block the creature attacking nothing".
- **Issue**: #2899.

## Attacks alone after a sacrificed co-attacker

- **Question**: CR 506.5 and CR 508.3a/508.3d read "declared as an attacker",
  and CR 508.1k makes attacking only a chosen creature still controlled once
  the costs are paid. Is a chosen creature sacrificed to pay a cost to attack
  (Exalted Dragon's land, an Ashnod's Altar under Ghostly Prison) declared? Its
  co-attacker attacks alone, exalted triggers, and "whenever you attack" fires,
  or not.
- **Rules**: CR 506.5, 508.1a, 508.1k, 508.3a, 508.3d, 509.1g; CR of
  2026-11-06.
- **Decision**: No. A creature is declared as an attacker when the declaration
  makes it attacking at CR 508.1k, so it is left out of the count, the
  attack triggers and Combat.declaredAttackers. The blocking side reads CR
  509.1g the same way, the attacker staying blocked by CR 509.1h's own text.
- **Rejected**: Counting every creature chosen at CR 508.1a: a creature that
  never attacked would trigger "whenever a creature attacks" from the
  graveyard and make its co-attacker share an attack it never made.
- **Site**: `Parun.Engine.Combat.attemptAttackDeclaration`'s `survivors`,
  proved by data/scenarios/combat-cost's "CR 506.5 / 508.1k a co-attacker
  sacrificed to Exalted Dragon leaves the Dragon attacking alone".
- **Issue**: #6245.

## Which defending player Cunning Giant attacking nothing reads

- **Question**: With several defending players, whose creature may Cunning Giant
  assign to once the planeswalker or battle it attacked has left combat? CR
  802.2a's sentences name no one for a creature still attacking but attacking
  nothing.
- **Rules**: CR 506.4c, 508.5, 802.2a; CR of 2026-11-06.
- **Decision**: The player it attacked before the removal, as in "Who may block a
  creature attacking nothing".
- **Rejected**: Its controller choosing among all of them, under CR 802.2a's last
  sentence: that has no tie to the attack.
- **Site**: `Parun.Engine.Damage.attackerAssignment`. No test yet.
- **Issue**: #5437.

## Who sends a trampler's excess past a banding blocker

- **Question**: A creature with trample is blocked by a creature with banding. CR
  702.22j gives the defending player the division "among any creatures blocking
  it". May they also assign the excess to what the creature attacks?
- **Rules**: CR 510.1c, 702.19b, 702.22j; CR of 2026-11-06.
- **Decision**: Yes. The defending player makes the whole assignment under CR
  702.19b's thresholds.
- **Rejected**: Blockers only, which is the rule's second sentence and the reminder
  text read as a limit. Thorn Elemental's and Lone Wolf's 2018-04-27 ruling has the
  defending player decide on sending damage past the blockers, which that sentence
  doesn't name either.
- **Site**: `Parun.Engine.Damage`, the `banded` chooser. No test yet: War Elephant
  blocked by Benalish Hero is the board.
- **Issue**: none.

## Whether conjuring a card is a zone change

- **Question**: Alchemy's conjure creates a card in a zone, and no CR rule
  covers it. Is that arrival a zone change, so that a "put into a graveyard
  from anywhere" trigger or a replacement sees a card conjured into a
  graveyard?
- **Rules**: CR 603.6, 111.2, 400.6, 400.11, 400.11c, 603.6a, 603.6c, 616.1;
  no rule names conjure; Toralf's Disciple's rulings of 2024-11-08, which say how
  to represent a conjured card and name no origin; CR of 2026-11-06.
- **Decision**: It is not a zone change. The card is minted straight into the
  zone, the way a wish brings in a card from outside the game. An arrival on
  the battlefield is still an entry, by analogy with a token: it runs the CR
  616.1 loop and the CR 603.6a scan.
- **Rejected**: A zone change, which needs a `from` zone a creation lacks and
  would announce a departure from a zone the card was never in.
- **Site**: `Parun.Engine.Event.Mint.mintCard`, reached from
  `Parun.Engine.Resolve.Arms.Objects`'s `Effect.Conjure` arm, proved by
  `Parun.ConjureSpec`'s "CR 603.6 a conjure into a graveyard is no zone change,
  so a graveyard trigger does not see it".
- **Issue**: #2809.

## Which object a one-time boon's damage comes from

- **Question**: Molten Impact's boon "deals damage". Tenacious Pup's ruling
  says a boon "has no source", and no rule gives a boon characteristics. Is
  the damage Molten Impact's (a red sorcery Torbran, Thane of Red Fell adds 2
  to), or a colorless source's?
- **Rules**: CR 603.7d, 113.7a, 120.1, 120.2b; Tenacious Pup's ruling; Molten
  Impact has no ruling; CR of 2026-11-06.
- **Decision**: The spell's that armed the boon, by its last known
  information: CR 603.7d names that spell the delayed ability's source, and CR
  113.7a lets a gone source still deal damage. The ruling is read as the boon
  living on no object, not as damage with no source.
- **Rejected**: A colorless dealer with no characteristics, an emblem's (CR
  114.3): no rule makes a boon an object, and CR 120.1 has every damage dealt
  by one.
- **Site**: Molten Impact's card data, the default dealer of
  `Parun.Types.DealDamage`; proved by the scenario
  `molten-impact-s-boon-deals-its-damage-as-the-red-sorcery-under-torbran`.
- **Issue**: #9335.

## Whether an ability a merge grafts is still characteristic-defining

- **Question**: CR 702.140e gives a mutated permanent every component's
  abilities. Is a component's characteristic-defining ability, such as
  Tarmogoyf's power and toughness, still one on the merged permanent (layer
  7a), or a plain static ability (layer 7b, in timestamp order)?
- **Rules**: CR 604.3a, 613.2a, 613.4a, 613.4b, 613.7a, 702.140e, 731.2a; CR
  of 2026-11-06.
- **Decision**: It stays characteristic-defining. CR 604.3a(2)'s copy-effect
  clause is read as reaching CR 731.2a's merge, which is a copiable effect
  applied beside copy effects in layer 1a (CR 613.2a); the ability is also
  printed on a card that represents the permanent.
- **Rejected**: A plain static ability, on CR 604.3a(2) naming only a copy
  effect and the card the ability affects. It would apply in layer 7b with
  CR 613.7a's timestamp, so an earlier base-setting effect would lose to it.
  It would also split a grafted P/T ability from a grafted changeling or
  devoid, which parun already treats as characteristic-defining.
- **Site**: `Parun.Engine.Projection.View.withMergedAbilities`, proved by
  `Parun.MutateSpec`'s "CR 702.140e a Cubwarden merged over or under
  Tarmogoyf keeps its power and toughness ability" and fenced by "CR
  604.3a/613.4a Harmonious Archon's 3/3 outranks the Tarmogoyf ability
  merged under a Cubwarden".
- **Issue**: #5323.

## Whether Thieves' Auction offers an Aura with nothing to enchant

- **Question**: Its 2005 ruling keeps a chosen Aura with nothing to enchant in
  exile, choosable again; its 2004 ruling forbids choosing one. May a player
  choose one?
- **Rules**: CR 303.4f, 303.4g; CR of 2026-11-06.
- **Decision**: Yes, on the later and more specific ruling. Choosing one passes
  that player's pick. The auction goes on while an exiled card could enter, so
  only such Auras are left exiled, as that ruling says.
- **Rejected**: Filtering those Auras out, the 2004 ruling, which the 2005 one's
  "can still be chosen by you or another player later" contradicts.
- **Site**: `data/cards/thieves-auction.json`'s chooser filter and repeat
  condition, proved by the scenarios
  `thieves-auction-keeps-an-aura-with-nothing-to-enchant-choosable` and
  `thieves-auction-goes-on-for-an-aura-that-can-enter-and-ends-on-one-that-cannot`.
- **Issue**: #6179.

## Whether a land-subtype setter strips a characteristic-defining ability that applied first

- **Question**: CR 305.7 takes a land's rules-text abilities when an effect
  sets its subtype, in layer 4. A characteristic-defining ability of that land
  also applying in layer 4 has already applied (CR 613.3). Does its effect
  stay?
- **Rules**: CR 305.7, 604.3a, 613.3, 613.6, 613.8a; CR of 2026-11-06. No
  ruling on Stonework Packbeast, Ashaya, Soul of the Wild or Blood Moon covers
  it.
- **Decision**: It stays: the effect had started applying before the ability
  was removed, the reading CR 613.6 gives an effect spanning layers and the
  engine already gives an ability a setter depends on (Ashaya's). An
  Ashaya-made Stonework Packbeast under Blood Moon stays a Cleric, Rogue,
  Warrior and Wizard, and loses its mana ability.
- **Rejected**: Dropping it with the land's other rules text: CR 613.3 orders
  the CDA ahead of the setter, and CR 613.8a(c) rules out a dependency that
  could reorder them, so removal would undo an effect already applied in
  that layer, which nothing in CR 613 does.
- **Site**: `Parun.Engine.Projection.liveGiven`'s `spared`, proved by the
  scenario
  `blood-moon-leaves-an-ashaya-made-stonework-packbeast-its-party-types`.
- **Issue**: #10242.

## What a toughness that is loyalty does

- **Question**: Planeswalkerificate's "its toughness becomes its loyalty" is
  in no rule. What reads the loyalty, what does moving it do, and does damage
  to the permanent still mark damage?
- **Rules**: CR 120.3c, 120.3e, 207.2a, 306.5c, 606.4, 606.6, 613.4c,
  704.5f, 704.5i; CR of 2026-11-06. The card has no rulings.
- **Decision**: Its loyalty is its toughness, floored at 0, wherever CR
  306.5c would count loyalty counters: CR 606.6's payability, CR 704.5i,
  trample over it and "its loyalty". What would put or remove loyalty
  counters on it (CR 606.4's costs, CR 120.3c's damage result, an effect)
  instead changes its toughness by as much, a layer 7c effect that lasts and
  outlives the Aura. Damage both lowers its toughness and, it being a
  creature, is marked (CR 120.3e).
- **Rejected**: Damage only lowering toughness, as the reminder text
  suggests: CR 207.2a gives reminder text no rules force, and nothing in the
  card's rules text turns off CR 120.3e. The toughness change ending with the
  Aura: nothing in the text gives it a duration. Loyalty counters still
  counting beside toughness: the card says the toughness becomes the loyalty.
- **Site**: `Parun.Engine.Projection.loyaltyOf`;
  `Parun.Engine.Event.Counters.loyaltyAsToughness` and `moveToughness`, read by
  `Event.putCountersWithin`, `Event.removeCountersPure` and
  `Parun.Engine.Damage`'s counter loss. Proved by the scenarios
  `planeswalkerificate-makes-toughness-the-loyalty-its-abilities-move` and
  `planeswalkerificate-damage-lowers-toughness-and-marks-damage`.
- **Issue**: #7022.

## Whether no cards exiled with All Good Things... share a card type

- **Question**: All Good Things...'s chapter IV gains life "if all cards
  exiled with this Saga share a card type". Does that hold when none are, say
  after each was put back into its owner's graveyard?
- **Rules**: CR 607.2a, 406.6, 715.2b; CR of 2026-11-06. None defines
  "share" over an empty set.
- **Decision**: Yes. The cards share a card type when the most of them
  sharing one equals how many there are, which a single card meets, and so
  does none.
- **Rejected**: Requiring at least one exiled card. The text names no count,
  and the extra condition would be a second clause the card does not print.
- **Site**: `data/cards/all-good-things.json`'s chapter IV, a `MostSharing`
  count compared `Exactly` with a `Members` count. The scenarios
  `all-good-things-gains-ten-when-every-card-it-exiled-shares-a-card-type`
  and `all-good-things-gains-nothing-when-a-card-it-exiled-shares-no-card-type`
  prove the non-empty readings; the empty pile is not driven.
- **Issue**: #8384.

## One creature per opponent for Nihiloor

- **Question**: Nihiloor says "for each opponent, tap up to one untapped
  creature you control", and its ruling has every creature chosen before any
  is tapped. May one creature be chosen for two opponents?
- **Rules**: CR 608.2e, 608.2d, 603.12; Nihiloor's ruling of 2021-07-23; CR of
  2026-11-06.
- **Decision**: No. A creature chosen for one opponent is no choice for a
  later one. The ruling puts one reflexive ability on the stack "for each
  creature you tapped", which counts creatures and opponents alike only if
  they are distinct.
- **Rejected**: Letting the choices overlap, every creature being untapped
  while they are made. One tap would then answer two opponents' "when you
  do", or one of them at no rule's choosing.
- **Site**: `Parun.Engine.Binding.chosenForOthers`, read by
  `data/cards/nihiloor.json`. Proved by the scenario
  `nihiloor-taps-for-every-opponent-at-once`.
- **Issue**: #3886.

## Whether an attach to the host it is already on can be chosen

- **Question**: A "you may attach it to target creature. If you do, ..."
  whose permanent is already attached to that creature: CR 701.3b says the
  attach "does nothing". Is it still an option to choose, so a yes applies
  the riders?
- **Rules**: CR 608.2d, 701.3b, 118.12; CR of 2026-11-06. Magitek Scythe has
  no ruling.
- **Decision**: No. An instruction after which nothing at all has happened is
  impossible under CR 608.2d, the reading every other opcode takes, so it is
  not offered and its "if you do" riders never apply.
- **Rejected**: Offering it, the attach being legal and merely idle. CR
  701.3b gives it the same result as an illegal attach -- nothing moves --
  and the riders would then hang on an instruction that changed nothing.
- **Site**: `Parun.Engine.Resolve.Common.effectIsImpossible`'s attach arms,
  through `Parun.Engine.Attach.moveFor`. Proved by the scenario
  `cr-701-3b-magitek-scythe-already-attached-to-its-target-offers-no-attach`.
- **Issue**: #5416.

## Which board an entry inside a batch collects replacement effects from

- **Question**: When an entry is contained in a CR 608.2f batch, does its CR
  616.1 loop collect from the board as it was before the batch, or from the
  live board?
- **Rules**: CR 608.2f, 614.12, 616.1g; CR of 2026-11-06.
- **Decision**: The live board. The entering object is not on the pre-batch
  board, and a contained event keeps its own footing.
- **Rejected**: The pre-batch board that the batch's other members are judged
  against. CR 616.1g speaks only to the order the two events' effects are
  chosen in, not to which board each collects from.
- **Site**: `Parun.Engine.Event.Core.runEntry`, proved by the scenario "CR 614.12
  a Clone reanimated by a sweep collects its own copy effect from the live
  board".
- **Issue**: none.

## Whose mana value Runadi's X reads

- **Question**: Runadi, Behemoth Caller's cast trigger: "that creature enters
  with X additional +1/+1 counters on it, where X is its mana value minus 4".
  Is "its mana value" the spell's as the trigger resolves, or the permanent's
  as it enters? They differ for an {X} spell (CR 202.3e) and for a creature
  entering as a copy (CR 707.5).
- **Rules**: CR 608.2h, 614.12, 202.3e, 707.5, 107.1b; CR of 2026-11-06. The
  card has no rulings.
- **Decision**: The spell's, fixed as the trigger resolves. The trigger is
  about the spell cast, and CR 608.2h settles information an effect needs from
  an object once, as the effect is applied: the resolution installing the
  replacement. Hungering Hydra cast with X = 4 enters with one additional
  counter; Vesuvan Doppelganger gets one whatever it copies.
- **Rejected**: The permanent's, read as the replacement applies. CR 614.12
  says which replacements apply to an entering permanent and how, judged from
  the permanent; it does not move when a number a resolved effect already
  needed is read. It would count an {X} creature's X as 0 (CR 202.3e), most
  often flooring Runadi's X to 0 (CR 107.1b).
- **Site**: `Parun.Engine.Resolve.Arms.Objects`'s `bakeAmount`, which settles
  every `EntryR` counter count naming a slot as the row is installed, proved by
  the scenario `runadi-behemoth-caller-reads-an-x-spells-mana-value-as-cast`.
- **Issue**: #5703.

## How a mana of any type rider combines with an only-clause

- **Question**: Celestial Dawn lets other mana be spent "only as though it were
  colorless"; a cast permission says "mana of any type can be spent". May red
  mana pay that spell's {B}?
- **Rules**: CR 118.14, 609.4a, 609.4b, 101.2, 613.11; CR of 2026-11-06.
- **Decision**: Yes. Both permissions apply (CR 609.4a). An only-clause names
  what it permits rather than saying "can't", so CR 101.2 is not engaged.
- **Rejected**: The only-clause overriding the rider under CR 101.2: it does not
  say "can't". The later of the two winning by timestamp under CR 613.11: two
  permissions do not conflict, so there is nothing to order. Mycosynth Lattice's
  2004-12-01 ruling, "it doesn't remove restrictions on the mana", is the closest
  official text against this reading; its example restricts what the mana pays
  for, not what it is spent as.
- **Site**: `Parun.Engine.Mana.relax`, proved by the scenario "CR 118.14 / 609.4a
  Tinybones, Bauble Burglar under Celestial Dawn"; Dire Fleet Daredevil shares it.
  A static clause reaches the same reading through `Parun.Engine.Mana.spendableAs`
  (scenario vizier-of-the-menagerie-under-celestial-dawn-spends-colorless-as-white).
- **Issue**: none.

## What moved a madness card

- **Question**: CR 400.7k follows a madness card that "wasn't cast and was moved
  to a public zone". Does that include a move by something else ahead of the
  madness trigger's resolution, Pull from Eternity's?
- **Rules**: CR 400.7, 400.7k, 702.35a, 702.35c; CR of 2026-11-06.
- **Decision**: No, only the card the resolving trigger itself found in exile:
  the exception is to CR 400.7 and is worded around that resolution.
- **Rejected**: Any earlier move, which fits "was moved" alone but makes an
  unrelated effect's move a madness outcome.
- **Site**: `Parun.Engine.Stack.afterMadness`, proved by the scenario "CR 400.7k
  Tinybones, Bauble Burglar: a madness card another effect moved";
  `Parun.Engine.Game.discardedThisTurn`, proved by the scenario "CR 400.7k
  Shadow of the Grave: a madness card another effect moved".
- **Issue**: none.

## Whether a lingering static effect's set is fixed as its permanent leaves

- **Question**: Titania's Song: "If this enchantment leaves the battlefield, this
  effect continues until end of turn." CR 611.2c fixes the set only for an effect
  "generated by the resolution of a spell or ability", and this one is a static
  ability's. Is an artifact entering after the Song has gone animated?
- **Rules**: CR 604.2, 611.2c; the card's one ruling is on attacking; CR of
  2026-11-06.
- **Decision**: No. The set is fixed as the permanent leaves, by analogy with CR
  611.2c.
- **Rejected**: Reading "each noncreature artifact" live until end of turn: the
  words allow it, but the stored effect then has no permanent to read it from.
- **Site**: `Parun.Engine.Event.Core`'s departure handover and
  `Parun.Engine.Projection.frozenStaticParts`, proved by `Parun.ExpirySpec`'s "CR
  611.2a whole card: the animation outlives Titania's Song and ends at cleanup".
- **Issue**: none.

## Which creatures are "those creatures" after a forced attack on a class

- **Question**: Maddening Imp makes "non-Wall creatures the active player
  controls" attack, a rules change that CR 611.2c keeps live over the turn,
  then destroys "each of those creatures that didn't attack this turn". Is
  that the set as the ability resolved, or the class as the end step reads it?
- **Rules**: CR 611.2c, 508.1d, 603.7c, 805.9; CR of 2026-11-06.
- **Decision**: Both: every creature that was in the class as the ability
  resolved, together with every creature in it at the end step, that did not
  attack. A creature the requirement reached at either moment is one of
  "those creatures". "The active player" is the one named as the ability
  resolved (CR 805.9), so the end-step class reads that player, not whoever is
  active then.
- **Rejected**: The set alone spares a creature that came under the active
  player's control later, though the requirement reached it. The class alone
  spares a creature the Imp's controller took after it failed to attack.
- **Site**: `data/cards/maddening-imp.json`'s delayed ability, proved by the
  scenario "CR 611.2c Maddening Imp: alice's non-Wall creatures must attack,
  and each of them that did not is destroyed at the end step, even one bob has
  since taken".
- **Issue**: #5445.

## What a gift does after a text change swaps its creature type

- **Question**: "Gift a tapped Fish" prints a creature type a text change reaches.
  CR 702.174f and 702.174i define Fish and Octopus; no rule defines "Gift a tapped
  Elf". What does it do?
- **Rules**: CR 612.2a, 702.174a, 702.174b, 702.174f, 702.174i; CR of 2026-11-06.
- **Decision**: The defined effect with the word swapped: a tapped 1/1 blue Elf. CR
  612.2a treats a word that names a token as its type and name.
- **Rejected**: No effect, since CR 702.174b defines the effect by the [something]
  listed and nothing defines this one: it makes a legal text change disarm the
  keyword.
- **Site**: `Parun.Engine.Filter.rewriteKeyword`'s `keywordSubtype` visitor, proved by
  `Parun.CounterspellSpec`'s "CR 612.2a an Evolution swapping Fish for Elf on a
  promised Into the Flood Maw gives bob a tapped 1/1 blue Elf Token".
- **Issue**: #4819.

## Which timestamp the suspected designation's abilities have

- **Question**: CR 701.60c's menace and "can't block" come from the rules, so
  neither CR 613.7a nor 613.7b names their timestamp. It matters against an
  ability removal.
- **Rules**: CR 613.7a, 613.1f, 613.7b, 701.60b, 701.60c; CR of 2026-11-06.
- **Decision**: The permanent's own timestamp, for both halves.
- **Rejected**: The moment it became suspected: CR 701.60c states the abilities
  as what a suspected permanent has, and no effect creates them, so CR 613.7b has
  nothing to stamp. The MKM rulings' "It gains menace" lean this way, but say
  nothing of order.
- **Site**: `Parun.Engine.Projection.designationGathered` and
  `Parun.Engine.CombatRestriction.gathered`'s designation rows, proved by
  `data/scenarios/face-down`'s "CR 613.7f turning face down restamps the
  permanent after a removal that had wiped its grant" and its face-up twin.
- **Issue**: PR #1607.

## Whose cards Yawgmoth's Testament sends from exile to the library

- **Question**: Yawgmoth's Testament says "If a card would be put into your
  graveyard or exile from anywhere this turn, put it on the bottom of your
  library instead." Exile is shared (CR 400.1), so does "your" reach the exile
  half, sparing an opponent's card exiled this turn?
- **Rules**: CR 614.1a, 400.3, 109.5; CR of 2026-11-06. The card (CMB2) has no
  ruling.
- **Decision**: Yes: only a card its controller owns is redirected, to either
  zone. "Put it on the bottom of your library" names the controller's library,
  which CR 400.3 makes the owner's.
- **Rejected**: Every card bound for exile, any owner's, which leaves "your
  library" to CR 400.3 for an opponent's card and gives "your" one zone of the
  two; the first paragraph's "cards you own from exile" is the same
  owner-scoped reading of exile.
- **Site**: `data/cards/yawgmoths-testament.json`'s exile ZoneChangeR row
  (`whoseObject` You), proved by the scenario
  `yawgmoths-testament-puts-itself-and-a-card-plotted-after-it-on-the-bottom-of-the-library`
  for the controller's own card.
- **Issue**: #8498.

## Plots That Span Centuries replaces a named scheme's set in motion with three off the deck

- **Question**: Plots That Span Centuries' effect is waiting, and My Laughter
  Echoes says "set that scheme in motion again". Which three schemes are set in
  motion instead?
- **Rules**: CR 614.1a, 614.6, 701.32b, 701.32c, 904.9; CR of 2026-11-06.
  Neither card has a ruling on it.
- **Decision**: The top three of the scheme deck, one at a time. "Set three
  schemes in motion" names none, as CR 904.9's action names none, and the
  replaced event never happens (CR 614.6), so that scheme is not set in motion
  again.
- **Rejected**: That scheme three times, which reads "three schemes" as one
  scheme. That scheme and two off the deck, which keeps part of an event CR
  614.6 says never happens.
- **Site**: `Parun.Engine.Archenemy.setInMotion`, proved by the scenario
  `plots-that-span-centuries-replaces-my-laughter-echoes-set-in-motion-with-three-off-the-deck`.
- **Issue**: #6206.

## Two Plots That Span Centuries set five schemes in motion

- **Question**: Two of Plots That Span Centuries' effects are waiting when the
  archenemy would set a scheme in motion. How many schemes are set in motion?
- **Rules**: CR 614.1a, 614.5, 616.1f, 701.32c, 121.2; CR of 2026-11-06.
  Thought Reflection's rulings of 2020-08-07 make two "draw two cards instead"
  effects cumulative, each draw of the first's two being replaced by the
  second, on CR 121.2's wording, which CR 701.32c repeats for schemes.
- **Decision**: Five. One effect replaces the event with three, each an event
  of its own under CR 701.32c, and the other replaces the first of those with
  three more.
- **Rejected**: Three, both effects spent on the one event, the second
  replacing "set three schemes in motion" with itself: it reads the three as
  one event, where CR 701.32c makes them three. Nine, which reads "three" as
  "three times as many".
- **Site**: `Parun.Engine.Replacement.matchesPrinted`'s InstructionR arm and
  `Parun.Engine.Archenemy.setInMotion`, proved by the scenario
  `two-plots-that-span-centuries-set-five-schemes-in-motion`.
- **Issue**: #6206.

## Who turns up a creature Illusionary Mask's effect turns face up

- **Question**: Illusionary Mask's "instead it's turned face up" names no
  player. Growing Dread asks who turned a permanent face up. When the face-down
  creature's controller is not the player who activated the Mask, who turned it?
- **Rules**: CR 614.1a, 702.37e, 708.7; CR of 2026-11-06. CR 708.7 lets the
  ability that made a permanent face down allow "the permanent's controller" to
  turn it face up. Illusionary Mask's ruling of 2009-10-01 says its ability "has
  you turn a face-down creature face up"; that ruling's "you" is the one its
  second sentence forbids to turn "a face-down permanent face up" without morph,
  the permanent's controller (CR 702.37e), and it addresses a board where that
  player also activated the Mask.
- **Decision**: The creature's controller as it turns, CR 708.7's player.
- **Rejected**: The Mask ability's controller, which the ruling's "you" leans
  toward read alone: CR 708.7 names no other player an ability can let turn a
  permanent face up, and the ruling's "you" is that player. Nobody, the
  replacement turning it with no player acting, so Growing Dread never sees it:
  the ruling has a player turn it.
- **Site**: `Parun.Engine.Event.Core.turnFaceUpByStatus`, proved by the scenario
  `cr-614-1a-growing-dread-counts-a-masked-craw-wurm-alice-s-mask-turns-face-up`;
  no scenario changes the creature's control.
- **Issue**: #7904.

## How many times a prevention's additional effect runs

- **Question**: One application of a shield stops damage from two sources at once.
  Divine Deflection's "deals that much damage" names no source. Does it throw one
  lot or one per source?
- **Rules**: CR 615.5, 615.7, 615.13; CR of 2026-11-06.
- **Decision**: Once per source the application covered, with that source's share,
  for every rider. A shield spanning a 2 and a 1 throws a 2 and a 1, so an enrage
  target triggers twice. The CR 615.13 trigger still fires once for the
  application. Comeuppance's "that creature" needs the split, and it is one rule
  for all riders. Owner's reading, PR `#4738`. A rider naming the damaged
  recipient (Vigor's "that creature") also runs once per recipient, with its own
  share: the wording forces it, so it is no second reading of this question.
- **Rejected**: One summed lot, which leaves Comeuppance nothing to aim at. One lot
  where the rider reads no source, which fits CR 615.7's "the number of events or
  sources ... doesn't matter" but gives two riders of one shape different counts;
  the 2026-11-04 audit preferred it, moderate confidence. No ruling picks one.
- **Site**: `Parun.Engine.Resolve.Effect.runPreventionRider`, proved by
  `Parun.DamageReplacementSpec`'s Divine Deflection case.
- **Issue**: #2287.

## Whether an ability's own "prevent" is a self-replacement

- **Question**: Power Leak deals 2 damage, then says "prevent X of that damage".
  It is the resolving ability's own effect, as CR 614.15 describes, and it uses
  "prevent", as CR 615.1a describes. Does it apply first with no choice, or does
  its victim order it against Furnace of Rath or Reverse Damage?
- **Rules**: CR 614.15, 608.2c, 615.1, 615.1a, 616.1a, 616.1e; CR of 2026-11-06.
  CR 614.15 opens "Some replacement effects", CR 615.1 makes a prevention effect
  continuous, and neither Power Leak nor Errant Minion has a ruling.
- **Decision**: A self-replacement. It applies first, so Furnace of Rath doubles
  what is left, and Reverse Damage prevents only that.
- **Rejected**: A continuous prevention effect under CR 616.1e, which lets the
  victim take 3 rather than 2 under Furnace of Rath. The sentence qualifies the
  one before it, as CR 608.2c lets later text do.
- **Site**: `data/cards/power-leak.json`'s `origin`, proved by the scenario
  "power-leak-prevents-before-furnace-of-rath-doubles".
- **Issue**: #6128.

## Whether a phased-out permanent exiled with its departed controller leaves visibly

- **Question**: CR 800.4a or 800.4c exiles a phased-out permanent (CR
  702.26n). Does a leaves-the-battlefield or put-into-exile trigger see it go?
- **Rules**: CR 702.26b, 702.26d, 702.26k, 702.26n, 800.4a, 800.4c; CR of
  2026-11-06.
- **Decision**: It is exiled, but nothing triggers. The exile records only an
  arrival no trigger reads, so CR 903.9a still offers a commander back.
- **Rejected**: Recording the leave: CR 702.26b overrides rules that don't
  name phasing, and CR 702.26k says as much for the road beside it.
- **Site**: `Parun.Engine.Departure.exilePhasedOut`, proved by
  `Parun.PhasingSpec`'s "CR 702.26n a phased-out permanent its departed
  controller doesn't own is exiled at once".
- **Issue**: #2468, #6254, #6263.

## What a face-down component gives its face-up merged permanent

- **Question**: CR 702.140e gives a mutated permanent all abilities of each
  card representing it, and CR 731.2e lets a face-down card stay face down
  under a face-up topmost one. Does that card give the permanent its printed
  abilities, or none?
- **Rules**: CR 702.140e, 708.2, 708.2a, 731.2a, 731.2e, 731.2f, 613.2b; CR of
  2026-11-06. The Ikoria release notes say only that the topmost object sets
  the permanent's status.
- **Decision**: Its face-down characteristics, and so only the abilities the
  rule that turned it face down lists (none for a morph). CR 708.2 leaves a
  face-down object no other characteristics, and a card that turns face up
  under CR 731.2f gives its abilities from then on.
- **Rejected**: Its printed abilities, on CR 109.3 keeping status out of the
  characteristics and CR 613.2b applying CR 708.2 to the permanent alone. It
  shows every player a hidden card's abilities, and lets the face-up permanent
  use them while the card stays face down.
- **Site**: `Parun.Engine.Event.Merge.merge` and `Parun.Engine.Binding.setMergeCopy`,
  proved by data/scenarios/mutate's "CR 708.2 a face-down component gives its
  face-up pile none of its card's abilities" and "CR 731.2f a second merge
  over a pile keeps its face-down component's abilities for its turn".
- **Issue**: #8963.

## Which component of a merged permanent answers for day and night

- **Question**: A merged permanent with one double-faced component under a
  single-faced top: is it front or back face up for CR 702.145?
- **Rules**: CR 702.145b/c/e/f, 731.2e, 731.2i, 701.27h; CR of 2026-11-06.
- **Decision**: The topmost double-faced component decides. Every printed pile
  holds at most one double-faced component, since no mutate card is
  double-faced.
- **Rejected**: The topmost component, by analogy with CR 731.2e's face-down
  status, stops Cubwarden over a nightbound Werewolf turning at day. Neither front
  nor back face up, reading CR 731.2i with 701.27h, does the same. A pile with two
  double-faced components has no printing.
- **Site**: `Parun.Engine.Game.isFrontFaceUp`, proved by the scenario "CR
  731.2i/702.145c a Cubwarden over a nightbound Werewolf turns with the day and
  back with the night" (`data/scenarios/mutate/`).
- **Issue**: #5037.

## Whether speed can pass 4

- **Question**: CR 702.179e says a player has max speed "if their speed is
  4", and no rule says what a speed above 4 is. Gomif, Fast Racer's "Your
  speed can increase beyond 4" lifts CR 702.179d's "less than 4"; does a
  speed above 4 stay once Gomif leaves?
- **Rules**: CR 702.179b, 702.179d, 702.179e, 702.179f, 702.178a; Gomif's
  reminder "You're still at max speed at 4 or greater"; the reminder "Max
  speed is 4", Hazoret, Godseeker's rulings of 2025-02-07; CR of 2026-11-06.
- **Decision**: A player at 4 or more has max speed, as Gomif's reminder text
  says: every max speed gate is written as `AtLeast 4`. A speed Gomif let
  pass 4 stays when Gomif leaves; nothing lowers it.
- **Rejected**: Reading "is 4" literally (`Exactly 4`), which switches off a
  max speed ability at 5. Speed falling to 4 when Gomif leaves: no rule or
  ruling sets it, and Gomif lifts a trigger's condition rather than imposing
  a cap that returns.
- **Site**: `Parun.Engine.Speed.maxSpeed` and `belowMaxSpeed`, proved by the
  scenarios `speed/cr-702-178a-past-4-the-raceway-keeps-its-max-speed-ability.json`
  and `speed/cr-702-179d-a-speed-past-4-stays-after-gomif-leaves.json`, and
  `Parun.SpeedSpec`'s "CR 702.178a past max speed the Surveyor's ability is
  still offered".
- **Issue**: #809, #5326.

## Whether Goblin Bookie can be activated with nothing to reroll

- **Question**: "(Activate only any time it makes sense.)" is parenthetical, and
  no rule defines "makes sense". With no die being rolled, no coin just
  flipped and no Die creature, can the Bookie be activated at priority, tapping
  it and rerolling nothing?
- **Rules**: CR 117.1b, 207.2, 207.2a, 602.1b, 609.3; Pippa, Duchess of Dice's
  rulings of 2020-02-29 settle a die that exists and not this; CR of 2026-11-06.
- **Decision**: No. The sentence is an activation instruction (CR 602.1b), and
  with nothing to reroll the ability is not offered.
- **Rejected**: Reading the parenthetical as text with no game function (CR
  207.2), so CR 117.1b lets it be activated at any priority: CR 207.2a's reminder
  text summarizes a rule, and no rule says this.
- **Site**: `Parun.Types.ActivationRestriction.DuringThrow`, gated in
  `Parun.Engine.ActivationRestriction`, proved by `Parun.DiceSpec`'s "CR 117.1b
  the Bookie cannot be activated at priority".
- **Issue**: PR #4020.

## Whether a reroll reaches a die before the lowest roll is ignored

- **Question**: Under Pixie Guide, does a reroll modify a die before the lowest roll
  is ignored, or only a die that survived? CR 706.6's "no effects apply to that
  roll" points one way, its "results tied for the lowest" and CR 706.2 the other.
- **Rules**: CR 706.2, 706.2b, 706.6; CR of 2026-11-06.
- **Decision**: Rerolls first. Valiant Endeavor with Clam-I-Am on 3, 5, 5: the 3
  may be rerolled, and a 6 gives results 6 and 5. A reroll's event is recorded
  only for a die the ignore then keeps: an ignored die never happened, its
  rerolls included, and nothing triggers for them (CR 706.6; Grave Endeavor's
  ruling, "any extra dice were never rolled").
- **Rejected**: Ignoring first, so the 3 "never happened" and the results are 5 and
  5. The 2026-11-04 audit preferred this, moderate confidence: it is the printed
  order and CR 706.6's plainer sentence.
- **Site**: `Parun.Engine.Resolve.Effect.throwSettled`, pinned by the scenarios
  `cr-706-2b-pixie-guide-adds-a-die-to-clam-i-am-s-reroll` and
  `cr-706-6-an-ignored-die-s-reroll-triggers-nothing`.
- **Issue**: none.

## Whether a copy of an ability rolls for this ability

- **Question**: Free-Range Chicken compares a total with "any other total you
  have rolled this turn for this ability". Does a copy of the ability (CR
  707.10) roll for that ability, or for itself?
- **Rules**: CR 706.1, 707.10, 707.10b; CR of 2026-11-06.
- **Decision**: For that ability: a copy's rolls are filed under the
  original's Source, and a copy reads the original's.
- **Rejected**: A record of the copy's own. CR 707.10 makes a copy an ability
  of its own, but CR 707.10b gives it the original's source and counts it as
  the same ability for "how many times that ability has resolved", the
  nearest per-turn record the rules address; Quantity.TimesHappened already
  reads it that way.
- **Site**: Parun.Engine.Quantity's RollTotalsThisTurn arm and
  Parun.Engine.Resolve.Arms.Damage.rollDieArm. No scenario copies the ability.
- **Issue**: #4873.

## Who rolled a Die creature's die

- **Question**: Pippa, Duchess of Dice's rulings let Wall of Fortune reroll a
  Die creature at any time, but the Wall has "any player reroll a die that
  player rolled". Outside a roll, which player rolled the die?
- **Rules**: CR 706.2, 706.2b, 111.2; Pippa's rulings of 2020-02-29, the
  fourth keeping a reroll of another player's roll that player's. CR of
  2026-11-06.
- **Decision**: The token's owner, who rolled it as Pippa's first ability made
  it (CR 111.2), however often it was rerolled since. That player rerolls it,
  and a "whenever you roll" of theirs triggers.
- **Rejected**: The player who last threw it: Pippa's fourth ruling leaves a
  rerolled roll the original roller's. Its controller: control does not change
  who rolled a die.
- **Site**: `Parun.Engine.Dice.shownDieRerolls`, proved by the scenario
  `wall-of-fortune-rerolls-a-die-creature-at-priority`.
- **Issue**: #8521.

## Whether Monitor Monitor rerolls a Die creature outside a roll

- **Question**: Pippa, Duchess of Dice's rulings let "effects of cards like Wall
  of Fortune" reroll a Die creature at any time. Monitor Monitor's ruling says
  its reroll is decided right after the roll, "You can't wait and use it to
  reroll that die later". Can it reroll a Die creature at priority?
- **Rules**: CR 706.2, 706.2b; Pippa's rulings of 2020-02-29, Monitor
  Monitor's of 2022-10-07. CR of 2026-11-06.
- **Decision**: No. Only a modifier rerolling that one die and stating no
  number reaches a Die creature outside a roll: Wall of Fortune's shape. Monitor
  Monitor's reroll of "one or more dice you rolled" stays inside a roll.
- **Rejected**: Offering every reroll modifier stating no number: Monitor
  Monitor's own, later ruling forbids using it on a die after its roll.
- **Site**: `Parun.Engine.Dice.shownDieRerolls`'s `RerollReach.ThatDie`.
- **Issue**: #8521.

## How a subgame's wish sees a face-down main-game object

- **Question**: CR 730.1b gives main-game effects no meaning in a subgame. A
  subgame's wish is offered a face-down main-game permanent, such as a
  manifested sorcery. Is it matched as its printed card or as its face-down
  2/2?
- **Rules**: CR 110.5, 701.40a, 708.2, 708.2a, 730.1b, 730.4; CR of 2026-11-06.
- **Decision**: As the face-down 2/2 with no name. CR 701.40a's defining effect
  has no meaning here (CR 730.1b), but CR 708.2a itself gives a face-down
  permanent these values, and face down is a status (CR 110.5).
  Living Wish can fetch a manifested sorcery and Burning Wish cannot.
- **Rejected**: Reading every entry through its printed face. That turns CR
  730.1b's bar on effects into a bar on what the object is, and it lets the
  wish name a card by a face the object does not have.
- **Site**: `Parun.Engine.Event.Outside.eligible`, proved by
  `Parun.OutsideTheGameSpec`'s "CR 708.2/730.4 a manifested main-game sorcery
  is offered to a subgame's wish as a creature and not as a sorcery".
- **Issue**: none.

## What "a prepared spell" names

- **Question**: Codie, Ravenous Codex triggers on "a prepared spell". No rule
  defines the phrase. Is it a spell cast from the copy CR 723.3c mints, or any
  spell that has a prepare spell (CR 723.2a), such as Encouraging Aviator cast
  from a hand?
- **Rules**: CR 723.2a, 723.3c, 723.3d; CR of 2026-11-06.
- **Decision**: A spell cast as a prepare spell, which CR 723.3d names as what
  rules and effects refer to, or a copy of one. The Aviator cast from a hand is
  not one, nor is the printed Jump.
- **Rejected**: A spell with a prepare spell. CR 723.2a phrases that as "has a
  prepare spell", and "prepared" is the designation CR 723.3a gives the
  permanent whose copy is cast.
- **Site**: `Parun.Engine.Cast.stampCastPrepared` and
  `Filter.IsPreparedSpell`, proved by `data/scenarios/preparation`'s Codie
  cases and `Parun.PreparationSpec`'s "CR 723.3d a Twincast copy of the cast
  Jump is a prepared spell too".
- **Issue**: #6488.

## Whether a subgame of a Commander game is one

- **Question**: CR 903.11 limits what comes in from outside "a Commander
  game". Does that cover a subgame of one (Shahrazad), whose main-game cards
  are outside it?
- **Rules**: CR 730.2, 730.2c, 730.4, 903.11, 903.11a; CR of 2026-11-06.
- **Decision**: Yes. CR 730.2c moves the commander into the subgame's command
  zone, so the subgame is played as a Commander game: a wish there reaches no
  main-game card, and the companion action meets CR 903.11a's limits.
- **Rejected**: A plain game. CR 730.2 says the subgame follows rule 103 and
  names no variant, but the commander CR 730.2c moves would then be no
  commander, leaving rule 903's other rules unread for it.
- **Site**: `Parun.Engine.Commander.isCommanderGame`, proved by
  `Parun.OutsideTheGameSpec`'s "CR 730.2c/903.11 a wish in a subgame of a
  Commander game reaches no main-game creature".
- **Issue**: #6170.

## How perpetual effects follow a meld

- **Question**: Alchemy's "perpetually" follows an object across zone
  changes. When two cards meld into one permanent, or a melded permanent
  leaves, which object or objects does the effect follow?
- **Rules**: CR 713.8c, 400.7, 611.2c, 701.42a, 713.8a, 713.8e; no rule
  names perpetually; CR of 2026-11-06.
- **Decision**: It follows every component in both directions. Each half's
  effect moves onto the melded permanent, and the melded permanent's effect
  moves onto both cards as it leaves. Following an object counts as finding
  what it became under CR 713.8c. Only continuous effects are re-anchored,
  not replacement rows.
- **Rejected**: Ending the effect at the meld, CR 400.7's default, which
  would override the perpetual reading at this one zone change and no other.
  Following only the leading card, as `carryOver` does, because a spell melds
  into nothing. A game-long object id: a second identity model.
- **Site**: `Parun.Engine.Event.Carry.perpetuate` and its call in `meld`, proved by
  the scenarios `data/scenarios/meld/cr-713-8c-a-perpetual-grant-on-a-melded-permanent-follows-both-cards-it-becomes*.json`
  and `data/scenarios/meld/a-perpetual-grant-naming-a-meld-component-follows-onto-the-permanent-the-pair-melds-into*.json`.
- **Issue**: #2657.

## Whether an ineligible active player takes the crown

- **Question**: The monarch leaves the game and the active player can't
  become the monarch (Jared Carthalion). CR 726.4's first sentence crowns the
  active player with no eligibility gate.
- **Rules**: CR 726.4, 101.2, 727.4; CR of 2026-11-06. Jared Carthalion, True
  Heir, 2020-11-10 ("exactly one monarch from that point forward").
- **Decision**: The "can become the monarch" test covers the active player
  too, so an ineligible one is skipped and the crown goes to the next
  eligible seat in turn order.
- **Rejected**: The literal reading: CR 101.2 stops sentence 1, an active player
  still in the game fails sentence 2's departure condition, and an eligible seat
  fails sentence 3's, so nobody is crowned. That leaves a game with no monarch
  while a player could be one, which sits badly with Jared's ruling, though
  sentence 3 keeps that ruling from being absolute.
- **Site**: `Parun.Engine.Monarch.reassignOnDeparture`, proved by
  `Parun.DepartureSpec`'s "CR 726.4 the crown skips a seat that can't become
  the monarch".
- **Issue**: #178.

## Which active player takes the monarch or initiative under shared team turns

- **Question**: CR 726.4 and 727.4 give the crown or the initiative to "the
  active player" when the holder leaves. With shared team turns there are
  several, and CR 805.9 covers only abilities.
- **Rules**: CR 726.4, 727.4, 805.2, 805.9; CR of 2026-11-06.
- **Decision**: The active team decides; its primary player chooses among the
  eligible active players.
- **Rejected**: Always the seat the turn began with.
- **Site**: `Parun.Engine.Game.heirOnDeparture`, proved by the scenario "CR
  726.4 the active team's primary player names the new monarch" and its two
  controls.
- **Issue**: #4142.

## When a team sharing a turn settles the order its players draw in

- **Question**: CR 805.6a and 121.2d have the active team's players perform
  their draws "in whatever order that team likes". With three or more
  teammates, is the whole order named before the first draw, or the next
  drawer after each?
- **Rules**: CR 103.6c, 121.2d, 805.2, 805.3b, 805.6, 805.6a; CR of
  2026-11-06.
- **Decision**: The next drawer is named after each teammate's draws, by the
  team's primary player, so the team sees a draw's outcome first.
- **Rejected**: One order named up front. Nothing in the rule asks the team
  to announce an order.
- **Site**: `Parun.Engine.Event.Record.inActiveTeamOrder`, for draws
  (`Parun.Engine.Event.Record.inDrawOrder`), under CR 805.6 a loop's choices
  and an individually processed loop's members
  (`Parun.Engine.Resolve.Arms.Zones.forEach`), and under CR 805.3b the
  starting team's opening-hand actions
  (`Parun.Engine.Mulligan.openingHandActions`). The scenarios "CR 805.6a the
  active team names which teammate draws first" and "CR 805.6 the active team
  names which teammate chooses first for Fortunate Few" prove the choice, on
  two teammates, where the readings agree.
- **Issue**: #4014, #7293.

## Whether a nonactive team names its players' order

- **Question**: CR 805.6 lets the active team's players act "in whatever
  order they like", then has "the players on each nonactive team in turn
  order do the same". Does a nonactive team also pick the order its own
  players act in?
- **Rules**: CR 101.4, 608.2f, 805.3a, 805.6, 805.6a, 805.7; CR of
  2026-11-06.
- **Decision**: No. A nonactive team's players act in seat order, unasked.
  The rule grants the choice to the active team by name and says "in turn
  order" of the rest, the contrast CR 805.3a and 805.6a draw too.
- **Rejected**: Each nonactive team naming its order, reading "do the same"
  as carrying the choice and "in turn order" as ordering the teams alone.
  CR 805.7's "do the same" does carry a choice, but there the choice is the
  action itself, ordering triggers.
- **Site**: `Parun.Engine.Event.Record.inActiveTeamOrder`, through
  `Parun.Engine.Resolve.Arms.Zones.forEach`,
  `Parun.Engine.Event.Record.inDrawOrder`, `Parun.Engine.Event.Record.orderEntries` and
  `Parun.Engine.Event.Deal.settleThreads`. The scenario "CR 805.6 a nonactive
  team's Hive Mind copies go in seat order, unasked" proves it.
- **Issue**: #8206.

## Whose range of influence cuts a team's choice

- **Question**: Under shared team turns and limited range, a team's choice
  falls to its primary player when the team disagrees. Is it cut to the
  primary player's range (CR 801.5a), to the union of the choosing players'
  ranges, or not at all?
- **Rules**: CR 726.4, 727.4, 702.22k, 801.2, 801.2b, 801.5a, 801.5c, 805.2,
  805.9; CR of 2026-11-06.
- **Decision**: The union of the ranges of the players whose choice it is. The
  primary player settles the team's choice among answers its players could
  give; it is not a new choice of one player. The active team choosing who
  takes the monarch or initiative contains every candidate, each in their own
  range (CR 801.2b), so nothing is cut. Banding creatures of several
  controllers cut the active player who divides to their controllers' ranges.
- **Rejected**: The primary player's range: when it holds no eligible
  candidate (Jared Carthalion, True Heir on the primary player, the adjacent
  teammate gone) the team has an answer it cannot give, and CR 801.5c's
  hand-off speaks of an effect's controller, not a rule's team. No cut for
  banding: CR 805.9 makes it the abilities' controllers' choice, and CR 801.5a
  binds each of them.
- **Site**: `Parun.Engine.Game.heirOnDeparture` and
  `Parun.Engine.Damage.blockerChooser`, proved by the scenarios "CR 801.5a /
  805.2 the primary player crowns a teammate outside their own range" and "CR
  801.5a / 805.9 banding creatures of two controllers offer an active player in
  either range".
- **Issue**: #4918.

## Whether a melded permanent is one mutate component or two

- **Question**: A mutating spell merges with a melded permanent. CR 701.42a
  gives the pair's two cards no order, and CR 731.2a needs one topmost
  component.
- **Rules**: CR 731.2a, 701.42a, 713.5c, 731.2, 731.2c; CR of 2026-11-06.
- **Decision**: The melded pair is one component (`OfMeld`), showing the
  combined back face, expanded into its cards only on departure.
- **Rejected**: One component per card: "topmost" gets two heads and no
  tie-break. Refusing the merge: the CR states no exclusion.
- **Site**: `Parun.Types.MergeComponent.OfMeld` and
  `Parun.Engine.Event.Merge.mergeComponents`, proved by the scenario pair "CR
  731.2a/713.5c Cubwarden merges with a melded permanent, over and under"
  (`data/scenarios/mutate/`).
- **Issue**: PR #3456.

## Which rows CR 731.3e counts as reaching only cards

- **Question**: CR 731.3e names a replacement that applies to a "card" without
  also including tokens. Is a row worded "nontoken creature" (Anafenza, the
  Foremost's "would die") such a row, and does a row that also names other
  characteristics reach the cards of a token-topped merged permanent?
- **Rules**: CR 731.3e, 731.2d, 108.2, 110.1, 111.1; CR of 2026-11-06.
- **Decision**: A row reaches the card components when its object filter fails
  the merged permanent only for being a token: it is judged against the
  permanent with token-ness cleared. "Nontoken" counts, a permanent being a
  card or a token (CR 110.1).
- **Rejected**: Only the word "card": the pool encodes "a card" and "nontoken"
  alike, and the rule's contrast is with tokens. Judging each card's own
  characteristics: the components have none apart from the permanent until
  they arrive.
- **Site**: `Parun.Engine.Replacement.reachesCardComponents`, proved by
  `Parun.MutateSpec`'s "CR 731.3e a token-topped merged permanent dies while
  Leyline of the Void exiles its card".
- **Issue**: #6169.

## What a fragmented loop forbids, and who is involved

- **Question**: CR 733.3 names the players "involved in the loop", and has them
  "make a different game choice". Over what span is a player involved, and how
  fine is a choice?
- **Rules**: CR 733.1, 733.3, 733.5; CR of 2026-11-06.
- **Decision**:
  - Involvement runs from when the state first occurred, not over the last lap.
  - An activation with something to announce or pay is refused as it was
    completed. Aiming or paying it another way is a different choice.
  - A choice made later at resolution is separate, and doesn't make a repeated
    activation a new one.
- **Rejected**: Involvement over the last lap only, which lets a shorter loop
  nested inside a longer one hide the longer one's players. Refusing a targeted or
  paid activation as a whole, which CR 733.1's "taking an action" would allow and
  CR 733.3's example, with no target, doesn't settle.
- **Site**: `Parun.Engine.Fragmented.forbidden`, proved by
  `Parun.FragmentedSpec`'s "a state that does not recur leaves the activation
  offered", "an activation is refused as announced, not as a whole", "an activation
  is refused as paid, not as announced", and "a choice the resolution offers does
  not make a repeated activation a new one".
- **Issue**: #951.

## When a re-created object is the same game state

- **Question**: CR 733.3 turns on "the same game state" being reached again,
  which the CR doesn't define. A lap that moves a card makes a new object
  (CR 400.7). Is the state it returns to the same one?
- **Rules**: CR 733.3, 400.7, 613.7; CR of 2026-11-06. No ruling.
- **Decision**: The same, where it differs only in which objects and stamps
  stand for which, in an order-preserving renaming, and what the log says of
  each held object answers alike. No card or player can tell the two apart.
- **Rejected**: Different, by identity, which lets Blinking Spirit under
  Omniscience loop forever with no player made to choose otherwise.
- **Site**: `Parun.Engine.Fragmented.digest`, proved by `Parun.FragmentedSpec`'s
  "a loop that moves a card recurs under the card's new identity".
- **Issue**: #6184.

## Who a fragmented loop inside a resolution refuses

- **Question**: Inside a repeated process (Thieves' Auction), when does CR
  733.3's loop close, who is involved, and what is a different choice?
- **Rules**: CR 733.3; CR of 2026-11-06.
- **Decision**: A run closes a loop when the next run begins in the state it
  began in. The involved players are those asked to pick in it; a pick with one
  option asks nobody. The first of them in APNAP order may not pick what they
  picked again while the state recurs.
- **Rejected**: Counting an unasked pick as involvement, which refuses a player
  their only option while another involved player could still vary theirs.
- **Site**: `Parun.Engine.Resolve.Arms.Zones.repeatIf` and
  `Parun.Engine.Resolve.Common.pickByChooser`, proved by the scenarios
  `thieves-auction-refuses-the-active-player-a-stranded-aura-both-players-chose`
  and
  `thieves-auction-goes-on-for-an-aura-that-can-enter-and-ends-on-one-that-cannot`.
- **Issue**: #6179.

## Whether attack left closes up over a seat that emptied

- **Question**: CR 803.1a and 803.1b let a player attack only the opponent seated
  immediately beside them. After a seat empties, is that still measured over it on
  later turns?
- **Rules**: CR 801.2c, 803.1a, 803.1b, 807.2, 807.4h; CR of 2026-11-06.
- **Decision**: Yes, for the rest of the game. A player whose neighbour left can't
  attack again.
- **Rejected**: Closing up as the next turn begins, as range of influence does (CR
  801.2c's Example, 807.4h). The 2026-11-04 audit preferred this: one reading of
  "seat" across a game, and no player locked out by an unrelated concession.
- **Site**: `Parun.Engine.Combat.attackableOpponents`' `Leftward` and `Rightward`
  arms. The scenarios `attack-option-left-seat-empty` and
  `attack-option-right-seat-after-departure` stop at the same turn; no test reaches
  a later one.
- **Issue**: none.

## Whether the player to your left closes up over a seat that emptied

- **Question**: Bowie Base One names "the player to your left". After that
  player leaves the game, is it the next player still in the game, or nobody?
- **Rules**: CR 101.4, 102.1, 103.1, 800.4a, 800.5, 801.2c; CR of 2026-11-06.
- **Decision**: The nearest player still in the game seated to the left.
- **Rejected**: Nobody, until the game ends. Turn order (CR 101.4, 103.1)
  passes over the departed seat, as range of influence (CR 801.2c) and Grand
  Melee's markers ("Which seats Grand Melee's three-seat window counts") do;
  attack left's reading ("Whether attack left closes up over a seat that
  emptied") reads a variant's seat rule, which a card's player reference is not.
- **Site**: `Parun.Engine.Filter.leftOfAnchor`, filled by `contextIn`'s
  `seated`. The scenario `bowie-base-one-goads-a-creature-of-the-player-to-your-left`.
- **Issue**: none.

## Whether a Grand Melee game keeps a turn marker

- **Question**: CR 807.4a gives one turn marker for each full four players, so
  fewer than four players have none. Does a game below four players stop?
- **Rules**: CR 807.4, 807.4a, 807.4e, 807.4g; CR of 2026-11-06.
- **Decision**: No. At least one marker remains: the count is never below one,
  and the last marker is never removed.
- **Rejected**: No markers, which leaves nobody able to begin a turn and a game
  that can't end.
- **Site**: `Parun.Engine.GrandMelee.markersFor` and `remove`. No test reaches
  fewer than four players.
- **Issue**: #3003.

## Which seats Grand Melee's three-seat window counts

- **Question**: CR 807.4d stops a player beginning their turn while a marker is
  in "the three seats to their left". Does a departed player's seat count as
  one of the three?
- **Rules**: CR 801.2c, 807.4d, 807.4h; CR of 2026-11-06.
- **Decision**: No. The window is the three nearest players still in the game.
- **Rejected**: Counting departed seats, which lets markers bunch up as the
  table empties. CR 807.4d's purpose is to keep each holder's range of
  influence (CR 807.2a) clear of the others, and range closes up over a departed
  seat (CR 801.2c, 807.4h).
- **Site**: `Parun.Engine.GrandMelee.crowded`. `Parun.GrandMeleeSpec`'s "CR
  807.4d a marker waits while another is within three seats on its left".
- **Issue**: #3003.

## When a departed Grand Melee player's turn would have begun

- **Question**: CR 800.4m ends a departed player's "until your next turn"
  effects when that turn would have begun. In Grand Melee, which turns are in
  progress depends on the markers (CR 807.4c, 807.4d), so when is that?
- **Rules**: CR 800.4k, 800.4m, 807.4c, 807.4d; CR of 2026-11-06.
- **Decision**: When the marker that passed their seat begins its next turn,
  for the next player to their left.
- **Rejected**: As they leave, which ends the effect before any turn would
  have begun.
- **Site**: `Parun.Engine.Engine.beginMarked`'s `departedSeats`. No test
  reaches it.
- **Issue**: #3003.

## In what order Grand Melee's running turns are asked

- **Question**: Every marker holder's turn runs at once (CR 807.4b), each over
  its own stack (CR 807.5), so several players can hold priority at one
  moment. Whose decision comes first?
- **Rules**: CR 101.4, 117.3d, 117.4, 500.12, 807.4b, 807.4d, 807.4e, 807.5,
  807.5a, 807.5b; CR of 2026-11-06.
- **Decision**: One unit at a time, round robin over the running turns in
  marker-number order from the turn worked last, a unit being a step's start,
  one priority decision or a step's end. Turns that begin together begin in
  number order. A turn running alone takes its step whole. A holder reached
  with priority for several stacks picks the one the decision is on
  (CR 807.5b), and the round goes on from that one.
- **Rejected**: A random order, which no rule asks for and which adds a draw to
  every window. An order a player chooses, which no rule gives anyone. Each
  turn running until its stack is quiet, which starves the others and makes
  one marker win every race. Numbers are the only order the CR supplies
  (CR 807.4b, 807.4e); CR 101.4 orders choices within one event, and CR 117.3d
  leaves a holder only acting or passing.
- **Site**: `Parun.Engine.Engine.runMarkedUnit`, `chooseStack` and
  `beginReady`. `Parun.GrandMeleeSpec`'s "CR 807.4b both running turns'
  questions alternate", "CR 807.4d eight players take turns 0, 4, 1, 5, ..."
  and "CR 807.5b a player with priority for several stacks chooses one".
- **Issue**: #6117.

## Which turn a Grand Melee read of the active player means

- **Question**: CR 102.1's active player is "the player whose turn it is",
  and in Grand Melee several turns run at once (CR 807.4). Which one does a
  question about the active player mean?
- **Rules**: CR 102.1, 500.1, 807.4, 807.4b, 807.5; CR of 2026-11-06.
- **Decision**: Two readings. An anchor read -- who takes the turn's actions,
  APNAP, who gets priority first, "the active player" an effect names, a step
  paired with its player (sorcery timing, an untap step, combat) -- is the
  turn the question arises in, the worked one. A relation read -- "your turn",
  a restriction's or trigger's turn scope -- holds of any running turn, a
  window beside it read off that same turn.
- **Rejected**: The anchor reading for both, under which Gideon Blackblade
  stops being a creature during its controller's own turn whenever another
  turn's question is asked. The relation reading for both, under which Siren's
  Call's "the active player" names two players and sorcery timing pairs one
  turn's step with another's player.
- **Site**: `Parun.Engine.Turn.isActive`, `hasTurnRunning`,
  `duringRunningTurn` and `hasTrait` (an extra turn, a relation read: Medomai
  the Ageless's "during extra turns"). `Parun.GrandMeleeSpec`'s "CR 807.4 it
  is your turn while your marker's turn runs", "CR 807.4 Angry Mob counts on
  its controller's running turn" and "CR 807.4 Medomai can't attack while
  another marker's extra turn runs".
- **Issue**: #6117, #11235.

## Which stack and turn a resolving Grand Melee object names

- **Question**: An effect may name "the stack" or "the turn" (Time Stop, CR
  725.1b; CR 725.2b), and in Grand Melee there is one of each per marker
  (CR 807.5). Which?
- **Rules**: CR 405.1, 608.2, 725.1, 725.2, 807.5, 807.5b; CR of 2026-11-06.
- **Decision**: The resolving object's own marker's: its stack and its turn.
- **Rejected**: Every stack, under which Time Stop exiles spells on turns it
  doesn't end. CR 807.5b keeps a spell's targets on its own stack, and this
  reading keeps its untargeted reach there too.
- **Site**: `Parun.Engine.Resolve.Arms.Counters.endTurn` and
  `Parun.Engine.Resolve.Slots`' each-spell arms, which read
  `TurnRegisters.stack`. `Parun.GrandMeleeSpec`'s "CR 725.1b Time Stop ends only
  its own marker's turn".
- **Issue**: #6117.

## What "this turn" and "last turn" read in Grand Melee

- **Question**: With several turns running (CR 807.4b), which turn's history
  does "this turn" read, and which turn is "last turn"?
- **Rules**: CR 500.7, 608.2i, 807.2a, 807.4b; CR of 2026-11-06.
- **Decision**: "This turn" reads every running turn's history combined, in
  event order. "Last turn" is the turn that ended most recently.
- **Rejected**: The worked turn alone, which makes a "this turn" static
  ability change as the scheduler moves between turns
  (`Parun.Engine.Engine.runMarkedUnit`). The controller's own turn, which
  most seats are not taking. The turn of the marker whose range covers the
  controller, which CR 807.2a's range of 1 leaves some seats without.
- **Site**: `Parun.Engine.Turn.eventsThisTurn` and its tally siblings, and
  `Parun.Engine.Engine.closeTurn` (`History.pastTurns`).
  `Parun.GrandMeleeSpec`'s "CR 608.2i this turn reads every running Grand
  Melee turn".
- **Issue**: #6117, #6538.

## Which stack a Grand Melee trigger goes on

- **Question**: CR 807.5b places a trigger only for a controller with
  priority for several stacks. Who has it at placement, when nobody holds
  priority (CR 117.5)? Which stack does any other trigger go on?
- **Rules**: CR 117.4, 117.5, 603.3, 807.5, 807.5b; CR of 2026-11-06.
- **Decision**: A controller holding priority in another running turn's
  window chooses between that stack and the worked turn's, unless an object
  on a stack caused the trigger; a choice of a parked stack restarts its
  passes. Every other trigger goes on the stack of the turn in which its
  event happened.
- **Rejected**: Every stack whose marker or objects are in the controller's
  range (CR 807.5a), which asks at nearly every trigger and disagrees with
  the casting choice's "holding priority". Leaving a parked stack's passes
  standing, which can resolve a trigger some players never saw. A fixed
  marker's stack, such as the lowest number, which puts a trigger far from
  the action that caused it.
- **Site**: `Parun.Engine.Engine.placeChosen`, over the worked turn's log.
  `Parun.GrandMeleeSpec`'s "CR 807.5b a trigger's controller with priority
  for several stacks chooses one" and "CR 807.5b a trigger a stack object
  caused goes on that stack".
- **Issue**: #6117, #6561.

## Whether Grand Melee's cleanup and pool emptying reach every turn

- **Question**: CR 514.2 removes damage from "all permanents" and ends "until
  end of turn" effects, and CR 500.5 empties every player's pool, as one
  marker's step ends while other turns run (CR 807.4b). Do they reach the
  other turns' permanents and players?
- **Rules**: CR 500.5, 514.2, 807.4b; CR of 2026-11-06.
- **Decision**: Yes, literally all.
- **Rejected**: Scoping them to the ending turn's marker: scoping "until end
  of turn" while damage stays global brings back the shrinking kill a
  cleanup otherwise prevents (a pumped creature's damage outliving its pump).
- **Site**: `Parun.Engine.Engine.cleanupSecondAction` and `endStep`. No test
  reaches it.
- **Issue**: #6117.

## Whether Alternating Teams teammates review hands across an emptied seat

- **Question**: CR 811.5 lets teammates review each other's hands only while
  "sitting next to each other". Once the seat between them empties, when are
  they?
- **Rules**: CR 801.2c, 811.4, 811.5; CR of 2026-11-06.
- **Decision**: As the next turn begins, when CR 801.2c closes the seat. Until
  then the departed player's seat still separates them.
- **Rejected**: At once, as the player leaves: CR 811.4's "seated next to"
  closes up a turn later (`Parun.Engine.Combat.attackableOpponents`), and the
  variant should have one reading of its seating.
- **Site**: `Parun.Engine.Visibility.reviewsHandOf`. The scenario
  `cr-811-5-a-teammate-reviews-a-hand-once-the-seat-between-them-closes`.
- **Issue**: #6171.

## Whether a player leaving ends a control-on-entry replacement

- **Question**: CR 800.4a ends "any effects which give that player control
  of any objects" when they leave. Does that reach a floating replacement
  making permanents enter under their control (Gather Specimens), for objects
  that do not exist yet?
- **Rules**: CR 800.4a, 109.5, 616.1b, 800.4b; CR of 2026-11-06.
- **Decision**: Yes. The departing player's control-on-entry rows end; their
  other rows, such as shields, stay. CR 800.4b stays the backstop for other
  entries naming a departed player.
- **Rejected**: Leaving the row for CR 800.4b to catch each entry: its
  "remains in its current zone" cannot be expressed once the entrant is
  materialised, and a surviving row stays a CR 616.1b candidate beside live
  ones.
- **Site**: `Parun.Engine.Departure.controlEffectsEnd` and
  `givesControlOnEntryTo`, proved by `Parun.ReplacementSpec`'s "CR 616.1b a
  departed player's row is not a candidate, so carol is not asked" and the
  scenario "CR 800.4a a departing player's shield is not a control effect, so
  it stays".
- **Issue**: #592.

## Which range a tally of what happened reads through

- **Question**: CR 801.11 hides events outside a controller's range; CR 800.4i
  and the rulings below keep a departed player's record. Under a limited range,
  (a) does a tally over an earlier turn use the range now or the range when the
  event happened, given CR 801.2c re-determines it as each turn begins and a
  player who left before this turn holds no seat? (b) Does damage or a loss
  count when its source is outside the range and the player it happened to is
  inside?
- **Rules**: CR 801.11, 801.2c, 801.7a, 800.4i, 801.18; CR of 2026-11-06.
  Rulings: Skewer the Critics (2024-01-12), Florian, Voldaren Scion
  (2021-09-24), Tymna the Weaver, Chandra's Incinerator. None speaks to a
  limited range.
- **Decision**: (a) the range as the tally is read. A seat emptied this turn is
  judged by where it stood, CR 801.7a's reading; a player who left in an earlier
  turn is in nobody's range, so Feast on the Fallen does not see them. (b) The
  cut asks only about the player the tally names: "an opponent who was dealt
  damage" is information about that opponent, so an in-range opponent counts
  whoever dealt it.
- **Rejected**: (a) the range when the event happened. The text allows it equally;
  it lost on cost, needing last turn's seats kept for a board needing both a
  limited range and a departure. (b) Requiring the whole event in range: that is
  CR 801.7's wording for a trigger event, and CR 801.11 does not repeat it.
- **Site**: `Parun.Engine.Count.historyPlayersFor`; scenarios
  `feast-on-the-fallen-does-not-see-a-seat-emptied-last-turn-under-a-range`
  and `furious-spinesplitter-counts-damage-from-a-source-outside-range`.
- **Issue**: #5878.

## Which active player a targeting ability names under shared team turns

- **Question**: Arcum's Whistle, Nettling Imp and Norritt target "creature the
  active player has controlled continuously since the beginning of the turn".
  Under shared team turns CR 805.9 has the ability's controller choose which
  active player that is as the effect is applied, after CR 608.2b's recheck.
  Is the target judged against one named player, and may the controller name
  an active player other than the target's controller, so that on the Whistle
  "that player" who may pay is someone else?
- **Rules**: CR 805.9, 805.4a, 601.2c, 608.2b, 608.2c; CR of 2026-11-06. The
  cards' rulings (Arcum's Whistle 2013-09-20, Nettling Imp 2004-10-04) are on
  combat, not teams.
- **Decision**: The target names the player. Both checks admit a creature of
  any active player, and as the effect applies the only active player the text
  can refer to is the one who has controlled the target since the turn began,
  its controller; the controller is not asked. On the Whistle that player pays.
- **Rejected**: Naming one player at CR 608.2b's recheck and judging the target
  against them: CR 805.9 places the choice when the effect is applied, after the
  recheck, and it would let a controller turn their own ability into a no-op.
  Naming any active player as the effect applies: it makes "that player" one
  the text's own description of the target does not fit.
- **Site**: `Parun.Engine.Filter.matches`'s `ControlledByRole` arm and
  `data/cards/arcums-whistle.json`'s `HolderOfBound` payer, proved by the
  scenario "CR 805.9 Arcum's Whistle asks the target's controller to pay, the
  active player its target names".
- **Issue**: #5458.

## Who owns a face-up card off the communal planar deck

- **Question**: Under the single planar deck option the planar controller owns
  every card in the planar deck (CR 901.15b). Who owns a plane or phenomenon
  once it is turned face up, and so is no longer in the deck? It decides what
  leaves with a departing player (CR 800.4a, 901.10).
- **Rules**: CR 901.6, 901.10, 901.15b, 312.5, 800.4a, 800.4p; CR of
  2026-11-06. No ruling.
- **Decision**: The player who moved it off the deck, the planar controller
  then. It keeps that owner while face up: nothing transfers ownership on the
  way off the deck, and CR 901.15b names only cards in the deck.
- **Rejected**: (a) Whoever is planar controller now, so a face-up card never
  leaves with a departing player: CR 901.15b's reach is the deck, which CR 312.5
  says the card has moved off. (b) CR 901.6's "the player who started the game
  with it in their planar deck", read as the first planar controller: it makes
  the starting player own a card a later player turned up and has never held.
- **Site**: `Parun.Engine.Planechase.turnUpTop`, proved by
  `Parun.PlanechaseSpec`'s "CR 901.15b a face-up card is owned by the planar
  controller who turned it up".
- **Issue**: #5061.

## A silenced entry silences its departure

- **Question**: Hushwing Gryff's "creatures entering don't cause abilities to
  trigger" names the entry. A creature card returned from a graveyard to the
  battlefield is one zone change, which a "whenever a card leaves your
  graveyard" ability (Spirit Mascot, Kishla Skimmer) also watches. Does that
  ability trigger?
- **Rules**: CR 603.6a, 603.6c, 603.10a, 613.11; CR of 2026-11-06. Rulings:
  Hushwing Gryff, Torpor Orb and Tocatli Honor Guard ("the trigger event
  doesn't have to specify 'creatures' entering"), Hushbringer 2019-10-04 (a
  "leaves the battlefield" trigger does not trigger on a creature dying).
- **Decision**: No. Every trigger the entering zone change satisfies is
  silenced, whichever side of the move its condition names. By the same
  reading, Yarok, the Desecrated (CR 603.2d) makes every such trigger of a
  permanent its controller controls trigger an additional time.
- **Rejected**: Silencing only the CR 603.6a enters abilities. The entry rulings
  say the event need not be phrased as creatures entering, and Hushbringer's
  ruling silences the other-side wording ("leaves the battlefield") of a
  silenced dying. Reading the entry half by that mirror leaves no ground for
  sparing the departure half.
- **Site**: `Parun.Engine.Event.Match.entryTriggers` and
  `additionalMoveTriggers`. Proved by the scenarios "Hushwing Gryff silences
  a leaves-your-graveyard trigger on a reanimated creature" (Spirit Mascot),
  "Hushwing Gryff silences a reanimated card's own leaves-your-graveyard
  trigger" (Oglor's grant) and
  yarok-the-desecrated-doubles-a-leaves-your-graveyard-trigger-on-a-reanimated-creature.
- **Issue**: #5713.

## An entry's own triggers are the zone change's

- **Question**: A permanent can enter with counters on it (a Saga's lore
  counter, CR 715.3a) or attached to something (an Aura). A chapter I ability,
  or a "whenever counters are put" or "becomes attached" ability, triggers on
  that. Does a permanent entering "cause" it, so that Yarok, the Desecrated
  makes it trigger an additional time and Hushwing Gryff silences it?
- **Rules**: CR 603.2c, 603.2d, 603.6a, 603.6d, 613.11, 122.6, 303.4f, 608.3c,
  715.2b, 715.3a; CR of 2026-11-06. No ruling: none of Yarok, Panharmonicon, Elesh Norn, Mother of
  Machines, Torpor Orb or any Saga has one on it.
- **Decision**: No. Only abilities triggering on the zone change itself are
  multiplied or silenced. A counter put as the permanent enters is part of the
  entry event (CR 603.6d, 715.3a) and an attachment made as it enters comes with
  the move (CR 303.4f, 608.3c), but the trigger event of such an ability is the
  counter or the attachment, not the permanent entering (CR 715.2b, 122.6; The
  Raven's Warning, 2021-02-05).
- **Rejected**: Treating every event that happens because a permanent entered
  as caused by the entry. CR 715.2b's trigger event is the lore counter being
  put, which CR 122.6 counts whether or not the Saga is entering, so the
  entry is at most its occasion.
- **Site**: `Parun.Engine.Event.Match.entryTriggers` and
  `additionalMoveTriggers`, which `Parun.Engine.Event.Trigger.eventTriggers`
  asks only of a move onto the battlefield. Proved by the scenario
  yarok-the-desecrated-doesn-t-double-a-saga-s-chapter-i.
- **Issue**: #5837.

## Whether assigning no combat damage beats assigning toughness

- **Question**: Gauntlets of Light's creature assigns combat damage equal to its
  toughness; Cloak of Confusion's may has it assign none this turn. Neither
  changes a characteristic (CR 613.11). Does the newer win, does none hold
  whichever came first, or does its controller choose?
- **Rules**: CR 510.1a, 613.11; CR of 2026-11-06. No ruling on either card.
  Narod, the Beige Flower's, of 2024-11-08 (Mystery Booster 2 playtest): "If
  there are multiple effects that attempt to modify how a creature assigns
  combat damage, that creature's controller chooses which effect applies", its
  example being Narod and Doran, the Siege Tower.
- **Decision**: None holds. CR 613.11's timestamp order applies both, and either
  order gives none: the toughness effect changes which number CR 510.1a reads,
  and the other says no number is assigned.
- **Rejected**: Last timestamp wins, under which a toughness effect arriving after
  the may would restore the damage the player traded away. The controller's
  choice, Narod's ruling: its words reach this pair, so the rejection rests on
  scope alone. It is a playtest card's note, those notes assuming "basic game
  rules would be updated", and neither the CR nor a printed card's ruling gives
  the choice. Under it a player who took the may could force the discard and
  still deal toughness damage; adopting it means a prompt at CR 510.1, not this
  order.
- **Site**: `Parun.Engine.Projection`'s `AssignCombatDamage` arm, by
  `CombatDamageAmount`'s order, proved by the scenarios
  "assigning-no-combat-damage-beats-an-older-toughness-marker" and "...-newer-...".
- **Issue**: #5462.

## Whether a total cost of {0} opens a mana window

- **Question**: Ornithopter's total cost is {0}. Does it "include a mana payment",
  giving its caster a chance to activate mana abilities (and Channel's life for
  mana) between choosing targets and paying? Observable: a mana ability that
  sacrifices a spell's target can be activated mid-cast only if it does.
- **Rules**: CR 118.5, 601.2f, 601.2g, 602.2b, 605.3a; CR of 2026-11-06. No ruling.
  CR 601.2f calls a reduced mana component {0}, and CR 118.5 says such a cost
  "requires no resources" and is still paid by acknowledging it. A cast with no
  mana cost to pay at all (CR 118.9) has no mana payment, forced.
- **Decision**: No window. A cost requiring no mana asks for no mana payment.
  Covers a printed {0}, a reduction to it, an alternative cost of {0}, X
  announced as 0, and Phyrexian symbols all announced as life (Mutagenic Growth).
- **Rejected**: A window at {0}, reading "mana component" as a mana payment of
  nothing. It splits a printed {0} from a free cast, which `Cost.mana` does not
  (`data/cards/ornithopter.json`'s cost is empty), and from a combat toll of {0},
  where CR 508.1i's and CR 509.1e's "If any of the costs require mana" forces no
  window.
- **Site**: `Cost.requiresNoMana`, read by `Cost.paySubstitutingReadingThen` and
  `Cost.payToll`, proved by the scenarios
  channel/channel-asks-nothing-of-a-free-cast,
  channel/channel-asks-nothing-when-x-is-zero,
  channel/channel-asks-nothing-of-a-gate-of-zero,
  channel/channel-asks-nothing-of-phyrexian-mana-paid-in-life and, for the toll,
  channel/channel-asks-nothing-of-a-toll-of-zero.

## Who pays Quenchable Fire's price once the planeswalker changes hands

- **Question**: Quenchable Fire's target is a planeswalker, which changes
  controllers before the caster's next upkeep. "That planeswalker's controller
  pays {U}": the player who controlled it as the spell resolved, or whoever
  controls it when they pay? The card's rulings speak only of a targeted player.
- **Rules**: CR 116.2c, 608.2c (CR of 2026-11-06).
- **Decision**: The controller as the spell resolves. The offer's seat is sampled
  once, as for every CR 116.2c offer.
- **Rejected**: Whoever controls it at payment, under which the offer moves with
  the planeswalker. The sentence names no later moment to ask again.
- **Site**: `Parun.Types.UntilPaid`'s `payer`, sampled by `Parun.Engine.Expiry.arm`.
  No test changes the planeswalker's controller.
- **Issue**: #6084.

## Whether a permanent's counters are divided among simultaneous damage

- **Question**: Rock Hydra has 3 +1/+1 counters and two creatures deal it 2 each
  at once, one with lifelink. "For each 1 damage ... if it has a +1/+1 counter
  on it" names no order. Does each event see all 3, and if not, who says which
  damage the counters stop? The lifelink observes it.
- **Rules**: CR 615.7, 615.10, 616.1 (CR of 2026-11-06). CR 615.7's division is
  of a shield a resolution made, CR 615.10's static effect holds no count, and
  the card's rulings don't speak to it.
- **Decision**: One supply, 1 counter for 1 damage, divided by the Hydra's
  controller as CR 615.7 divides a shield.
- **Rejected**: Each event reading all the counters, as CR 615.10's static
  shield applies separately: it would stop 4 damage for 3 counters. An order
  fixed by the engine: that makes a player's choice.
- **Site**: `Parun.Engine.Replacement`'s `allocationSupply`. The scenarios
  rock-hydra-divides-its-counters-away-from-the-lifelink and
  rock-hydra-divides-its-counters-onto-the-other-blocker.
- **Issue**: #6276.

## Camouflage's piles are block requirements

- **Question**: "Each creature in a pile that can block the creature that pile
  is assigned to does so." Where a pile's creatures can each block its attacker
  but not all together (Charging Rhino), or a block costs something (Archangel
  of Tithes), which block? And under Odric, Master Tactician, who divides?
- **Rules**: CR 509.1, 509.1b, 509.1c, 613.11, 700.3 (CR of 2026-11-06). The
  card has no rulings.
- **Decision**: The defending player still declares blockers, barred from any
  pair a pile does not hold, with each pile's pair a CR 509.1c requirement:
  the declaration must obey as many as can be, a cost to block excusing one.
  Where obeying them all is legal and free, it is made without asking. A later
  Odric row hands both the division and that declaration to its controller,
  in CR 613.11's timestamp order.
- **Rejected**: Each pile's able creatures blocking regardless, which builds
  an illegal block. The engine choosing among the ways to obey: that makes a
  player's choice. Dropping a pile that can't block whole, as Forge does,
  which blocks with fewer than can.
- **Site**: `Parun.Engine.Combat`'s `blockScopeGiven`, `blockCeilingGiven`
  and `pileChooser`. The scenarios under `data/scenarios/camouflage/`.
- **Issue**: #5464.

## Where a skipped Grand Melee turn leaves its marker

- **Question**: In Grand Melee a player's turn comes when a turn marker
  reaches them (CR 807.4c). If an effect makes them skip that turn, what does
  the marker do?
- **Rules**: CR 500.11, 614.10, 807.4c, 807.4d, 807.4i (CR of 2026-11-06).
- **Decision**: As at the end of a turn they took: CR 807.4c's handoff runs,
  so the marker passes left (or stays, for a pending extra turn), and its new
  holder begins when CR 807.4d lets them.
- **Rejected**: The marker staying with the skipping player, who then has no
  turn under it and stalls it.
- **Site**: `Parun.Engine.Engine.beginMarked`. `Parun.GrandMeleeSpec`'s
  "CR 500.11 a skipped turn passes its marker on".
- **Issue**: #5746.

## The middle seat of an even-sized Emperor team

- **Question**: CR 809.2 seats each emperor "in the middle of the team", and
  CR 809.6 allows equally sized teams of any size. Which seat is the middle of
  a team of four?
- **Rules**: CR 809.2, 809.6, 809.6a (CR of 2026-11-06).
- **Decision**: Either of its two centre seats. The team picks its own order
  (CR 809.2), so the setup refuses only an emperor off both.
- **Rejected**: One of the two, by analogy with CR 808.4's "to the left of its
  midpoint": that rule picks who goes first, not where anyone sits, and
  either seat has one general on one side and two on the other.
- **Site**: `Parun.Engine.Seating.emperorFault`. `Parun.SeatingSpec`'s "CR
  809.6 an even-sized team's emperor sits in either centre seat".
- **Issue**: #4497.

## What Goblin Bookie's reflip is

- **Question**: No rule defines a reflip. Is Goblin Bookie's "reflip any coin"
  the same coin flipped again, or a new CR 705.1 flip by the player who
  activated it? The answer decides whether the flipper calls again, whether
  "whenever you flip a coin" sees one flip or two, whether Krark's Thumb
  doubles the reflip, and whose flip a reflip of another player's coin is.
- **Rules**: CR 705.1, 705.2, 705.3, 614.1a (CR of 2026-11-06); the card has
  no rulings. Pippa, Duchess of Dice's ruling makes a reroll a new roll by the
  rerolling player and says nothing about coins.
- **Decision**: The same coin, flipped again by its flipper under the same call.
  The first face is discarded and records nothing, so the coin is one CR 705.1
  event. No replacement applies to the reflip, and Krark's Thumb's ignore is
  chosen once the coins it flipped are done being reflipped.
- **Rejected**: A new flip by the reflipping player, on the analogy of Pippa's
  reroll: "reflip" names a coin already flipped, not an instruction to flip one,
  and CR 705.2 lets only the flipper win or lose, which a flip by another player
  could not satisfy for the original instruction.
- **Site**: `Parun.Engine.Event.Flip.settleCoins`, through
  `Parun.Engine.Resolve.Effect.reflipWindow`. Proved by the scenarios
  `coin/cr-705-1-goblin-bookie-reflips-another-player-s-won-flip` and
  `coin/cr-705-1-goblin-bookie-reflips-one-of-krark-s-thumb-s-coins-before-the-flipper-keeps-one`.
- **Issue**: #4017.

## Which printing a deck list's bare name brings

- **Question**: CR 718.1 lets two printings of one Attraction light different
  numbers. A deck list line naming only the card says which card, not which
  printing. Which lights does it bring?
- **Rules**: CR 718.1, 718.2 (CR of 2026-11-06); nothing official reads deck
  lists.
- **Decision**: The card's first printing in data/printings.json, by set code
  then collector number. A `(SET) NUMBER` suffix names one exactly.
- **Rejected**: No lights, which brings an Attraction no roll ever visits;
  the most recent or cheapest printing, which the table cannot order without
  more data and which a new set would silently change.
- **Site**: `Parun.DeckList.printingOf`, through `firstPrintings`. Proved by
  `Parun.DeckList`'s "CR 718.1 a bare name is the card's first printing".
- **Issue**: #4118.

## What a short attack spends of Desert Were-Worm's first time

- **Question**: "Whenever you attack with creatures with total power 12 or
  greater for the first time each turn": does an earlier declaration this turn
  that fell short of 12 spend the first time?
- **Rules**: CR 508.3c, 508.3d (CR of 2026-11-06); the card's one ruling reads
  power as declared and says nothing of earlier declarations.
- **Decision**: No. "For the first time each turn" narrows the trigger event
  (Parun.Types.TriggerFrequency), and the event is an attack reaching the total,
  so only an earlier declaration that reached it spends the turn's first time.
- **Rejected**: The player's first declaration of the turn, reaching the total
  or not, which reads "for the first time" as qualifying "you attack" alone and
  leaves the total a condition the ability checks afterwards.
- **Site**: `Parun.Engine.Event.Match.attacks`, the Declaration arm's
  FirstTimeEachTurn case, and `armMatches`' DealsDamage arm alike (Stensia's
  earlier damage, judged as its source then was). Proved by data/scenarios's
  cr-508-3c-desert-were-worm-triggers-on-a-later-attack-after-one-short-of-12.
- **Issue**: #6694.

## Whether copying an activation that never reached the stack copies anything

- **Question**: Goblin Bookie's reroll is activated and resolved inside a die
  roll's window and never becomes an object on the stack
  (`Parun.Engine.Resolve.Effect.activateWhileRolling`). Rings of Brighthearth's
  "copy that ability" triggers on it. Does the copy put Bookie's ability on the
  stack, as a copy of an ability countered while the trigger waits is made from
  its last known information?
- **Rules**: CR 113.7a, 602.2b, 605.3b, 608.2h, 707.10 (CR of 2026-11-06); the
  cards have no rulings on it.
- **Decision**: No. "That ability" names no object, so the copy copies nothing;
  the {2} may still be paid.
- **Rejected**: A copy made from the ability's printed text: CR 707.10 copies
  an ability's characteristics and the decisions made for it, and CR 608.2h's
  last known information is of an object that existed, which this never was.
- **Site**: `Parun.Engine.Event.Binding.eventBindingsOver`' AbilityActivated arm,
  leaving `Binding.thatAbility` unbound. Proved by the scenario
  `rings-of-brighthearth-copies-nothing-of-a-goblin-bookie-reflip`.
- **Issue**: #5733.

## Whether a restart or a subgame keeps what was noted during the draft

- **Question**: CR 905.2b lets abilities refer to draft notes "during the
  game". Does a game CR 728 restarts, or a CR 730 subgame, still read them?
- **Rules**: CR 728.1, 730.1b, 730.2, 905.1d, 905.2b (CR of 2026-11-06); the
  cards' rulings speak only of whose notes are read.
- **Decision**: Yes. The notes are made before any game of the draft begins,
  so neither game created them, and CR 730.1b's bar is on effects and
  definitions created in a game.
- **Rejected**: Only the Conspiracy Draft game reads them: CR 905.2b names no
  such limit, and a restarted game or subgame is played with the same pool.
- **Site**: `Parun.Engine.Setup.resetPlayers`, which leaves
  `Player.draftNotes` alone. Proved by `Parun.SetupSpec`'s "CR 905.2b
  createDeck records the draft notes, and a subgame keeps them".
- **Issue**: #4006.

## Whom Attuma's Merfolk attack

- **Question**: Attuma, Atlantean Warlord's "whenever one or more Merfolk you
  control attack a player" in multiplayer: once per declaration, or once per
  player the Merfolk attack?
- **Rules**: CR 508.3b, 508.3d, 508.3e (CR of 2026-11-06); the card has no
  rulings.
- **Decision**: Once per player attacked by at least one of your Merfolk, CR
  508.3e's arity with the attackers narrowed: "attack a player" names the
  attacked, as "[a player] attacks [another player]" does.
- **Rejected**: Once per declaration, CR 508.3d's arity: that rule's wording
  names no attacked player.
- **Site**: `Parun.Engine.Event.Match.attacks`' Attacked arm, its count read
  over `Parun.Engine.Event.Binding.attackedBy`. Proved by the scenario
  `attuma-draws-once-per-player-its-merfolk-attack`.
- **Issue**: #6820.

## How often Rigo draws for a player and their planeswalker

- **Question**: Rigo, Streetwise Mentor's "whenever you attack a player or
  planeswalker with one or more creatures with power 1 or less", when such
  creatures attack an opponent and that opponent's planeswalker: once, or once
  for each?
- **Rules**: CR 506.3, 508.3b, 508.3d, 508.3e (CR of 2026-11-06); the card's
  rulings are shield counters' alone.
- **Decision**: Once per player or planeswalker attacked by at least one such
  creature, as "Whom Attuma's Merfolk attack" reads CR 508.3e: the trigger
  names the attacked, now a player or a planeswalker.
- **Rejected**: Once per declaration, CR 508.3d's arity, for that entry's
  reason; and once per player, folding a planeswalker into its controller as
  CR 508.5 does: the printed text counts the planeswalker apart.
- **Site**: `Parun.Engine.Event.Match.attacks`' Attacked arm. Proved by the
  scenario
  `rigo-streetwise-mentor-draws-per-player-or-planeswalker-a-small-creature-attacks-not-per-battle`.
- **Issue**: #8950.

## Does a permission's entry rider outlive its source?

- **Question**: Leonardo, Sewer Samurai's static ability lets a creature spell
  be cast and says "that creature enters with a finality counter on it". CR
  611.3a-b end a static ability's effect with its source, and CR 611.3d's
  exception names only a granted ability. Does the counter arrive when
  Leonardo left while the spell was on the stack?
- **Rules**: CR 611.3a, 611.3b, 611.3d, 614.1d, 614.12, 400.7h; CR of
  2026-11-06.
- **Decision**: Yes. The rider is fixed to the spell as it is cast, as CR
  611.3d's ability is, and applies as that spell's permanent enters whatever
  became of the source.
- **Rejected**: Reading the source's ability as the permanent enters: Kess,
  Dissident Mage's ruling ("losing control of Kess won't affect the spell ...
  it will be exiled") keeps the same template's rider past the permission, and
  a rider that follows the spell for a granted ability but not for a counter
  would split one sentence shape in two.
- **Site**: `Parun.Engine.Cast.installPermissionEntry`, proved by the scenario
  `cr-614-1d-leonardo-s-finality-counter-reaches-a-creature-that-resolves-after-leonardo-died`.
- **Issue**: #7058.

## Whether a replaced copy effect's exceptions reach Mirrormind Crown's copies

- **Question**: Multiversal Incursion would create copies that "aren't
  legendary". Mirrormind Crown replaces that creation with "that many tokens
  that are copies of equipped creature". Equipped to a legendary creature, are
  the Crown's copies legendary?
- **Rules**: CR 614.6, 707.2, 707.9b (CR of 2026-11-06); the Crown's rulings
  say its tokens copy what is printed on the equipped creature and nothing
  else, and say nothing of the replaced effect's exceptions.
- **Decision**: Yes. An exception is part of the copiable values of the tokens
  the replaced event would have made (CR 707.9b), and that event never happens
  (CR 614.6); the Crown's own instruction states none.
- **Rejected**: Carrying the exception over the way "tapped and attacking"
  still reaches a substituted token (Draconic Visitor's ruling): that ruling
  is about what the creating effect does with its tokens, not what they are.
- **Site**: `Parun.Engine.Event.Core.apply`, the TokenR arm's InsteadCopies case.
  Proved by the scenario
  `mirrormind-crown-s-copies-of-a-legendary-creature-stay-legendary-under-multiversal-incursion`.
- **Issue**: #7109.

## Which creatures Twilight Diviner's "they" are in a batch only partly from a graveyard

- **Question**: "Whenever one or more other creatures you control enter, if they
  entered or were cast from a graveyard, create a token that's a copy of one of
  them." When one event puts a creature onto the battlefield from a graveyard
  beside one from elsewhere, does the ability trigger, and which is "one of
  them"?
- **Rules**: CR 603.2c, 603.4, 603.6a; CR of 2026-11-06. No ruling on the card
  picks one (Scryfall, 2026-11-13).
- **Decision**: It triggers, and "they" are the graveyard creatures alone: the
  other entrant is no candidate for the copy.
- **Rejected**: Not triggering unless every entrant qualifies, the stricter
  reading of "they", which Celes, Rune Knight's "if one or more of them"
  supports by contrast; it lost because the condition would then be a fact
  about the event, where "one of them" reads it as saying which creatures.
  Triggering with every entrant a candidate, which copies a creature the
  condition does not describe.
- **Site**: the trigger's filter in `data/cards/twilight-diviner.json`, proved on
  Ecological Appreciation by the scenario
  `twilight-diviner-copies-the-creature-found-in-a-graveyard-beside-one-found-in-a-library`.
- **Issue**: #7151, #7177.

## Whether a token creation that creates nothing spends Mirrormind Crown's first time

- **Question**: Under Worms of the Earth, Cackling Counterpart would create a
  copy of Dryad Arbor, and no token is created. Is Mirrormind Crown, on
  another creature, offered the Treasure the same player creates later that
  turn?
- **Rules**: CR 111.5, 614.1a, 614.17c (CR of 2026-11-06); Esix, Fractal
  Bloom's rulings of 2021-04-16, on the same wording, speak only of tokens
  that were created or of a choice that was offered.
- **Decision**: No. CR 111.5 calls the refused creation one a spell "would
  create", and the Crown's first time is the first such event of the turn,
  whatever came of it. So with CR 303.4g and 303.4i, which end the same way.
- **Rejected**: Counting only an event the Crown could have replaced, since
  CR 614.17c keeps every replacement off one that can't happen: the Crown
  already loses its turn to a creation it was not on the battlefield for
  (Esix's ruling), so being offered the event is not what spends it.
- **Site**: `Parun.Engine.Event.Record.noteWouldCreate`. Proved by the scenario
  `mirrormind-crown-is-spent-by-a-land-token-that-cannot-be-created`.
- **Issue**: #7171.

## Which cards a player drafted that aren't in their deck

- **Question**: Arcane Savant exiles "an instant or sorcery card you drafted
  that isn't in your deck". Parun plays no draft (#4006), so which cards
  outside a deck count as drafted?
- **Rules**: CR 100.4b, 100.4c, 400.11a, 607.2n, 905.1d (CR of 2026-11-06);
  the card's rulings of 2016-08-23 speak only of how many Savants are
  revealed.
- **Decision**: In limited play, the cards the deck list states were exiled,
  which are drawn from the card pool and checked against it like any other
  section: CR 100.4b makes every pool card outside the deck the sideboard, so
  "drafted but not in your deck" and "in your sideboard" name the same cards.
  In constructed play nothing was drafted, so no such exile is legal.
- **Rejected**: Reading the sideboard in constructed play too, since CR 100.4
  gives every format a sideboard: CR 905.1d builds a Conspiracy Draft pool by
  drafting, and a constructed sideboard was bought, not drafted. Also rejected
  asking before the first game from `Player.outsideTheGame`, which would make
  the choice the engine's rather than the deck's and cannot be checked for
  legality.
- **Site**: `Parun.Legality.exiledBeforeGame`, whose `drafted` is false for
  `RuleFamily.Constructed` alone. Proved by `Parun.LegalitySpec`'s "CR 607.2n:
  a deck exiles before the game only what its cards of the name exile".
- **Issue**: #6205.

## Which cards a rebuilt game offers to exile before shuffling

- **Question**: A restarted game and a subgame start by rule 103 again, so
  Arcane Savant's "exile an instant or sorcery card you drafted that isn't in
  your deck" is owed again. From which cards, and in which games?
- **Rules**: CR 100.4b, 400.11a, 400.11c, 607.2n, 728.1, 728.2, 728.5, 730.2,
  730.4, 730.5 (CR of 2026-11-06).
- **Decision**: Every card the player owns outside the new game that the
  ability's filter admits, which is what a wish there reaches: their
  sideboard, and in a subgame their main-game cards too (CR 730.4), the
  subgame's deck being only the main-game library. Offered unless the game's
  format builds decks that are not drafted; a game under no format offers,
  as its first game takes a deck list's exile unchecked.
- **Rejected**: The sideboard alone in a subgame, which calls a drafted card
  in the main-game hand "in your deck" when CR 730.2 moved only the library.
  Also a card CR 728.5 keeps out of the restarted deck: it is already in the
  new game's exile, and the effect that exempted it still acts on it. Not
  offering under no format, which denies a limited game its choice where
  offering costs a constructed player only a question to decline.
- **Site**: `Parun.Engine.Setup.exileBeforeShuffling`. Proved by
  `Parun.SetupSpec`'s "exiling before the shuffle" cases.
- **Issue**: #7201.

## Who says which permission a cast of Spider Climb used

- **Question**: Spider Climb's ruling of 2022-12-08 has the sacrifice occur
  only if it was cast "using its own ability", and not when another effect let
  it be cast as though it had flash. Under Vedalken Orrery both permissions
  allow the same upkeep cast. Which one did the cast use?
- **Rules**: CR 601.3, 601.3b, 603.7g, 307.5a; CR of 2026-11-06.
- **Decision**: The caster says, as the cast is announced. Each permission
  offers its own candidate, the Orrery's first, so a cast that names neither
  takes the one creating nothing.
- **Rejected**: Always the other effect's, which makes the choice for the
  player and denies one the ruling's wording leaves open. Always the card's
  own: the ruling's example refutes it.
- **Site**: `Parun.Engine.Cost.withFlashPermission`, proved by the scenarios
  `spider-climb-cast-under-vedalken-orrery-is-kept` and
  `spider-climb-cast-under-its-own-permission-beside-vedalken-orrery-is-sacrificed`.
- **Issue**: #6190.

## Which abilities a creature attacking causes to trigger

- **Question**: Firebender Ascension counts "a creature you control attacking
  causes a triggered ability of that creature to trigger". A creature's own
  "whenever you attack with one or more Birds" ability triggers when it
  attacks beside a Bird without being one, and its "attacks and isn't blocked"
  ability triggers because it attacked. Do those count?
- **Rules**: CR 508.3a, 508.3c, 508.3d, 508.3e, 508.3f, 603.2, 113.7; CR of
  2026-11-06. Isshin, Two Heavens as One's ruling of 2022-02-18 settles the
  uncounted "whenever you attack" and is cited at the site, not decided here.
- **Decision**: Neither. An attack trigger that counts creatures is caused by
  the creatures its count admits, and one that fires per attacked player by
  the creatures attacking that player, so the bearer has to be one of them.
  "Attacks and isn't blocked" (CR 508.3f) triggers in the declare blockers
  step and is caused by no creature attacking.
- **Rejected**: Counting every attack trigger of a creature among the declared
  attackers: Hermes, Overseer of Elpis' ability would count though it triggers
  the same whether or not Hermes attacks. Counting "attacks and isn't
  blocked": its event is the declaration of blockers.
- **Site**: `Parun.Engine.Event.Binding.attackCausers`, read by
  `Parun.Engine.Event.Match.matchesTriggerGiven`'s `AbilityWatch` arm and by
  `Parun.Engine.Event.Match.additionalAttackTriggers` (Windcrag Siege). Proved
  by the scenarios
  `firebender-ascension-does-not-count-a-counted-attack-ability-of-an-attacker-the-count-leaves`,
  `firebender-ascension-counts-a-whenever-you-attack-a-player-ability-only-for-the-player-its`
  and `firebender-ascension-does-not-count-an-attacks-and-isnt-blocked-ability`.
- **Issue**: #7226, #7288.

## Whether Etrata's ability exiles a creature already turned face up

- **Question**: Etrata, Deadly Fugitive grants "Turn this creature face up. If
  you can't, exile it, then you may cast the exiled card without paying its
  mana cost." The creature is turned face up in response, by CR 701.58b's
  special action. Is turning it face up now something its controller can't do?
- **Rules**: CR 118.12, 118.3, 708.2b; CR of 2026-11-06.
- **Decision**: Yes. Only a face-down permanent can be turned face up, so the
  cost can't be paid and the creature is exiled.
- **Rejected**: Nothing happens, the creature being face up as the ability
  wanted. CR 118.12 asks whether the action was performed, not whether its
  result already holds, and CR 708.2b says the same of turning a face-down
  permanent face down.
- **Site**: `Parun.Engine.Resolve.Common.effectIsImpossible`'s
  `Effect.TurnFaceUp` arm, proved by the scenario
  `etrata-deadly-fugitive-exiles-a-creature-turned-face-up-in-response`.
- **Issue**: #3855.

## A capped target set is re-totalled over its legal targets

- **Question**: The Super Hero Civil War targets "up to two target creatures
  with total mana value 6 or less". In response one target dies, or gains
  hexproof (Ranger's Guile), and the other becomes a copy with mana value 6
  (Cytoshape). Does the illegal target's mana value still count towards the
  total as the ability resolves?
- **Rules**: CR 608.2b, 601.2c, 202.3; CR of 2026-11-06. Reunion of the
  House's ruling makes the whole selection illegal when its total grows past
  the cap, and says nothing of a target already illegal.
- **Decision**: No. The total is taken over the targets still legal on their
  own, so the surviving creature is taken.
- **Rejected**: Totalling the selection as announced, a dead target off
  last-known information and a hexproof one off the battlefield, which takes
  nothing. CR 608.2b makes each illegal on its own, and an illegal target is
  not one the restriction is about.
- **Site**: `Parun.Engine.Target.stillLegalAmong`, proved by the scenarios
  `cr-608-2b-the-super-hero-civil-war-re-totals-over-the-targets-still-legal`
  (the dead target) and
  `cr-608-2b-the-super-hero-civil-war-leaves-a-hexproof-target-out-of-its-total`
  (the hexproof one, which alone tells this from totalling every target).
- **Issue**: #7229, #7306.

## Two "that mana becomes" replacements are chosen between once for the pool

- **Question**: Ozai, the Phoenix King and Horizon Stone each replace the
  loss of a player's unspent mana, with red and with colorless. With {G}{G}
  floating as a step ends, may the player make one mana red and the other
  colorless?
- **Rules**: CR 500.5, 703.4q, 614.1a, 616.1, 616.1f; CR of 2026-11-06. No
  ruling on either card speaks to it.
- **Decision**: No. A pool emptying is one event, so the player chooses one
  effect for all the mana it would take; the next loss is a new choice.
- **Rejected**: One choice per mana, each being lost separately. CR 500.5 and
  703.4q have "any unspent mana" empty as one turn-based action, and both
  cards say "that mana" of the whole loss.
- **Site**: `Parun.Engine.Mana.chooseLossReplacements`, proved by the scenario
  `ozai-the-phoenix-king-and-horizon-stone-ask-which-type-the-lost-mana-becomes`.
- **Issue**: #7231.

## Whose lands Mojave Desert's chaos counts

- **Question**: Mojave Desert's chaos ability creates "X 1/1 black Snake
  creature token with deathtouch, where X is 1 plus the number of nonbasic land
  types among lands that player controls", and nothing earlier in the ability
  names a player. Whose lands are counted?
- **Rules**: CR 109.5, 901.6, 205.3i; CR of 2026-11-06. Scryfall lists no
  ruling for the card.
- **Decision**: The ability's controller's, the planar controller who creates
  the tokens (CR 109.5's "you").
- **Rejected**: Each player's lands, for a token batch per player, which the
  ability's single "create" does not say; and the player who rolled the
  planar die, whom the text names nowhere and chaos ensuing otherwise lacks.
- **Site**: `data/cards/mojave-desert.json`'s second triggered ability, proved
  by `Parun.PlanechaseSpec`'s "CR 205.3i Mojave Desert's chaos makes one Snake
  plus one per nonbasic land type among alice's lands" (bob's Cave adds none).
- **Issue**: #5088.

## Whether a warp granted to a card in a hand carries onto the spell

- **Question**: Tannuk, Steadfast Second gives "artifact cards and red creature
  cards in your hand" warp. The grant ends as the card leaves the hand, while
  both of warp's abilities function on the stack (CR 113.6d, 702.185a). Is the
  warp cost offered, and does a spell cast for it get rule 702.185a's exile?
- **Rules**: CR 113.6d, 400.7g, 601.2a, 601.2b, 702.185a; CR of 2026-11-06.
  Scryfall lists no ruling for the card.
- **Decision**: Yes to both. Warp's first ability, "you may cast this card from
  your hand by paying [cost]", is an ability that allows the card to be cast,
  so CR 400.7g keeps the granted warp on the spell and its second ability arms
  the exile.
- **Rejected**: Reading CR 400.7g as only a permission without which the card
  could not be cast (a hand needs none), which leaves the spell without warp on
  the stack: then either no warp cost is offered and the grant does nothing, or
  it is offered and the spell stays on the battlefield, against the card's own
  reminder text.
- **Site**: `Parun.Engine.Cost`'s `warped` and `Parun.Engine.Cast`'s
  `grantedCastKeyword`, proved by the scenario
  `tannuk-steadfast-second-warps-a-red-creature-card-that-is-exiled-at-the-next-end-step`.
- **Issue**: #7508.

## One opponent losing exactly the amount is enough

- **Question**: Ob Nixilis, Captive Kingpin triggers "whenever one or more
  opponents each lose exactly 1 life". In one combat damage step one opponent
  loses 1 and another loses 2. Does it trigger?
- **Rules**: CR 603.2, 603.2c, 510.2, 119.3; CR of 2026-11-06. The card's
  rulings (2023-05-12) total each opponent's combat damage and say nothing of
  two opponents losing different amounts.
- **Decision**: Yes, once. The trigger event is the batch, and it holds when
  any opponent's total loss in it is exactly 1.
- **Rejected**: Requiring every opponent who lost life in the batch to lose
  exactly 1, which reads "each" as a condition on the whole batch rather than
  on the opponents it names; the opponent who lost 1 is still "one or more
  opponents" who each lost exactly 1.
- **Site**: `Parun.Engine.Event.Match`'s `LifeChanges` arm, proved by the
  scenario
  `cr-603-2c-ob-nixilis-triggers-on-one-opponent-at-exactly-1-when-another-loses-2`.
- **Issue**: #5302.

## Which spell or ability causes a gain or a draw a replacement substitutes

- **Question**: Rain of Gore replaces a gain "if a spell or ability would
  cause its controller to gain life". Is a lifelink gain from noncombat damage
  one, and is the gain a replacement substitutes (Words of Worship's "you gain
  5 life instead" of a draw step draw) one? Unpredictable Cyclone replaces a
  draw "a cycling ability of another nonland card would cause you to" make. Is
  a draw another replacement substitutes for a cycling draw (Plagiarize's,
  Alhammarret's Archive's two) one? And through a chain (a gain substituted
  for a draw another replacement substituted), whose is the gain?
- **Rules**: CR 609.1, 614.1, 614.5, 614.6, 615.5, 616.1f, 119.10, 120.3f,
  702.15b; CR of 2026-11-06. Rain of Gore's ruling (2013-04-15) excludes
  combat damage from a lifelink creature and says nothing of noncombat damage
  or of replacement effects. Firesong and Sunspeaker's ruling (2018-04-27)
  makes a spell the cause of a gain its modified instruction includes, which
  forces the spell case below. Unpredictable Cyclone's rulings say nothing of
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
  substituted, whichever order CR 616.1 applies them in. A gain or loss
  a row's queued instruction makes keeps that cause too (The Darkness
  Crystal's gain, Enduring Angel's life total). What else a row
  does in an event's place (Chains of Mephistopheles' discard, dredge's mill)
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
  chain one modified event.
- **Site**: `Parun.Engine.Event.Propose.resolveLifeGain`,
  `Parun.Engine.Event.Caused`'s `candidateCause` and `substitutedCause`,
  `Parun.Engine.Event.Life.lifeCause`, for a queued instruction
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
  for chains by
  `firesong-and-sunspeaker-credits-revitalize-with-words-of-worship-s-gain-for-an-archive-draw`,
  `firesong-and-sunspeaker-credits-revitalize-with-words-of-worship-s-gain-ahead-of-an-archive`,
  `firesong-and-sunspeaker-credits-revitalize-with-words-of-worship-s-gain-for-a-lich-draw`
  and
  `firesong-and-sunspeaker-credits-revitalize-with-words-of-worship-s-gain-for-a-plagiarized-draw`,
  and for draws by
  `unpredictable-cyclone-replaces-a-draw-plagiarize-takes-from-a-cycling-opponent`
  and
  `unpredictable-cyclone-replaces-each-draw-alhammarret-s-archive-makes-of-a-cycling-draw`,
  and for sacrifices by
  `tamiyo-collector-of-tales-lets-a-gorger-wurm-an-opponent-exhumes-devour`
  and
  `tamiyo-collector-of-tales-lets-heart-of-yavimaya-sacrifice-a-forest-under-omen-machine`.
- **Issue**: #5810, #10296, #10402, #10529, #10530, #10534, #10535.

## A resolving lend takes the lender's abilities as it resolves

- **Question**: Quicksilver Elemental "gains all activated abilities of target
  creature until end of turn". Are those the abilities the creature has as
  the ability resolves, or whatever it has later in the turn, so that the
  Elemental loses them when the creature leaves the battlefield?
- **Rules**: CR 611.2a, 611.2c, 611.2d, 613.1f; CR of 2026-11-06. CR 611.2c
  fixes only the affected set. The card's rulings (2004-10-04, 2004-12-01)
  say nothing about the creature leaving.
- **Decision**: As it resolves. The resolution expands the lend into one
  grant per ability the target has then, kept until end of turn whatever
  becomes of the target.
- **Rejected**: A live lend from the target, which ties a resolved effect to
  an object the effect no longer names. Concerted Effort's ruling keeps a
  resolved keyword grant after its holder leaves, and the 2004-10-04 rulings
  treat each activation as gaining its own copies.
- **Site**: `Parun.Engine.Resolve.Common`'s `expandGrant`, proved by the
  scenario
  `quicksilver-elemental-keeps-a-gained-ability-after-the-creature-leaves`.
- **Issue**: #7279.

## Illusionary Terrain's two basic land types differ

- **Question**: Illusionary Terrain's "choose two basic land types": may its
  controller choose one type twice, leaving the enchantment doing nothing?
- **Rules**: CR 607.2d, 305.6; CR of 2026-11-06. Nothing in the CR defines
  choosing two of a quality; the card's one ruling is silent.
- **Decision**: No: the second prompt offers every basic land type but the
  first (`ChoiceDistinct.Distinct`). Vision Charm's "a land type and a basic
  land type" names two separate choices, so it may repeat one.
- **Rejected**: Allowing the repeat, which reads "two basic land types" as
  one type named twice.
- **Site**: `Parun.Engine.Event.Choice.chooseQuality`, proved by the scenario
  `illusionary-terrain-makes-every-basic-forest-an-island-including-one-played-later`.
- **Issue**: #7637.

## A linked choice made again replaces the earlier one

- **Question**: Zenos yae Galvus's "choose a creature an opponent controls"
  trigger resolves twice (Yarok, the Desecrated). Is "the chosen creature"
  the later choice, both, or the first? And when the later resolution has
  nothing to choose, is there still a chosen creature?
- **Rules**: CR 607.2d, 607.5a; CR of 2026-11-06. CR 607.2d links the
  abilities but says nothing of a second choice; Zenos's rulings are silent.
- **Decision**: Each resolution replaces the record: the latest choice is the
  chosen creature, and a resolution choosing nothing leaves none.
- **Rejected**: Both choices, which reads two creatures into "the chosen
  creature". Keeping the first, which ignores a choice the linked ability
  made. Keeping the earlier choice past an empty one, which lets a
  resolution that chose nothing stand on one it superseded.
- **Site**: `Parun.Engine.Resolve.Arms.Damage`'s `choosePermanents`, proved by
  the scenarios
  `zenos-yae-galvus-remembers-only-the-creature-it-chose-last` and
  `zenos-yae-galvus-forgets-its-choice-when-a-later-resolution-chooses-nothing`.
- **Issue**: #7694.

## A Dragon chosen for two colours gets its counters in one placement

- **Question**: Call the Spirit Dragons puts a +1/+1 counter on a Dragon of
  each colour, and a two-colour Dragon may be chosen for both (its rulings).
  Is that one placement of two counters or two of one? Under Hardened Scales
  it ends with 3 or 4.
- **Rules**: CR 608.2e, 608.2f, 616.1; the card's rulings of 2025-04-04; CR of
  2026-11-06. CR 608.2f processes the instruction simultaneously but does not
  say how two parts naming one object combine.
- **Decision**: One placement of the sum, "Whether infect and toxic from one
  source give poison once"'s reading: the chosen Dragons are swept once, each
  gets the number of colours it was chosen for, in one event group.
- **Rejected**: A placement per colour, which lets one CR 616.1 replacement
  apply twice to one object's counters from one instruction.
- **Site**: `data/cards/call-the-spirit-dragons.json`'s summed quantity, proved
  by the scenario
  `call-the-spirit-dragons-puts-a-two-color-dragons-counters-in-one-placement`.
- **Issue**: #7697.

## A reselected attacker takes its band along

- **Question**: Portal Mage reselects what one member of an attacking band is
  attacking. CR 702.22d keeps a band on one target, and CR 508.7b exempts the
  reselected creature from the declaration's requirements and restrictions. Does
  the band follow it, or is the reselection impossible?
- **Rules**: CR 508.7, 508.7b, 702.22d, 702.22e, 702.22f; Portal Mage's rulings;
  CR of 2026-11-06. Leaving the band is refuted: CR 702.22e keeps the band for
  the rest of combat, and CR 702.22f removes a member only with combat.
- **Decision**: The whole band moves to the reselected target, its other members'
  attacks rewritten as the reselected creature's is.
- **Rejected**: Offering only the current target, which makes CR 702.22d the
  kind of restriction the card's ruling says reselection ignores.
- **Site**: `Parun.Engine.Combat.reselectAttack`, proved by the scenario
  `cr-702-22d-portal-mage-reselecting-one-member-of-a-band-moves-the-whole-band`.
- **Issue**: #7688.

## Whether two crew power offsets add

- **Question**: Stoic Star-Captain makes each creature you control crew Vehicles
  "as though its power were 2 greater", and Hotshot Mechanic says the same of
  itself. Does the Mechanic crew as though its power were 2 or 4 greater?
- **Rules**: CR 613.11, 702.122a, 702.171a; no ruling on either card; CR of
  2026-11-06.
- **Decision**: 4: each "as though" is its own effect, and the offsets add.
- **Rejected**: 2, the largest offset only, which reads the two abilities as one
  marker the way CR 702.184c's toughness substitution is.
- **Site**: `Parun.Engine.Projection`'s `TapsCounting` arm, a FENCE:
  no card in the pool grants the offset to another creature.
- **Issue**: #7747.

## Whether a crew power offset raises a toughness crewer

- **Question**: Stoic Star-Captain makes each creature you control crew Vehicles
  "as though its power were 2 greater", and Interface Ace crews "using its
  toughness rather than its power". Does a 0/4 Ace count 4 or 6 toward Crew N?
- **Rules**: CR 613.7, 613.11, 702.122a, 702.171a; no ruling on either card; CR
  of 2026-11-06.
- **Decision**: 4: the offset raises power, which a toughness crewer does not
  count.
- **Rejected**: 6, the offset added to whatever the creature counts, which
  reads "its power" as "the number it crews with"; and timestamp order (CR
  613.11), which makes the answer depend on which permanent arrived first when
  neither order composes the two wordings any differently.
- **Site**: `Parun.Engine.Keyword.tapsCounted`, a FENCE: no card in the pool
  grants the offset to another creature.
- **Issue**: #7749.

## Whether a station power multiplier raises a toughness stationer

- **Question**: Sulu, Heroic Helmsman stations "as though his power were
  tripled", and Tapestry Warden makes a creature you control with toughness
  greater than its power station "using its toughness rather than its power".
  Does a 2/5 Sulu load 5 or 6?
- **Rules**: CR 613.11, 702.184a, 702.184c; no ruling on either card; CR of
  2026-11-06.
- **Decision**: 5: the multiplier raises power, which a toughness stationer
  does not count, the crew answer above.
- **Rejected**: 6, comparing the toughness with the tripled power, which reads
  the Warden's "its power" as the number it stations with; and the greater of
  the two.
- **Site**: `Parun.Engine.Quantity`'s `StationMeasure` arm, proved by the
  scenario
  `sulu-heroic-helmsman-under-tapestry-warden-stations-his-toughness-untripled`.
- **Issue**: #8538.

## Whether a described one-hit shield covers two sources at once

- **Question**: Circle of Solace prevents "the next time a creature of the
  chosen type would deal damage to you". Two such creatures deal combat damage
  at once. Is all of it prevented, or one source's?
- **Rules**: CR 510.2, 609.7b, 615.8; no ruling on the card; CR of
  2026-11-06.
- **Decision**: All of it. Simultaneous damage is one "next time", so the
  shield is spent once the batch is settled.
- **Rejected**: One source's, chosen by the shielded player. CR 615.8's
  instance is per source because its shield names a specific source, and this
  one names none.
- **Site**: `Parun.Engine.Replacement.spendPrevented`, proved by the scenario
  "circle-of-solace-prevents-the-chosen-types-next-damage-without-a-choice".
- **Issue**: #7439.

## Whether a reversed craft activation fires Market Gnome

- **Question**: Paying for a craft ability, Market Gnome's controller exiles it
  with Food Chain, then the craft is reversed and Food Chain kept. Does "is
  exiled from the battlefield while you're activating a craft ability" still
  trigger? Likewise a cast (CR 601.2): Ashnod's Altar eats Foul Emissary, the
  emerge victim, the cast reverses and the Altar is kept. Does "when you
  sacrifice this creature while casting a spell with emerge" trigger?
- **Rules**: CR 601.2, 602.2, 603.2, 734.1; Market Gnome's ruling of 2023-11-10 that a
  mana ability activated paying for the craft triggers it, and Foul Emissary's
  that a sacrifice to Ashnod's Altar mid-cast triggers it; CR of 2026-11-06.
- **Decision**: Yes. The event is the exile, a result of the kept mana ability
  rather than of the undone action, and the craft was under way when it
  happened.
- **Rejected**: No trigger, reading the condition's craft activation as
  something CR 734.1's "no abilities trigger ... as a result of an undone
  action" reaches. The condition describes when the event happened, not what
  caused it, and the cause stands.
- **Site**: `Parun.Engine.Event.Caused.activating` and `Parun.Engine.Event.Caused.casting`,
  proved by the scenarios
  "cr-734-1-market-gnome-exiled-by-a-kept-food-chain-during-a-reversed-craft-still-triggers"
  and
  "cr-734-1-foul-emissary-eaten-by-a-kept-altar-during-a-reversed-emerge-cast-still-triggers".
- **Issue**: #8311.

## Whose planeswalker an opponent "attacked" this turn

- **Question**: Sandswirl Wanderglyph's "each opponent who attacked you or a
  planeswalker you control this turn". Is "you control" read of the
  planeswalker as the attack was declared, or now? Bob attacks alice's
  planeswalker and carol later takes it: is bob still locked out? Bob attacks
  carol's planeswalker and alice later takes it: is he locked out?
- **Rules**: CR 508.1b, 508.5, 506.4; Sandswirl Wanderglyph's rulings of
  2023-11-10; CR of 2026-11-06.
- **Decision**: As declared. The attack recorded its defending player (CR
  508.5), so the first board locks bob out and the second does not.
- **Rejected**: Now, which reads "you control" as a question about the
  planeswalker rather than about the attack, and is the reading "The seat of a
  departed attacker's planeswalker" already turned down for Mangara.
- **Site**: `Parun.Engine.Game.attacked`, a FENCE: no scenario changes an
  attacked planeswalker's controller. The scenario
  cr-508-5-sandswirl-wanderglyph-stops-an-opponent-who-attacked-your-planeswalker-from-casting
  proves the planeswalker arm.
- **Issue**: #8290.

## Whether Dominion Saboteur's copied counters are a CR 707.9e exception

- **Question**: Dominion Saboteur's counters ride a second sentence ("If you
  do, it enters with additional counters ..."), not its "except" clause. If a
  copy effect is applied to the same entry after the Saboteur's (it copies an
  uncopied Quicksilver Gargantuan, CR 616.2), does it keep them?
- **Rules**: CR 707.9e, 614.1c, 616.2 (CR of 2026-11-06); the card has no
  rulings.
- **Decision**: No. The counters are an additional effect of the replacement
  that generates the copy effect, which is what CR 707.9e describes, so they
  are written as a `CopyClause` and taken back like Altered Ego's.
- **Rejected**: Keeping them because the sentence is not introduced by
  "except": CR 707.9e names the effect, not the wording, and the Saboteur's
  "If you do" ties the counters to the copy being made exactly as Altered
  Ego's "except" does.
- **Site**: `Parun.Engine.Event.Copy.becomeCopyAs`, proved by the scenario
  cr-707-9e-a-copy-effect-applied-after-dominion-saboteur-s-takes-back-its-copied-counters.
- **Issue**: #8400.

## Whether a subgame's play permission reaches a merged main-game permanent

- **Question**: In a Shahrazad subgame, The Holodeck lets its controller play
  a permanent card they own from outside the game. A melded or merged
  permanent in the main game is one object of several cards (CR 701.42a,
  731.2), offered to a wish whole. Can the Holodeck play it, or one of its
  cards?
- **Rules**: CR 305.1, 601.2a, 713.8, 730.4, 731.2, 731.3; CR of 2026-11-06.
  No ruling on The Holodeck or Shahrazad covers it.
- **Decision**: Neither. Casting or playing moves one card (CR 601.2a,
  305.1), and the object outside the subgame is several, so nothing stands in
  for it.
- **Rejected**: Playing its topmost card or its combined face. The rest of
  the object would have to stay in the main game while CR 730.4a takes the
  object out of it, and a meld's combined face is no card to cast.
- **Site**: `Parun.Engine.Event.Outside.standInLone`, which The Holodeck's
  offer and Spawnsire of Ulamog's cast both take; `Parun.OutsideTheGameSpec`'s
  Spawnsire case proves it.
- **Issue**: #8449.

## Whether a reversed action restarts the pass count

- **Question**: CR 734.2 keeps priority with a player whose action CR 734.1
  reversed. Do the passes made before it still count toward CR 117.4's
  succession, including when the payer keeps a mana ability activated while
  making it?
- **Rules**: CR 117.4, 117.3c, 605.3a, 734.1, 734.2; CR of 2026-11-06.
- **Decision**: A reversal that undoes everything leaves the passes standing;
  one where the payer keeps a mana ability restarts the count, as activating a
  mana ability at priority does.
- **Rejected**: Restarting on every reversal: the game rewinds to before the
  action, so nothing was taken in between. Keeping the passes despite a kept
  mana ability: that ability stands as an action taken (CR 605.3a), and its
  mana sits in the pool when the next player is asked.
- **Site**: `Parun.Engine.Engine.grantAfterAction`, proved by the scenarios
  refuse/cr-734-2-a-reversed-cast-leaves-the-passes-before-it-standing and
  refuse/cr-734-2-a-reversed-cast-that-keeps-its-mana-ability-restarts-the-passes.
- **Issue**: #8443.

## What a copy of a Die creature's power and toughness are

- **Question**: Pippa, Duchess of Dice's token is "a green Die creature token
  with power and toughness each equal to its result", and her rulings have the
  die represent it. A Clone copies it: is the copy's power and toughness the
  number the die shows, or the definition, read against a die the copy lacks?
- **Rules**: CR 111.3, 604.3, 613.4a, 707.2; Pippa's rulings of 2020-02-29
  settle only the original. CR of 2026-11-06.
- **Decision**: The definition. The token's power and toughness are a
  characteristic-defining ability reading its own die, copied like any other
  (CR 707.2); the copy is no die, so it is 0/0.
- **Rejected**: Copying the shown number as a fixed power and toughness: the
  number is the die's, not text the creating effect defined, and fixing it
  would also freeze the original against its own rerolls.
- **Site**: `Parun.Types.Quantity.ItsDieResult` on the token in
  `data/cards/pippa-duchess-of-dice.json`, proved by the scenario
  `pippa-duchess-of-dice-s-die-creature-copied-by-a-clone-is-no-die`.
- **Issue**: #6221.

## Whether Die creatures a doubled creation makes share a die

- **Question**: Pippa, Duchess of Dice's rulings have one die "not already in
  the game" represent the Die creature. Under Doubling Season the ability makes
  two Die tokens: is each its own die, do they share one, or is only one a die?
- **Rules**: CR 111.1, 614.1a, 706.2, 707.2; Pippa's rulings of 2020-02-29
  speak of one creature only. CR of 2026-11-06.
- **Decision**: Each token is its own die, showing the result rolled, so a
  reroll of one leaves the other as it was.
- **Rejected**: One shared die: a die represents one creature in the rulings,
  and a reroll of one creature would change another. Only one token a die: the
  other is still "a Die creature token" with power and toughness equal to its
  result, and with no die it would be 0/0.
- **Also**: a Die token that becomes a copy afterward (Essence of the Wild,
  Cytoshape) keeps its die: it is the same object, and CR 707.2 changes only
  its copiable values. A token created in its place by a replacement (CR 614.6)
  is a different token, never the die.
- **Site**: `Parun.Engine.Event.Core.apply`'s `TokenR` arm (`scaleLot` keeps the
  lot's die, `swapFor` drops it), proved by the scenarios
  `pippa-duchess-of-dice-s-die-creatures-doubled-by-doubling-season-are-each-their-own-die`
  and `pippa-duchess-of-dice-s-die-creature-replaced-by-holo-engineer-s-illusion-is-no-die`.
- **Issue**: #8563.

## Whether Pokey's swap is one choice for the units a replacement added

- **Question**: Krark's Thumb turns one coin flip into "flip two coins and
  ignore one", and Pixie Guide one d20 roll into "that many dice plus one".
  Pokey, the Scallywagg's "you may instead" then applies to that modified
  event: is it one choice swapping every coin or die in it, or a choice per
  coin or die, letting the player roll a d20 for one of the Thumb's coins and
  flip the other?
- **Rules**: CR 614.5, 616.1, 616.2, 705.1, 706.1; Krark's Thumb's ruling of
  2019-01-25 has its clause replace each coin of a multi-coin INSTRUCTION, and
  Pokey's rulings of 2024-11-08 speak per instruction; neither speaks of coins
  or dice a replacement added. CR of 2026-11-06.
- **Decision**: One choice. The Thumb's or Pixie Guide's replacement yields
  one modified event, and CR 614.5 gives Pokey one opportunity at it: applied,
  it swaps every unit; declined, none. An instruction's own coins are separate
  events, each with its own choice.
- **Rejected**: A choice per unit: it splits one modified event into parts
  nothing in the CR names, and would need one throw to hold coins and dice at
  once, with the Thumb and Pixie Guide each reaching only part of it and the
  kept or ignored unit chosen across both kinds. The Thumb's ruling, the
  strongest evidence for it, is about an instruction's coins, which the
  engine already offers Pokey one by one.
- **Site**: `Parun.Engine.Event.Core.apply`'s `InstructionRewrite.RollD20Instead`
  and `DieRollRewrite.FlipCoinInstead` arms, proved by the scenarios
  `cr-616-2-pokey-after-krark-s-thumb-rolls-a-d20-for-each-coin-and-the-flipper-keeps-one`
  and `cr-616-2-pokey-after-pixie-guide-flips-a-coin-for-each-d20-and-ignores-the-lowest`.
- **Issue**: #5357.

## Who rerolls Ricochet's tie

- **Question**: Ricochet: "each player rolls a six-sided die. Change the target
  of that spell to the player with the lowest result. Reroll to break ties, if
  necessary." With two players tied for the lowest, does only that pair
  reroll, or does every player? And is "a spell that targets a single player"
  one whose only target is a player, or any spell with exactly one player
  among its targets?
- **Rules**: CR 706.1, 706.2a, 115.7a; the card has no rulings. CR of
  2026-11-06.
- **Decision**: Only the players tied for the lowest reroll, in APNAP order,
  until one is lowest; the others' results stand. The trigger reads a spell
  whose one target is a player (`Filter.TargetsOnlyOne`).
- **Rejected**: Every player rerolling: a player above the tie takes no part
  in breaking it, and a reroll of everyone can leave a different player
  lowest, which is no tie broken. Any spell with one player target among
  others: "change the target of that spell" speaks of one target.
- **Site**: `Parun.Engine.Resolve.Arms.Damage.rollDieArm`'s `breakTies`, under
  `Parun.Types.RollEnd.LowestBreakingTies`, proved by the scenario
  `cr-706-1-the-players-tied-for-the-lowest-roll-reroll-until-one-is-lowest`
  and its `--bystander` leg.
- **Issue**: #3990.

## When reversing a turn's phases takes effect

- **Question**: Topsy Turvy reverses "the phases of each player's turn". If it
  enters or leaves the battlefield partway through a turn, does the rest of
  that turn change order?
- **Rules**: CR 500.1, 505.1a, 611.3a; Topsy Turvy's rulings say only that
  steps keep their order and that an even number cancel out. CR of 2026-11-06.
- **Decision**: No. A turn's phase order is fixed as it begins; a Topsy Turvy
  arriving or leaving mid-turn changes the next turn.
- **Rejected**: Reordering what is left of the turn, as CR 611.3a's effect
  applying at every moment might suggest: a turn half taken has no place in
  the reversed order to rejoin, and reordering it could repeat a phase already
  taken or skip one still owed, which no phase-adding or skipping rule
  describes.
- **Site**: `Parun.Engine.Engine.newTurn`, proved by the scenario
  `topsy-turvy-reverses-the-phases-of-the-next-turn`.
- **Issue**: #5743.

## Whether a copy exception granting a power-and-toughness ability strips the copied one

- **Question**: Colossal Clone Master copies a creature "except ... it has
  'This creature's power and toughness are each equal to ...'". If the copied
  creature has its own power-and-toughness ability (Tarmogoyf), is that
  ability still copied beside the granted one?
- **Rules**: CR 604.3a, 613.4a, 613.7a, 707.9a, 707.9d; CR of 2026-11-06.
- **Decision**: No. The granted ability replaces the copied one, as CR
  707.9d's strip does for an exception that "provides a specific set of
  values": the quoted ability is the clause's value for power and toughness.
- **Rejected**: Copying both, on CR 707.9a adding the ability "along with any
  other abilities that were copied" and CR 707.9d naming only values. Both
  would apply in layer 7a with one timestamp (CR 613.7a), and nothing orders
  two abilities of one object sharing it, so the copy's power would rest on an
  arbitrary order.
- **Site**: `Parun.Engine.Projection.View.applyCopyException`'s
  `CopyPowerToughness.Defined` arm, proved by the scenario
  `colossal-clone-master-copying-tarmogoyf-counts-differently-named-lands`.
- **Issue**: #8539.

## Whether a round of Thieves' Auction re-reads the turn order

- **Question**: "Starting with you, each player chooses" walks the players in
  turn order. A player who takes a Topsy Turvy mid-round reverses that order.
  Does the rest of the round follow the order fixed as the round began, or the
  order now?
- **Rules**: CR 101.4, 608.2f, 611.3a; CR of 2026-11-06.
- **Decision**: The order now. Each next chooser is the first player who has
  not yet chosen this round, in the turn order read from the player who just
  chose.
- **Rejected**: Fixing the round's order as it begins, as CR 608.2f fixes its
  members: rule 101.4 names "the next player in turn order", read when that
  player is next, and rule 611.3a has Topsy Turvy's reversal apply from the
  moment it enters.
- **Site**: `Parun.Engine.Resolve.Arms.Zones.forEach`'s `inTurnOrder`, proved
  by the scenario
  `thieves-auction-re-reads-turn-order-after-a-topsy-turvy-is-taken`.
- **Issue**: #8723.

## Whether simultaneous poison counters meet Melira, the Living Cure's bar

- **Question**: Melira, the Living Cure's replacement installs "you can't get
  additional poison counters this turn", which CR 810.10c widens to the team.
  In Two-Headed Giant one event gives alice and her teammate poison counters at
  once (Ichor Rats, infect combat damage). Does the bar alice's replacement
  installs stop the teammate's simultaneous counters?
- **Rules**: CR 510.2, 614.1a, 616.1, 810.10, 810.10c; Melira's ruling,
  "additional events that would put poison counters on a player don't happen";
  CR of 2026-11-06.
- **Decision**: Yes, whatever order the batch's placements are settled in: a
  sibling placement is one of the "additional events", as two infect attackers
  hitting alice alone already give her one counter, not two.
- **Rejected**: The bar reaching only later events, so the team gets one from
  Melira and the teammate's in full. The ruling speaks of additional events
  without a time, and the one-player batch would then give two.
- **Site**: `Parun.Engine.Event.Propose.putPlayerCounters`' second pass, proved by the
  scenarios
  `cr-810-10c-melira-the-living-cure-s-bar-stops-a-teammate-s-simultaneous-poison`
  and `...-simultaneous-infect-damage`, each with a `--bob` pair.
- **Issue**: #8806.

## A plane's you is the planar team

- **Question**: CR 901.12c applies a plane's or phenomenon's "you" to both
  members of the planar controller's team, while the card is controlled by
  just one player. What does each "you" then read? Does Tazeem's "draw a card
  for each land you control" count one member's lands or the team's, and who
  draws? Does Academy at Tolaria West's "if you have no cards in hand" ask one
  hand or both?
- **Rules**: CR 113.8, 311.7, 603.3a, 608.2c, 810.5, 901.6, 901.12c; no
  ruling (Scryfall's for Tazeem, Academy at Tolaria West, Naya, Jund,
  Selesnya Loft Gardens, Strixhaven and Pompeii checked); CR of 2026-11-06.
- **Decision**: Forced: every planar ability exists once, controlled by the
  planar controller (CR 901.12c "controlled by just one player", 311.7,
  113.8, 901.6), so a trigger triggers once and its choices are that
  player's. Not forced: a player reference the ability writes as "you"
  names the planar team. As an object or quantity, the team's: "discard
  your hand" makes each member discard their own, "target creature you
  control" (Naya) admits either member's creature, "each land you
  control" counts the team's lands, and "your devotion" (Nyx, Hotel of
  Fears) the team's permanents. As a condition, the team's: Academy's
  "if you have no cards in hand" holds only when neither member holds a
  card, Prahv's "if you cast a spell this turn" holds for both once either
  casts one, and The Golden City of Orazca's ascend counts the team's
  permanents and blesses each member. As an actor, either member, once:
  "whenever you roll the planar die" and Selesnya Loft Gardens' "whenever
  you tap a land for mana" match either member's roll or tap, City of the
  Daleks' "whenever you attack" triggers once for the team's combined
  attack (CR 805.10b), and "you may play any number of lands", Talon
  Gates' special action and Izzet Steam Maze's chaos ("spells you cast
  this turn cost {3} less") reach each member. An
  instruction's unstated subject (CR 608.2c) is the planar controller
  alone: Tazeem has the planar controller draw a card for each land the
  team controls, Jund makes two Goblins, Strixhaven returns one card, and
  the mana Selesnya's ability adds is its controller's. "The top card of
  your library" names the planar controller's library, the team having no
  one top card, and a card the planar controller moves "from your hand" is
  one of their own (CR 810.5): Pools of Becoming bottoms the planar
  controller's hand alone and they draw that many.
- **Rejected**: Each member's own instance, each with that member's "you"
  (this entry's earlier decision, #9165): CR 901.12c and 311.7 have one
  player control the plane and its chaos ability. "You" as the team for an
  unstated subject too: Tazeem would draw both members the team's count and
  Jund would make four Goblins. Reading "you" from the data's defaulted
  player fields (#10091): a token's creator and an entering card's
  controller default to "you" where the card prints none.
- **Site**: `Parun.Engine.Plane.readsYouAsTeam`, read by
  `Parun.Engine.SourceContext.framedWith` (`Filter.youIsTeam`, which
  `Parun.Engine.Filter.relationHolds` and `Parun.Engine.Count.zoneHolder`
  read), `Parun.Engine.PlayerEffect.inScopeWithin` and
  `Parun.Engine.Plane.teamScope` (the scope a stored effect bakes); and through
  `Parun.Engine.Plane.planarYous` by `Parun.Engine.Event.Trigger`'s
  `eventTriggers` and delayed matching,
  `Parun.Engine.Resolve.Slots.objectRefObjects`' `EachCardInYourHand` (but
  `Parun.Engine.Resolve.Arms.Zones.moveToZone`'s, the controller's own),
  `Parun.Engine.Action.sorcerySpeedGrants` and
  `Parun.Engine.PlayerDesignation.gaining`; through `Count.zoneHolder` by
  `Parun.Engine.Quantity`'s `yoursOf`; and through `Filter.readRelation` by
  `Parun.Engine.Event.Binding.teamDeclaration`. Proved by the
  `data/scenarios/planechase/cr-901-12c-*`, `cr-805-10b-*` and `cr-810-5-*`
  scenarios.
- **Issue**: #9165, #9178, #10054, #10085, #10093, #10108, #10109.

## Which planar controller controls a Grand Melee plane

- **Question**: In Grand Melee Planechase each player who starts with a turn
  marker is a planar controller (CR 901.14a), and CR 901.6 makes the planar
  controller "whoever the active player is". Once several planes are face up,
  who controls each, and who controls it once its marker has passed on?
- **Rules**: CR 807.4, 807.4c, 901.6, 901.14a, 901.14b; no ruling; CR of
  2026-11-06.
- **Decision**: The planar controller of the turn marker it was turned face up
  under: its holder, the active player of that marker's turn, or CR 901.6's
  heir while the marker waits at a departed holder's seat. A plane passes with
  its marker, so the player to the left controls it once the marker reaches
  them (CR 807.4c), even before their turn begins.
- **Rejected**: (a) The player who turned it up, for as long as they play: CR
  901.6 ends a planar controller's designation when a different player becomes
  the active player, which the marker's passing does. (b) The active player of
  whichever turn is being worked: it gives one player every plane at once,
  which CR 901.14a's several planar controllers exclude.
- **Site**: `Parun.Engine.Plane.planarControllerOf`, proved by
  `Parun.PlanechaseSpec`'s "CR 901.6 a Grand Melee plane is its own marker
  holder's" and "CR 901.11c a Grand Melee planeswalk walks away from every
  face-up plane".
- **Issue**: #9166.

## Where a removed turn marker's planes go

- **Question**: CR 807.4g removes a turn marker designated for removal as its
  holder's turn ends. Its holder is still playing, so CR 901.14b, about a
  departing holder, does not apply. Who controls the planes face up under the
  removed marker?
- **Rules**: CR 807.4e, 807.4g, 901.6, 901.14a, 901.14b; no ruling; CR of
  2026-11-06.
- **Decision**: Nobody: they go to the bottom of their owners' planar decks
  and nobody planeswalks, as CR 901.14b does for a planar controller whom
  nobody replaces.
- **Rejected**: (a) Their old holder keeps them: CR 901.6 ends the designation
  once that player is no longer the active player, and no turn of theirs is
  under way. (b) The marker to the right inherits them, as it inherits the
  designations (CR 807.4g): that rule moves designations, not planar control.
- **Site**: `Parun.Engine.Planechase.markerlessToBottom`, proved by
  `Parun.PlanechaseSpec`'s "CR 807.4g a removed turn marker's plane goes to
  the bottom".
- **Issue**: #9166.

## Which upkeep is the first of a Grand Melee game

- **Question**: Two Streams Facility triggers "at the beginning of the first
  upkeep of the game". In Grand Melee every opening turn marker's holder sets
  a starting plane (CR 901.14a) and those turns start at the same time (CR
  807.4b). Is the first upkeep only the starting player's, or each opening
  turn's?
- **Rules**: CR 103.8, 801.7, 807.4b, 901.13, 901.14a; glossary "Starting
  Player"; the card has no ruling; CR of 2026-11-06.
- **Decision**: Each opening turn's first upkeep. The glossary fixes the first
  turn of a game as the starting player's, so Necropotence Avatar's "the first
  turn of the game" keeps that one; "the first upkeep of the game" is not
  defined, and no opening turn's upkeep comes after another's.
- **Rejected**: The starting player's alone. CR 801.7 then keeps every later
  starting plane's trigger from seeing it, so its statics do nothing until
  chaos or a planeswalk.
- **Site**: `Parun.Engine.Turn.isFirstTurn`, proved by `Parun.PlanechaseSpec`'s
  "CR 807.4b a later Grand Melee starting plane has the first upkeep of the
  game".
- **Issue**: #10040.

## Which result a reroll's trigger reads

- **Question**: A reroll is a roll of its own (Pippa, Duchess of Dice's ruling),
  so Farideh, Devil's Chosen triggers for it. Is "those results" the number the
  reroll came up, or the die's final result once CR 706.2b's later adjustments
  (Night Shift of the Living Dead) apply to the original roll? And does Night
  Shift's "whenever you roll a 6" read a reroll the same way?
- **Rules**: CR 706.2, 706.2b, 603.2; no ruling; CR of 2026-11-06.
- **Decision**: The number the reroll came up, for both. A later reroll of the
  die, like an adjustment, modifies the original roll, whose own trigger reads
  the final result. So 3 rerolled to 6 then to 2 is one roll of a 6, and 6
  rerolled to 6 is two, as a 20 rerolled to 20 is two natural 20s.
- **Rejected**: The final result, or the number after later rerolls of the die
  (two Walls of Fortune): either gives the reroll's event a number from a
  modifier applied after that event, to a roll it is not part of.
- **Site**: `Parun.Engine.Resolve.Effect.throwSettled`'s `rethrow` and
  `recordRerolls`, proved by the scenarios
  `farideh-devil-s-chosen-reads-a-reroll-s-own-result-not-a-later-reroll-s`,
  `night-shift-of-the-living-dead-triggers-for-a-6-rerolled-away` and
  `night-shift-of-the-living-dead-triggers-twice-for-a-6-rerolled-to-6`.
- **Issue**: none.

## Whether a natural 20 rerolled away was rolled

- **Question**: Critical Hit triggers "when you roll a natural 20". A d20 comes
  up 20 and Wall of Fortune rerolls it to 4. Did its roller roll a natural 20?
  And does a reroll to 20 trigger once or twice, the reroll being a roll of its
  own (Pippa, Duchess of Dice's ruling)?
- **Rules**: CR 706.2, 706.2b, 603.2; Critical Hit has no ruling; CR of
  2026-11-06.
- **Decision**: Yes, and once. Each roll, the original and each reroll, is
  read once at the face it came up: CR 706.2's natural result is the face
  "before any modifiers", CR 706.2b files a reroll among the modifiers, and the
  reminder text reads "a roll that displays 20". So 20 rerolled to 4, 4
  rerolled to 20 and 7 rerolled to 20 then 4 each trigger once, and 20
  rerolled to 20 twice. A reroll is what "Which result a reroll's trigger
  reads" says: a roll of its own that modifies the original roll.
- **Rejected**: Reading each die once, at its face after its last reroll. CR
  706.2b has a reroll modify "the natural result", which leaves that reading
  open, but it drops a roll that displayed 20, the reminder text's own test.
- **Site**: `Parun.Engine.Resolve.Effect.throwSettled`'s `rethrow` and
  `recordRerolls`, and `Parun.Engine.Resolve.Common.recordRoll`, proved by
  the scenarios `critical-hit-returns-for-a-natural-20-rerolled-away`,
  `critical-hit-returns-once-for-a-20-rerolled-between-two-rerolls` and
  `critical-hit-triggers-twice-for-a-20-rerolled-to-20`.
- **Issue**: none.

## Which face of a rerolled planar die a trigger reads

- **Question**: Monitor Monitor rerolls a blank on the planar die to a blank.
  Does Pompeii ("Whenever you roll a blank on the planar die") scry once or
  twice?
- **Rules**: CR 706.2, 706.2b, 901.3a, 901.8, 901.9a-c; Pippa, Duchess of
  Dice's and Monitor Monitor's rulings; CR of 2026-11-06.
- **Decision**: Once. That a reroll of the planar die is a roll of it is
  forced: Pippa's ruling has a reroll trigger "whenever you roll a die", and
  Monitor Monitor's reaches the planar die, so Stairs to Infinity ("Whenever
  you roll the planar die") draws twice. The face is not: the planar die has
  symbols and blanks, not numbers (CR 901.3a), so CR 706.2's natural result
  names nothing, and a face is read once, off the roll's result after its
  rerolls (CR 706.2, 901.9a-c). CR 901.9's cost counts the special action, not
  the rerolls.
- **Rejected**: Each roll's face read for triggers, as "Which result a
  reroll's trigger reads" reads each reroll's own number for Night Shift of
  the Living Dead. CR 901.8's planeswalking ability is such a trigger, so it
  planeswalks for a Planeswalker symbol rerolled away, against CR 901.9c's
  "If the die roll is the Planeswalker symbol".
- **Site**: `Parun.Engine.Resolve.Effect.throwSettled`'s `recordRerolls`,
  `Parun.Engine.Planechase.roll` and `rollsThisTurn`; the scenarios
  `cr-706-2b-stairs-to-infinity-draws-for-a-reroll-of-the-planar-die` and
  `cr-706-2b-pompeii-scries-once-for-a-blank-rerolled-to-a-blank`.
- **Issue**: none.

## Which board a roll's trigger is checked against

- **Question**: Grave Endeavor's d10s come up 2 and 5; Wall of Fortune
  rerolls the 2, then Brazen Dwarf is sacrificed to Ashnod's Altar to pay for
  Monitor Monitor's reroll of the 5. Against which board is each roll's
  "whenever you roll one or more dice" checked (CR 603.10)?
- **Rules**: CR 603.2, 603.10, 706.2, 706.2b; Pippa, Duchess of Dice's ruling
  (a reroll is a roll); CR of 2026-11-06.
- **Decision**: Each event at the moment its number is fixed. A reroll's is
  the board its dice came up on, so the Wall's reroll triggers the Dwarf. The
  roll's own reads its final result, after every modifier ("Which result a
  reroll's trigger reads"), so it is checked once they have applied, and
  neither it nor the Monitor's reroll triggers the Dwarf.
- **Rejected**: Checking the roll against the board its dice came up on: its
  event carries a result that board never saw, and would split one event
  across two moments.
- **Site**: `Parun.Engine.Resolve.Effect.throwSettled`'s `recordRerolls` and
  `Parun.Engine.Resolve.Arms.Damage`'s RollDie arm, proved by the scenarios
  `cr-603-10-a-reroll-triggers-a-brazen-dwarf-sacrificed-for-a-later-reroll`
  and
  `cr-603-10-ricochet-s-first-roll-triggers-a-brazen-dwarf-sacrificed-for-its-tie-reroll`.
- **Issue**: none.

## Whether a coin flipped for an ignored die's reroll was flipped

- **Question**: Under Pixie Guide a d20 comes up 20 and 5; Wall of Fortune
  rerolls the 5, and Pokey, the Scallywagg flips a coin instead and wins, so
  that die reads 20. If CR 706.6 then ignores that die, was the coin flipped,
  for Tavern Scoundrel's "whenever you win a coin flip"?
- **Rules**: CR 614.6, 705.1, 706.6; Pokey's reminder text ("it counts as
  flipping a coin, not rolling a die"); CR of 2026-11-06.
- **Decision**: No. The flip happened instead of the reroll, and an ignored
  die never happened, its rerolls included ("Whether a reroll reaches a die
  before the lowest roll is ignored"); a coin Pokey flips for a d20 that
  Pixie Guide's ignore drops is likewise never flipped. The two 20s then
  differ, so which is ignored is asked.
- **Rejected**: Letting the flip stand, as a coin and not a roll CR 706.6
  cannot reach: the reroll it replaced would not have stood.
- **Site**: `Parun.Engine.Resolve.Effect.throwSettled`'s `rethrow`, proved by
  the scenario
  `cr-706-6-a-coin-flipped-for-an-ignored-die-s-reroll-was-never-flipped`.
- **Issue**: none.

## Which ventures Keen-Eared Sentry counts

- **Question**: "Each opponent can't venture into the dungeon more than once
  each turn." Does an instruction to venture that moves no marker (a player
  owning only Undercity told to venture into the dungeon) count as the one
  venture, so their initiative's venture into Undercity later that turn does
  nothing?
- **Rules**: CR 101.2, 309.2a, 701.49a, 701.49d, 727.2; the card has no
  ruling; CR of 2026-11-06.
- **Decision**: Only a venture that moved the player's venture marker counts:
  each of CR 701.49a-c ends by moving it, and one that enters no dungeon
  carried out none of them.
- **Rejected**: Counting every instruction to venture: the restriction is on
  the act, and a player who could choose no dungeon did not perform it.
- **Site**: `Parun.Engine.PlayerEffect.prohibitsMore`'s Venture count.
- **Issue**: none.

## Whether an Emperor game's shared team turns keep the adjacent attack

- **Question**: CR 805.10 gives the shared team turns option its own combat
  rules, the active team attacking the defending team as a group. Does an
  Emperor game using it still apply CR 809.3c's attack on a neighbour only,
  and if so, whose neighbour?
- **Rules**: CR 801.2, 801.3, 805.1, 805.10, 805.10a-c, 809.2, 809.3a,
  809.3c; CR of 2026-11-06.
- **Decision**: It keeps CR 809.3c, read per attacking player: each player on
  the active team is an attacking player (CR 805.10a), and each creature may
  attack only an opponent seated next to its controller, within its
  controller's range (CR 801.3). The defending team is every opponent one of
  the attacking players may attack. An emperor's creatures attack no one
  until a general's seat empties beside them.
- **Rejected**: Dropping CR 809.3c for attacking multiple players, as the Team
  vs. Team lobby drops CR 803's attack left or right: CR 809.3c is the
  variant's own default, not one of the attack options CR 805.10 contrasts
  itself with, and dropping it lets an emperor attack from the middle of
  their team on the first turn, against CR 809.2's generals protecting the
  emperor. Reading CR 809.3c off the one active seat: CR 805.10a makes every
  teammate an attacking player, and CR 805.10b announces a defending player
  for each creature.
- **Site**: `Parun.Engine.Combat.attackableBy`, gathered by
  `attackableOpponents` and cut per creature by `withinReach`, proved by the
  scenario
  `cr-805-10a-an-emperor-team-s-shared-turn-attacks-from-each-general-s-seat`
  and its `-unrestricted` control.
- **Issue**: #9806.

## When a vanguard's game-start actions are taken

- **Question**: Elvish Champion Avatar's "You begin the game with a 1/1 green
  Elf creature token on the battlefield" is no triggered ability and no
  opening-hand action. Where among CR 103's steps does the token arrive: before
  or after CR 103.6's opening-hand actions, so that a Leyline of Vitality put
  onto the battlefield there does or does not see it enter?
- **Rules**: CR 103.4, 103.4b, 103.6, 103.6a, 103.7, 103.8, 302.6, 401.1,
  402.1, 613.7i, 902.7; the card has no ruling; CR of 2026-11-06.
- **Decision**: With the starting life totals (CR 103.4, 103.4b), before CR
  103.5's opening hands, the starting player's first, then each other
  player's in turn order (CR 103.6's order). The beginning of the game spans
  CR 103's setup (CR 401.1, 402.1, 613.7i), so no Leyline is out yet to see
  the Elf enter.
- **Rejected**: After every CR 103 step before the first turn, once CR 103.7's
  starting plane is set: each Leyline put out from an opening hand would see
  the Elf enter. Inside CR 103.6's window: that window is for cards in an
  opening hand.
- **Site**: `Parun.Engine.Setup.takeGameStartActions`; `Parun.VanguardSpec`'s
  "a vanguard's game-start Elf enters before the opening-hand Leylines".
- **Issue**: none.

## Whether a vanguard's draw prohibition reaches the opening hand

- **Question**: Maralen of the Mornsong Avatar's "You can't draw cards"
  affects the game from the command zone (CR 313.4, 902.7), where the card is
  placed before the game begins (CR 902.3). Does it stop CR 103.5's
  opening-hand draws and a mulligan's redraw, leaving its owner no hand?
- **Rules**: CR 101.2, 103.5, 313.4, 313.6, 902.3, 902.5, 902.5b, 902.7; the
  card has no ruling; CR of 2026-11-06.
- **Decision**: No, on the card's evident intent (owner, 2026-11-26): the
  opening hand's and a mulligan's draws are taken, and the owner draws CR
  902.5's starting hand. Every later draw is barred. Magic Online, the only
  place the card was played, has not applied avatar rules text since Zendikar
  (2009), so its behaviour cannot be observed.
- **Rejected**: Barring them, the literal reading: the prohibition already
  applies at CR 103.5 (CR 902.3, 313.4), and "can't" beats the rule directing
  the draw (CR 101.2). Not chosen because the owner's first card would come
  only from the first draw step's look, and paying 0 life would leave them no
  cards all game. The hand modifier does not decide it: it sets maximum hand
  size too (CR 313.6, 902.5b), and Maralen's is +0.
- **Site**: `Parun.Engine.Event.Core.drawCardSpentReturning`'s
  `DrawKind.OpeningHand`; `Parun.VanguardSpec`'s "a vanguard's
  at-the-beginning-of-the-game life payment sets how many cards Maralen looks
  at".
- **Issue**: none.

## Maelstrom Archangel Avatar and no mana cost

- **Question**: Maelstrom Archangel Avatar copies "a random card with the same
  mana cost as that creature". A creature token or a face-down creature that
  dealt the damage has no mana cost (CR 202.1b), as a land card has: does it
  name a random card with no mana cost, or nothing?
- **Rules**: CR 118.6, 202.1, 202.1b; the card has no ruling; CR of
  2026-11-06.
- **Decision**: Nothing: having no mana cost is the absence of one (CR 202.1b's
  "unpayable cost", CR 118.6), so there is no cost to be the same, as
  `Filter.HasManaCost` answers for any candidate with none. {0} is a mana cost
  and matches {0}.
- **Rejected**: Matching every card with no mana cost, which would copy lands,
  and cards with no mana symbols, for every token that connects.
- **Site**: `Parun.Engine.Resolve.Arms.Zones.offerNamedCopy`'s
  `NamedCopySource.SameManaCostAs`.
- **Issue**: none.

## Whether a permanent that can't become tapped phases in tapped from Oubliette

- **Question**: Ood Sphere's Red-Eye says the goaded creatures "can't become
  tapped unless they're being declared as attackers" until its controller's
  next turn. Phasing keeps the object (CR 702.26d), so the prohibition still
  applies to one Oubliette phased out. When Oubliette leaves, does "tap that
  creature as it phases in this way" tap it?
- **Rules**: CR 101.2, 603.2e, 702.26c, 702.26d; Oubliette's rulings of
  2020-08-07 (no becomes-tapped trigger) and Ood Sphere's of 2023-10-13 ("can't
  be tapped by effects"); CR of 2026-11-06.
- **Decision**: Yes, it phases in tapped. Oubliette's ruling treats it as
  phasing in in that status rather than becoming tapped, as a permanent
  entering tapped does (CR 603.2e), and the prohibition forbids only becoming
  tapped.
- **Rejected**: The tap is an instruction the "can't" beats (CR 101.2), so it
  phases in untapped. Not chosen because no rule or ruling makes phasing in
  tapped a becoming-tapped, and the one ruling on the point says it is not one
  for triggers.
- **Site**: `Parun.Engine.Phasing.phasesInAs`; the scenario
  `ood-sphere-s-goaded-creature-phases-in-tapped-from-oubliette`.

## Whether Chaotic Aether's chaos roll is still a blank roll

- **Question**: Chaotic Aether: "each blank roll of the planar die is a
  {CHAOS} roll". On Pompeii ("Whenever you roll a blank on the planar die"),
  does such a roll trigger the blank-roll ability as well as the chaos one?
- **Rules**: CR 901.3a, 901.9a, 901.9b, 311.7 (CR of 2026-11-06); Chaotic
  Aether's ruling says "rolling any blank face" makes chaos abilities trigger,
  and nothing of blank-roll triggers.
- **Decision**: Yes. The die still shows a blank face and the roll is a blank
  roll; the effect adds that chaos ensues.
- **Rejected**: The roll is a chaos roll instead of a blank one. The card says
  "is", not "instead", and the ruling still calls it rolling a blank face.
- **Site**: `Parun.Engine.Planechase.roll` with
  `Parun.Engine.PlayerEffect.isChaosRoll`; the scenario
  `chaotic-aether-makes-blank-rolls-chaos-rolls-until-a-player-planeswalks-away-from-a-plane`.
- **Issue**: #10005.

## Which of Mirror March's flips Edgar's statement reaches

- **Question**: Edgar, King of Figaro states that "the first time you flip one
  or more coins each turn" those coins come up heads and you win them. Mirror
  March flips "until you lose a flip". Is the whole run the first time, or only
  its first flip?
- **Rules**: CR 705.2, 705.3, 104.4b (CR of 2026-11-06); Edgar's ruling
  applies the statement to a set of coins flipped "at once", and neither card
  has a ruling on flipping until a loss.
- **Decision**: Only the first flip. Each flip of the run waits on the one
  before it, so none is flipped at once with another; the statement is read
  per flip and is spent once the first is recorded.
- **Rejected**: The whole run is one set of flips, as a multi-coin
  instruction is. Every flip would then be won, and the run could never end
  (CR 104.4b's loop), where the card plainly expects a loss.
- **Site**: `Parun.Engine.Resolve.Arms.Damage.flipCoinArm`'s `untilLost`; the
  scenario `coin/cr-705-3-edgar-wins-only-the-first-of-mirror-march-s-flips`.
- **Issue**: #10422.

## A resolution-time draw out of a face-down pile

- **Question**: CR 406.4 lets a player instructed to choose an exiled card
  choose a face-down pile instead, "and then a card is chosen at random from
  within that pile". Where the pile also holds cards the instruction refuses
  (Extract Power's pile of both players' cards, offered to Mind Raker's "a
  card an opponent owns"), is a refused card drawable while the effect
  resolves?
- **Rules**: CR 406.4, 608.2c, 608.2d, 601.2e (CR of 2026-11-06); no ruling
  on any processor or on Extract Power addresses it.
- **Decision**: No. The draw is the instruction's own choice made at random,
  so it ranges over the pile's cards the instruction admits, and CR 608.2d
  forbids an illegal option. An accepted "may" therefore always moves a card,
  and its "If you do" holds.
- **Rejected**: The draw over the whole pile, a refused card being no pick.
  That is the posture while casting or paying (`Target.drawFromPiles`,
  `Cost`'s `PutExiledIntoGraveyard`), where CR 601.2e reverses an illegal
  announcement; at resolution nothing reverses, so the player would accept an
  instruction that then does nothing, and Blight Herder would move one card
  where two could go.
- **Site**: `Parun.Engine.Target.onePiled`; the scenario
  `cr-406-4-mind-raker-draws-only-the-opponent-s-card-out-of-a-pile-shared-by-two-owners`.
- **Issue**: #11048.
