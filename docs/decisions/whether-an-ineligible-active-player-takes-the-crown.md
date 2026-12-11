# Whether an ineligible active player takes the crown

- **Question**: The monarch leaves the game and the active player can't
  become the monarch (Jared Carthalion). CR 726.4's first sentence crowns the
  active player with no eligibility gate.
- **Rules**: CR 726.4, 101.2, 727.4; CR of 2026-11-06. Jared Carthalion, True
  Heir, 2020-11-10 ("exactly one monarch from that point forward").
- **Decision**: The "can become the monarch" test covers the active player
  too, so an ineligible one is skipped and the crown goes to the next
  eligible seat in turn order.
- **Rejected**: The literal reading: CR 101.2 stops sentence 1, an active player
  still in the game fails sentence 2's departure condition, and an eligible seat
  fails sentence 3's, so nobody is crowned. That leaves a game with no monarch
  while a player could be one, which sits badly with Jared's ruling, though
  sentence 3 keeps that ruling from being absolute.
- **Site**: `Parun.Engine.Monarch.reassignOnDeparture`, proved by
  `Parun.DepartureSpec`'s "CR 726.4 the crown skips a seat that can't become
  the monarch".
- **Issue**: #178.
