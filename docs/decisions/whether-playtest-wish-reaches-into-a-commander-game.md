# Whether Playtest Wish reaches into a Commander game

- **Question**: CR 903.11 keeps cards from outside the game out of a Commander
  game, but for "effects that specifically bring cards into Commander games".
  Is Playtest Wish one? Is The Rebellious Intelligence?
- **Rules**: CR 207.2, 903.11, 903.11a; CR of 2026-11-06. Neither card
  has a ruling.
- **Decision**: Yes. Its reminder text says which cards it finds in a game of
  "Unknown event commander sealed", so it is meant to work in one. The card
  played still meets CR 903.11a: no name the player had in their starting deck
  or owns in the game, and no color outside their commander's identity. Likewise
  The Rebellious Intelligence, whose reminder text says what its random card is
  in a Commander game.
- **Rejected**: No, since reminder text has no game function (CR 207.2): the
  text is read for what the effect specifically does, and a Wish that did
  nothing in the format it was made for would contradict it.
- **Site**: `Parun.Engine.PlayerEffect.opensOutside` and
  `Parun.Engine.Event.Outside.payloadOffer`, proved by the scenarios
  `outside-the-game/cr-903-11-playtest-wish-casts-a-playtest-card-in-a-commander-game`
  and `outside-the-game/cr-903-11a-the-rebellious-intelligence-takes-a-random-card-into-a-commander-game`.
- **Issue**: #16905, #16875.
