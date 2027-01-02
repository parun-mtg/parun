# Which cards are Un-cards

- **Question**: Underdome's mana pays only "Un-costs", and Spatula of the Ages
  finds "a silver-bordered or acorn permanent card". Which cards are those, and
  what of a card printed both ways, or a copy?
- **Rules**: CR 109.3, 707.2, neither of which makes a border or a stamp a
  characteristic. Underdome's ruling (2020-02-29): any cost imposed by a
  silver-bordered card, its spell's, its ability's, or one paid as an ability
  resolves.
- **Decision**: The mark is the card's, not the printing's: a card is one where
  every paper printing is silver-bordered or acorn-stamped, acorn having
  replaced the silver border. Basic lands, playtest cards and cards also printed
  in black border aren't. MTGJSON's oversized memorabilia don't count as
  printings. An Alchemy card whose one paper printing has the acorn is one. A
  copy answers for the card it is, so a Clone of an Un-card is none
  and neither is a token.
- **Rejected**: The printing played, which would make one card pay differently
  by the copy in the deck. Silver borders alone, which would leave Underdome
  paying for none of Unfinity.
- **Site**: `Parun.Types.Card.unCard`, set by `script/ingest/un-cards.sh` and
  read by `Parun.Engine.Game.isUnCard`, proved by the `underdomes-red-*` and
  `spatula-of-the-ages-*` scenarios.
- **Issue**: #16864.
