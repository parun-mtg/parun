# Whether a subgame's play permission reaches a merged main-game permanent

- **Question**: In a Shahrazad subgame, The Holodeck lets its controller play
  a permanent card they own from outside the game. A melded or merged
  permanent in the main game is one object of several cards (CR 701.42a,
  731.2), offered to a wish whole. Can the Holodeck play it, or one of its
  cards?
- **Rules**: CR 305.1, 601.2a, 713.8, 730.4, 731.2, 731.3; CR of 2026-11-06.
  No ruling on The Holodeck or Shahrazad covers it.
- **Decision**: Neither. Casting or playing moves one card (CR 601.2a,
  305.1), and the object outside the subgame is several, so nothing stands in
  for it.
- **Rejected**: Playing its topmost card or its combined face. The rest of
  the object would have to stay in the main game while CR 730.4a takes the
  object out of it, and a meld's combined face is no card to cast.
- **Site**: `Parun.Engine.Event.Outside.standInLone`, which The Holodeck's
  offer and Spawnsire of Ulamog's cast both take; `Parun.OutsideTheGameSpec`'s
  Spawnsire case proves it.
- **Issue**: #8449.
