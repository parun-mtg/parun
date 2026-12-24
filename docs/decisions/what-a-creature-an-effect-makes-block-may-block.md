# What a creature an effect makes block may block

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
  `cr-509-1b-a-switch-that-would-leave-charging-rhino-blocked-by-two-moves-nobody.json`,
  `cr-509-1b-a-blocker-that-can-t-block-any-more-is-not-switched.json` and
  `cr-702-111b-a-switch-that-would-leave-a-menace-attacker-blocked-by-one-moves-nobody.json`;
  `data/scenarios/false-orders/`'s
  `cr-509-3a-false-orders-has-its-target-block-an-attacker-it-could-block.json`,
  `cr-509-1b-false-orders-never-has-its-target-block-charging-rhino-as-a-second-blocker.json`,
  `cr-509-1b-false-orders-never-has-its-target-block-a-menace-attacker-alone.json`
  and `cr-509-1a-false-orders-never-has-a-tapped-target-block.json`.
- **Issue**: #5005.
