# Who owns a card cast from another player's sideboard

- **Question**: Alice casts a card from Bob's sideboard with Command the Chaff.
  Whose card is it, and so whose graveyard does it go to?
- **Rules**: CR 108.3, 108.3b, 400.3, 400.11b; CR of 2026-11-06. CR 108.3 makes
  the owner of a card brought into the game "the player who brought it into the
  game"; CR 108.3b makes the owner of a card in a sideboard the player who
  started the game with it there. The card's rulings don't say.
- **Decision**: Bob. CR 108.3b names him while the card is outside the game, and
  nothing in the effect changes that as it is cast.
- **Rejected**: Alice, as the player who brought it in. CR 108.3b describes
  bringing cards in as something a player does with "cards they own", where the
  two rules name one player; read past that, CR 108.3 would hand Alice a card of
  Bob's for good, which only ante does (CR 407.3).
- **Site**: `Parun.Engine.Event.Outside.holdSideboard`, proved by the scenario
  `command-the-chaff-s-instant-goes-to-its-owner-s-graveyard`.
- **Issue**: #16820.
