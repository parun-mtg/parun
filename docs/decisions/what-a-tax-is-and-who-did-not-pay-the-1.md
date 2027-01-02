# What a tax is, and who did not pay the 1

- **Question**: Tax Taker triggers when an opponent "pays a tax from a spell or
  permanent you control", and The Rhystic Friends when a player "doesn't pay the
  1", "for any optional cost of {1}". No rule defines either.
- **Rules**: CR 118.3, 118.7, 118.12, 118.12a, 508.1h, 509.1d, 601.2f, 800.4f;
  Tax Taker's rulings of 2024-11-08 (an attack's costs are one tax; a payment
  other than mana is none); CR of 2026-11-06.
- **Decision**: A tax is mana paid
  - for a cost a resolving spell or ability offers (a ward cost too), all a
    player pays for one offer, or for one loop's offers, together;
  - for a declaration of attackers or blockers, or for the cost increases of one
    spell or ability (Elite Spellbinder's on the card it lets a player cast
    included), once for each player whose effects asked it, and only the share
    theirs asked.

  An increase counts before any reduction, in any kind of mana, and never for
  more than the mana paid. "The 1" goes unpaid when a player does not pay an
  optional cost offered as a spell or ability resolves that comes to {1} and
  nothing else, "{1} for each" of one thing included, whether they declined or
  could not pay. In a loop each offer counts.
- **Rejected**: Reductions taken off the taxes first, which would have a
  Sapphire Medallion refuse Thalia's controller a Treasure its owner's mana still
  paid for. A floor under a cost (Trinisphere) or a mana payment of any amount
  (Minds Aglow) as a tax: neither asks extra mana of a stated amount. An increase
  a card was given for good, which is the card's own by the time it is cast.
  {1} beside another part or as one of several options (Winter's Chill) as "the
  1", and kicker {1} or a toll of {1} on attacking: nobody is offered {1} there
  and refuses it. A player who has left the game as one who did not pay: they are no
  player any more, though the cost is unpaid (CR 800.4f).
- **Site**: `Parun.Engine.Resolve.Effect.recordAnswer`,
  `Parun.Engine.Combat.payTolls`, `Parun.Engine.PlayerEffect.spellTaxes` and
  `activationTaxes`, and `Parun.Engine.Cost.permissionTaxes`, proved by the
  `tax-taker-*` and `the-rhystic-friends-*` scenarios.
- **Issue**: #16921.
