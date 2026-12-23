# A Dragon chosen for two colours gets its counters in one placement

- **Question**: Call the Spirit Dragons puts a +1/+1 counter on a Dragon of
  each colour, and a two-colour Dragon may be chosen for both (its rulings).
  Is that one placement of two counters or two of one? Under Hardened Scales
  it ends with 3 or 4.
- **Rules**: CR 608.2e, 608.2f, 616.1; the card's rulings of 2025-04-04; CR of
  2026-11-06. CR 608.2f processes the instruction simultaneously but does not
  say how two parts naming one object combine.
- **Decision**: One placement of the sum, "Whether infect and toxic from one
  source give poison once"'s reading: the chosen Dragons are swept once, each
  gets the number of colours it was chosen for, in one event group. A loop
  placing counters on one permanent for several members is one placement too:
  Vraska, Regal Gorgon's -10, for each creature card.
- **Rejected**: A placement per colour, which lets one CR 616.1 replacement
  apply twice to one object's counters from one instruction.
- **Site**: `data/cards/call-the-spirit-dragons.json`'s summed quantity, proved
  by the scenario
  `call-the-spirit-dragons-puts-a-two-color-dragons-counters-in-one-placement`;
  and `Parun.Engine.Resolve.Arms.Counters.putCounters`, which sums one
  instruction's parts by permanent and kind, proved by the scenario
  `river-heralds-boon-on-one-merfolk-is-one-placement-under-hardened-scales`;
  and `Parun.Engine.Resolve.Common.settlePool`, which sums a loop's, proved by
  the scenario
  `vraska-regal-gorgon-minus-ten-under-hardened-scales-is-one-placement-on-each-creature`.
- **Issue**: #7697, #15266.
