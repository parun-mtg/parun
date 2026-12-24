# How many commanders Brisela puts into the command zone

- **Question**: Gisela, the Broken Blade and Bruna, the Fading Light are both
  a player's commanders (CR 903.13f) and have melded into Brisela, Voice of
  Nightmares. She would be put into her owner's hand, and they take CR
  903.9b's offer. CR 903.9c sends "the card that represents it and is a
  commander" to the command zone, and here two cards are. Does one go, or
  both, and is the owner asked once or once for each?
- **Rules**: CR 702.124d, 702.124e, 903.3b, 903.9b, 903.9c; CR of 2026-11-06.
- **Decision**: One offer, for the one permanent that would move, and both
  cards go. CR 903.9c sends to the hand only "each component representing it
  that isn't a commander", which neither card is. A Cubwarden merged with
  Brisela is such a component, and goes to the hand alone.
- **Rejected**: One card, the owner's pick (CR 702.124e): it puts the other
  commander into the hand, where CR 903.9c sends no commander. One offer for
  each card: CR 903.9b offers the commander that would be put into the hand,
  which is the permanent.
- **Site**: `Parun.Engine.Commander.commandZoneComponents`, proved by the
  scenarios
  `cr-903-9c-brisela-returned-to-hand-puts-both-commanders-into-the-command-zone`
  and
  `cr-903-9c-a-cubwarden-merged-over-brisela-goes-to-hand-without-her-commanders`
  (`data/scenarios/meld/`).
- **Issue**: #15676.
