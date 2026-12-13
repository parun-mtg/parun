# Whether a player may reveal an empty hand

- **Question**: Liar's Pendulum's "You may reveal your hand. If you do and
  your opponent guessed wrong, draw a card." over an empty hand: may its
  controller choose to reveal, and so draw?
- **Rules**: CR 118.3, 118.12, 608.2d, 609.3, 701.20a; Liar's Pendulum's
  rulings of 2004-12-01 (none on an empty hand; no Scryfall or MTGJSON
  ruling on revealing one, searched 2026-12-13); CR of 2026-11-06.
- **Decision**: Forced: once the reveal is chosen, "If you do" holds whatever
  it showed (CR 118.12). Not forced: the reveal may be chosen. "Your hand" is
  a sweep naming the whole hand, not a card to choose, so an empty one makes
  nothing impossible (CR 608.2d), consumes no resource (CR 118.3), and is done
  as far as possible (CR 609.3): the controller reveals nothing and draws if
  the guess was wrong.
- **Rejected**: Revealing an empty hand as impossible, so not offered and no
  draw: CR 701.20a defines revealing a card and is silent on a hand holding
  none, and the engine reads every other sweep over nothing (a discard of
  "these cards", a look) the same way.
- **Site**: `Parun.Engine.Resolve.Common.clauseIsImpossible`'s `Effect.Reveal`
  arm (`choosesFromNothing`), and `Parun.Engine.Resolve.recordTaken`. Proved
  by `data/scenarios/liars-pendulum/liars-pendulum-guesses-over-an-empty-hand.json`.
- **Issue**: #12658.
