# Whether Goblin Bookie can be activated with nothing to reroll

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
  `Parun.Engine.ActivationRestriction`, proved by the scenario
  `data/scenarios/dice/cr-117-1b-goblin-bookie-is-not-offered-at-priority-when-no-roll-is-under-way.json`.
- **Issue**: PR #4020.
