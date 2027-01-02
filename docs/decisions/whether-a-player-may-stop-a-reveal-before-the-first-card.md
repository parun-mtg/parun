# Whether a player may stop a reveal before the first card

- **Question**: Whammy Burn has you reveal cards from the top of your whammy
  deck "until you reveal an Island or choose to stop", and Zyym, Mesmeric Lord
  has an opponent reveal their hand one by one "until you say stop". May you
  stop before anything is revealed?
- **Rules**: CR 608.2c; CR of 2026-11-06. Zyym's ruling (2019-11-12): "After
  each is revealed, they must wait for you to choose to continue or stop."
  Whammy Burn's rulings are silent.
- **Decision**: No. The first card is revealed, and the question comes after
  each one. Zyym's ruling puts it there, and Whammy Burn's "until" is read the
  same way.
- **Rejected**: Asking before the first card of Whammy Burn, which would let it
  be stopped with nothing revealed.
- **Site**: `data/cards/whammy-burn.json` and
  `data/cards/zyym-mesmeric-lord.json`, each a `Repeat`, which runs its body
  before it asks. Proved by the scenarios
  whammy-burn-revealing-an-island-first-asks-nothing and
  zyym-mesmeric-lord-discards-a-lone-card-and-asks-nothing.
- **Issue**: #16872.
