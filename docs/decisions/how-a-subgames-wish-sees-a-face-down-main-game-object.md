# How a subgame's wish sees a face-down main-game object

- **Question**: CR 730.1b gives main-game effects no meaning in a subgame. A
  subgame's wish is offered a face-down main-game permanent, such as a
  manifested sorcery. Is it matched as its printed card or as its face-down
  2/2?
- **Rules**: CR 110.5, 701.40a, 708.2, 708.2a, 730.1b, 730.4; CR of 2026-11-06.
- **Decision**: As the face-down 2/2 with no name. CR 701.40a's defining effect
  has no meaning here (CR 730.1b), but CR 708.2a itself gives a face-down
  permanent these values, and face down is a status (CR 110.5).
  Living Wish can fetch a manifested sorcery and Burning Wish cannot.
- **Rejected**: Reading every entry through its printed face. That turns CR
  730.1b's bar on effects into a bar on what the object is, and it lets the
  wish name a card by a face the object does not have.
- **Site**: `Parun.Engine.Event.Outside.eligible`, proved by
  `Parun.OutsideTheGameSpec`'s "CR 708.2/730.4 a manifested main-game sorcery
  is offered to a subgame's wish as a creature and not as a sorcery".
- **Issue**: none.
