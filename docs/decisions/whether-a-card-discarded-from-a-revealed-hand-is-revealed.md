# Whether a card discarded from a revealed hand is revealed

- **Question**: A player under Telepathy ("Your opponents play with their hands
  revealed") discards a land to Psychic Miasma, and Library of Leng puts it on
  top of their library. Was it put there "without being revealed", so that its
  characteristics are undefined?
- **Rules**: CR 400.2, 701.9c, 701.20a; CR of 2026-11-06. Library of Leng's
  ruling (2004-10-04, "the card is not revealed unless the spell or ability
  requiring the discard specifically says it is") does not speak of a card
  already revealed; Telepathy and Psychic Miasma have no ruling on it.
- **Decision**: No, it was revealed. CR 400.2 calls the cards of a hidden zone
  shown this way "revealed", and the card is still so as it leaves, so its
  characteristics are defined. A card every player merely sees, as both do under
  Mindslaver in a two-player game (CR 724.4), was not revealed.
- **Rejected**: Asking for a reveal the discard itself makes, on the ruling's
  letter: it would undefine a card a spell's own earlier instruction revealed,
  too, which CR 701.20a keeps revealed until the spell is done with it.
- **Site**: `Parun.Engine.Visibility.revealedByGrant`, through
  `Parun.Types.Moved`'s `sightLeaving`. Proved by the scenarios
  cr-701-9c-a-land-discarded-from-a-hand-telepathy-reveals-returns-psychic-miasma
  and
  cr-701-9c-a-land-discarded-from-a-hand-only-mindslaver-shows-does-not-return-psychic-miasma.
- **Issue**: #14347.
