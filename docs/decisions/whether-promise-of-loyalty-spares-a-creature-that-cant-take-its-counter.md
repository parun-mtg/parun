# Whether Promise of Loyalty spares a creature that can't take its counter

- **Question**: "Each player puts a vow counter on a creature they control and
  sacrifices the rest." A player's only creatures can't have counters put on
  them (Melira's Keepers, or any creature under Solemnity). Does the player
  still pick one, which is kept with no counter, or are they all "the rest"?
- **Rules**: CR 101.3, 608.2d; Promise of Loyalty's ruling of 2021-04-16, "must
  put a vow counter on a creature they control if able"; Agitator Ant's of
  2020-04-17, a creature that can't have the counters can't be chosen; CR of
  2026-11-06.
- **Decision**: They are all sacrificed. The pick is of the creature the
  counter goes on, so one that can't take it is never picked (CR 608.2d), and
  with none picked every creature is the rest.
- **Rejected**: Picking among all of them where none can take the counter, as a
  mandatory blight does
  (`what-a-mandatory-blight-puts-its-counters-on-when-no-creature-can-take-them.md`):
  that rests on CR 701.68d's own words about blighting.
- **Site**: `Parun.Types.PickedAct.PutCounter`, in
  `data/cards/promise-of-loyalty.json`, proved by the scenario
  `counter-restriction/cr-608-2d-promise-of-loyalty-s-vow-is-not-offered-to-melira-s-keepers`.
- **Issue**: #15495.
