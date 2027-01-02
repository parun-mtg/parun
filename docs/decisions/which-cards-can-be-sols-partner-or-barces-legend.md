# Which cards can be Sol's partner or Barce's legend

- **Question**: Sol, Advocate Eternal allows two commanders "if this is one of
  them" and says nothing of the other but that it becomes legendary. Barce,
  Friend Finder is played with "any other legend with one color identity or
  less". Can the other be a noncreature card?
- **Rules**: CR 702.124a, 702.124h, 704.5j, 903.3, 903.4; CR of 2026-11-06.
  MTGJSON lists no ruling on it.
- **Decision**: Sol's partner is any card CR 903.3 would allow as a commander
  were it legendary: a creature, a Vehicle, a Spacecraft with a power/toughness
  box, or a card that says it can be one. Barce's legend is any legendary card
  with at most one colour in its identity.
- **Rejected**: Any card at all for Sol, an instant included: the card waives
  the supertype and no other requirement. Legendary creatures alone for Barce:
  the two are played "as though they each had partner", which asks only for a
  legendary card, and her second ability says "legendary creature" where it
  means one.
- **Site**: `Parun.Engine.Commander.Designation.admitsBeside`, proved by the
  scenarios `sol-advocate-eternal-beside-an-instant-designates-neither` and
  `barce-friend-finder-lets-a-colorless-legendary-artifact-be-a-second-commander`.
- **Issue**: #16850.
