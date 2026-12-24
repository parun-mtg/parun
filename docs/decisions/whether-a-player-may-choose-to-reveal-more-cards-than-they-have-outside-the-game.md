# Whether a player may choose to reveal more cards than they have outside the game

- **Question**: "You may reveal exactly two cards you own with different names
  from outside the game" (Extrapolate the Impossible) with one name out there.
  May the player still choose to, and so put that card into their hand? Or "you
  may reveal a sorcery card" (Burning Wish) with no sorcery out there?
- **Rules**: CR 101.3, 201.2b, 400.11c, 608.2d, 609.3; no ruling on these
  cards; CR of 2026-11-06.
- **Decision**: No. Revealing the stated number is an impossible option (CR
  608.2d), so it is not offered and nothing comes in. The Mimeoplasm's ruling of
  2011-09-22, "You can't choose to exile just one creature card", reads "you may
  exile two creature cards" the same way. Where the instruction is one of two
  options (Karn, the Great Creator), only the other is offered. "Up to" is always
  possible.
- **Rejected**: Revealing the one card and bringing it in, by CR 609.3: that rule
  says how much of an instruction is carried out, not whether it may be chosen.
  Offering the choice as a library search is offered (CR 701.23b): that rule is
  about searching, and these cards don't search.
- **Site**: `Parun.Engine.Event.Outside.outsideFallsShort`, read by
  `Parun.Engine.Resolve.Common.effectIsImpossible`; proved by
  `Parun.OutsideTheGameSpec`'s "CR 608.2d Extrapolate the Impossible with one
  name outside the game is not offered, and brings in nothing".
- **Issue**: #15636.
