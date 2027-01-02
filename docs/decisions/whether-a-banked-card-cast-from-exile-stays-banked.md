# Whether a banked card cast from exile stays banked

- **Question**: Alice banks Memory Bank in a match's first game and casts it from
  exile in the second. Does she begin the third with it in exile, or in her
  deck? And what else of her deck does a banked card count as?
- **Rules**: CR 100.6a, 103.2a, 400.7, 728.1, 728.2, 730.2; CR of 2026-11-06.
  The card: "exile it until the end of the match". Its rulings: "Banked cards
  begin the next games in a match in exile", and "once you cast a banked card
  from exile, it behaves like any other spell".
- **Decision**: In exile, castable again. Banking lasts for the match, and what
  one later game does with the card is over with that game. A restarted game is
  another game of the match, so it too begins with every banked card in exile, one
  banked in the game restarted included; a subgame is played with the library
  alone (CR 730.2), and leaves them there. A banked card counts toward the
  minimum deck size and the copies a deck may hold, and is otherwise not in the
  starting deck, as a companion's condition reads it.
- **Rejected**: Ending the bank with the cast, as CR 400.7 ends an exile's
  duration within one game. The ruling says "the next games", not the next one,
  and no zone carries over between games for the card to have left.
  Counting it in the starting deck: the card says only that it "still counts
  toward your deck minimum".
- **Site**: `Parun.Engine.Bank`, `Parun.Play.Banked.into` and
  `Parun.Legality.inDeck`; `Parun.MatchScopeSpec`'s Memory Bank cases,
  `Parun.Play.BankedSpec` and `Parun.LegalitySpec`'s "a banked card counts
  toward the minimum deck size".
- **Issue**: #16912.
