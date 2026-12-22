# What Bison Whistle's "otherwise" covers

- **Question**: Bison Whistle looks at the top card: "If it's a Bison card, you
  may put it onto the battlefield. If it's a creature card, you may reveal it
  and put it into your hand. Otherwise, you may put it into your graveyard."
  May a Bison card that is no creature card (Firdoch Core), or a creature card
  its controller declined to take, go to the graveyard?
- **Rules**: CR 608.2c, 702.73a; no ruling (Scryfall's for Bison Whistle
  checked, 2026-12-22); CR of 2026-11-06.
- **Decision**: "Otherwise" answers the sentence before it alone: the graveyard
  is offered exactly when the card is not a creature card and still in the
  library. Firdoch Core, declined for the battlefield, may go there; a
  declined creature card stays on top.
- **Rejected**: "Neither a Bison nor a creature card", which reads the word
  past the sentence it follows; and "whenever the card was not moved", which
  makes it the "if you don't" the card does not print (Parcelbeast does).
- **Site**: `data/cards/bison-whistle.json`'s last clause, proved by the
  scenarios
  `bison-whistle-may-put-a-declined-noncreature-bison-card-into-the-graveyard`
  and `bison-whistle-puts-a-creature-card-into-hand-and-never-into-the-graveyard`.
- **Issue**: #14479.
