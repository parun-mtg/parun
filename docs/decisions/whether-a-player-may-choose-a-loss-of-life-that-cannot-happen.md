# Whether a player may choose a loss of life that cannot happen

- **Question**: "You may have target player lose 3 life. If you do, ..." (Ob
  Nixilis, the Fallen) against a player who can't lose life. May the
  controller still choose the loss, and so get what follows "If you do"?
- **Rules**: CR 101.2, 118.12, 119.7, 119.8, 608.2d; no ruling on these cards;
  CR of 2026-11-06.
- **Decision**: No. The loss is an impossible option (CR 608.2d), so it is not
  offered and nothing hanging on it happens; an "If you don't" (Choice of
  Damnations) does. Teferi's Protection's ruling of 2017-08-25 calls gaining
  life impossible under such an effect and says the same is true of losing it.
  A loss that several players would have is offered while any of them can lose
  life.
- **Rejected**: Offering it because CR 119.8 forbids only a cost of *paying*
  life where CR 119.7 forbids any cost of gaining it. CR 608.2d needs neither
  sentence, and withholds a gain and a loss alike.
- **Site**: `Parun.Engine.Resolve.Common.effectIsImpossible`'s `LoseLife` arm,
  proved by the scenarios
  `ob-nixilis-the-fallen-under-platinum-emperion-is-not-offered-the-loss` and
  `choice-of-damnations-under-platinum-emperion-always-makes-the-opponent-sacrifice`.
- **Issue**: #14778.
