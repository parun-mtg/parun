# What a land could produce by its own resolution's choices

- **Question**: Fire Lord Ozai adds {R} for a creature he may sacrifice as his
  ability resolves, and Metalworker {C} for artifact cards it reveals from a
  hand. Made lands by Ashaya, Soul of the Wild, what could they produce?
- **Rules**: CR 106.7, 118.12, 402.3, 608.2d; CR of 2026-11-06. CR 106.7 asks
  what the ability "would produce" and ignores only whether its costs could be
  paid. It does not say how a choice the resolution makes is answered.
- **Decision**: Every outcome those choices allow counts. A "may" can be taken,
  and a count a choice settles is read at none, one and two. A choice public
  information rules out is not assumed: with no other creature to sacrifice,
  Ozai could produce nothing. A choice made from a hand reads only how many
  cards are in it: with any card in hand Metalworker could produce {C}, with
  none nothing. The sacrificed creature's power is a count like any other, so a
  lone Ornithopter still lets Ozai produce {R}.
- **Rejected**: Reading the real hand. It is nearer the letter of CR 106.7, but
  whether Break the Ice may target Metalworker would then reveal a hidden hand.
  Assuming every outcome possible, which has Ozai alone produce {R}, though CR
  106.7 ignores only costs.
- **Site**: `Parun.Engine.Production.settledCaps` and `gatePayable`, and
  `Parun.Engine.Foresight.foresee` for what is settled outside a slot, proved by
  the scenarios
  `reflecting-pool-taps-for-red-beside-a-land-fire-lord-ozai-with-a-creature-to-sacrifice`,
  `reflecting-pool-taps-for-colorless-beside-a-land-metalworker-with-only-a-nonartifact-card`
  and
  `break-the-ice-destroys-a-metalworker-made-a-land-only-while-its-controller-holds-a-card`.
- **Issue**: #14533.
