# When a permanent phasing in under another player came under their control

- **Question**: Bob takes Alice's Avalanche Riders with Act of Treason and
  phases them out with Reality Ripple. Act of Treason ends at cleanup, Alice's
  upkeep passes, and in Bob's next untap step the Riders phase in under Alice's
  control. Does her upkeep after that ask for their echo? It does if they came
  under her control as they phased in, and not if they did as Act of Treason
  ended, before her last upkeep.
- **Rules**: CR 702.26b, 702.26d, 702.26f, 702.30a; CR of 2026-11-06.
- **Decision**: As they phased in, so her echo triggers. The phasing itself is
  still no change of control: nothing that triggers on one does.
- **Rejected**: As the control effect ended. The Riders were then treated as not
  existing (CR 702.26b) and as under nobody's control (CR 702.26d), and that
  effect stops affecting them "once it's phased in" (CR 702.26f). Never, by
  CR 702.26d's "won't treat the phasing event as having caused": what gave
  Alice control is the effect's ending, not the phasing.
- **Site**: `Parun.Engine.Event.Record.sampleControl`; proved by the scenario
  `cr-702-30a-a-permanent-phasing-in-under-another-player-owes-them-echo`.
- **Issue**: #14943.
