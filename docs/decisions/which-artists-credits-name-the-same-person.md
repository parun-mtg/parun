# Which artists credits name the same person

- **Question**: Bursting Beebles and Erase (Not the Urza's Legacy One) ask
  whether permanents share an artist. Are `Pete "Fear Me" Venters`, as
  Unhinged credits him, and `Chris Rahn, age 36` the Pete Venters and Chris
  Rahn of other sets? And whose is a card of two artists, or of two faces?
- **Rules**: CR 109.3 (CR of 2026-11-06): an artist is no characteristic, and
  no rule says more. The ruling on Greatest Show in the Multiverse (2022-10-07)
  has two cards share an artist if they have one in common.
- **Decision**: A nickname in quotes, an age after a name, and a name's first
  writing where a credit gives it in two scripts are dropped, so each is the
  person other sets credit. Names joined by `&` are each an artist of the card.
  A double-faced card has the artist of the face it shows, its front outside the
  battlefield and the stack; any other card those of its every face, as a split
  card's halves; a melded permanent its first card's, with no land's
  art. What has no printing shares no artist, unless an effect gave it one, and
  no art.
- **Rejected**: Each credit as it is printed, by which Erase, a Pete Venters
  card itself, would not match his others. Both faces of a double-faced card:
  only one is there to be seen.
- **Site**: `script/ingest/printing-art.jq`'s `credit`, and
  `Parun.Engine.Game.printingShowing`. Proved by the scenarios named
  `bursting-beebles-*`, `artful-looter-*` and `park-map-*`.
- **Issue**: #16825.
