# Whether a new plane for Polis the Planeshifter can be the one it has

- **Question**: Polis the Planeshifter's lost flip says "choose a new plane for
  Polis the Planeshifter". Can that be the plane last chosen?
- **Rules**: CR 608.2d and CR 607.2d, which say nothing of a choice made again.
  CR 115.7 rules on "new targets" alone. CR of 2026-11-06.
- **Decision**: yes. It is the enters ability's random choice made over, among
  every plane in the reference, and "the last chosen plane" is its answer.
- **Rejected**: drawing among the other planes. The card says "the last chosen
  plane", which reads the choice and not a change of plane, and "new targets"
  may be the old ones too (CR 115.7d).
- **Site**: `Parun.Engine.Event.Choice.chooseQuality`'s `RandomCard` arm;
  `data/scenarios/polis-the-planeshifter-may-choose-the-plane-it-has-again.json`.
- **Issue**: #16915
