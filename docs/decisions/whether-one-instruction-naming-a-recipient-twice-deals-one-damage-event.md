# Whether one instruction naming a recipient twice deals one damage event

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
  and nobody is asked, though joined parts there are. A loop's one action is one
  moment too: Stench of Evil deals a player one event for all their lands.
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
  `harms-way-back-onto-its-recipient-takes-pyromancers-gauntlet-once-*`, and
  for an attacked planeswalker that is also a creature at
  `Parun.Engine.Event.Step.rejoinUnmoved`, proved by
  `harms-way-back-onto-an-attacked-animated-planeswalker-takes-torbran-once-*`; the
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
  `temple-altisaurs-prevent-all-of-a-part-moved-onto-a-dinosaur-they-let-1-through-to`;
  and a trampler's damage to the planeswalker blocking it, assigned to it as
  both, at `Parun.Engine.Damage.dealWave`, proved by
  `torbran-adds-to-a-trampler-s-damage-to-the-planeswalker-blocking-it-once`;
  and a loop's damage at `Parun.Engine.Resolve.Common.settlePool`, proved by
  `stench-of-evil-deals-one-event-for-two-lands-under-artists-talent`.
- **Issue**: #2586, #6251, #6267, #11783, #11788, #11791, #11810, #15005, #15264.
