# Whether a player who can't be made to discard may choose to discard an empty hand

- **Question**: An opponent's Raphael's Technique says "each player may discard
  their hand and draw seven cards". May a player Tamiyo, Collector of Tales
  keeps from discarding choose that with no cards in hand?
- **Rules**: CR 101.2, 608.2d, 701.9a; CR of 2026-11-06.
- **Decision**: Yes. Raphael's Technique's ruling of 2026-01-27 lets a player
  discard a hand of zero cards, and no card is then discarded for Tamiyo to
  forbid. With a card in hand the option is withheld: Tamiyo's ruling of
  2019-05-03.
- **Rejected**: Withholding it, reading Tamiyo's ruling ("the option ... to
  discard a card, you can't take that option") as reaching every option worded
  as a discard. That option is to discard a card, and this one discards none.
- **Site**: `Parun.Engine.Resolve.Common.effectIsImpossible`'s
  `Discard.These` arm. Proved by the scenario
  `cr-608-2d-tamiyo-leaves-an-empty-hand-to-discard-to-an-opponents-raphaels-technique`.
- **Issue**: #15504.
