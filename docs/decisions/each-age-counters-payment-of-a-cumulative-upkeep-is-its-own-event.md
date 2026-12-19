# Each age counter's payment of a cumulative upkeep is its own event

- **Question**: A cumulative upkeep cost with a choice is paid once per age
  counter. Are the payments one event or one each? Sheltering Ancient with
  three age counters, its counters all on one creature under Hardened Scales,
  ends with 6 or 4; Wall of Shards' three gains of 1 trigger Ajani's Pridemate
  three times or once; Psychic Vortex's two draws are each an instruction to
  draw one card, or one to draw two, which Alms Collector replaces.
- **Rules**: CR 601.2h, 702.24a; Sheltering Ancient's and Wall of Shards'
  rulings of 2006-07-15; Alms Collector's of 2017-08-25 (count the word
  "draw"), whose one "draw" here is paid once per counter; CR of 2026-11-06. Rule 702.24a makes each choice
  separately per age counter and 601.2h pays the costs in any order, but
  neither says whether parts naming one object or player combine.
- **Decision**: One event per age counter: each copy of the cost is chosen for
  and paid alone, so a placement, a gain or a one-card draw instruction per copy. A fixed life payment,
  which carries no choice, is still summed (`Cost.lifeSummed`, CR 119.4).
- **Rejected**: One event per recipient, summing every copy naming the same
  creature or opponent, `a-dragon-chosen-for-two-colours-gets-its-counters-in-one-placement.md`'s
  reading for one instruction. Here the copies are separate costs, chosen for
  separately and paid in an order, not one instruction's simultaneous parts.
- **Site**: `Parun.Engine.Cost.repeated`, and `payComponent`'s `DrawCard`
  arm, proved by the scenarios
  `sheltering-ancient/each-age-counter-is-its-own-placement-under-hardened-scales`,
  `wall-of-shards/each-age-counter-is-its-own-life-gain-for-ajanis-pridemate`
  and `psychic-vortex/cr-702-24a-alms-collector-doesn-t-apply-to-psychic-vortex-s-draws-for-two-age-counters`.
- **Issue**: #12131.
