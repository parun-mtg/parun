# Whether a forced cast must pay an optional cost the spell can't be cast without

- **Question**: An effect has a player cast a card "if able" (Wild Evocation),
  and only an optional additional cost that needs no mana ability makes the
  cast possible: Into the Flood Maw's gift or Cruel Alliance's teamwork with no
  target otherwise, or Johann's Stopgap's bargain where a tax goes unpaid. May
  the player decline that cost and keep the card?
- **Rules**: CR 118.3c, 118.8b, 118.8c, 508.1d, 601.2b, 601.2c, 601.2e, 608.2g,
  702.166a, 702.174a, 702.194a; Wild Evocation's rulings of 2010-08-15; CR of
  2026-11-06.
- **Decision**: No. The cast is possible, and the player "must cast that card if
  it's possible to do so, even if they don't want to". The one way out the
  rulings give is activating no mana abilities (CR 118.3c), so mana already in
  the pool counts too. Declining stays open wherever the spell can be cast
  without the cost.
- **Rejected**: Any optional cost may be declined, from the same rulings' "if the
  card has optional additional costs ... the player may pay those". That says a
  forced cast doesn't stop a player from paying them, not that refusing one
  makes the cast impossible. CR 508.1d excuses an attacker from a cost, but is
  about attacks alone; the only excuse for a cast is CR 118.8c's.
- **Site**: `Parun.Engine.Cast.announceOptionalCosts`, on the last asking
  `Parun.Engine.Resolve.Effect.offerCastOnce` makes. The scenarios
  wild-evocation-casts-into-the-flood-maw-promising-its-gift-once-declined-twice,
  wild-evocation-casts-cruel-alliance-with-teamwork-once-declined-twice,
  wild-evocation-casts-johann-s-stopgap-bargained-once-its-tax-goes-unpaid-twice
  and
  wild-evocation-casts-bloodchief-s-thirst-kicked-with-unspent-mana-once-declined-twice
  prove it.
- **Issue**: #15196.
