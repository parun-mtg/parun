# Whose top card Bösium Strip reads in a graveyard Shaman's Trance opens

- **Question**: Shaman's Trance lets its caster cast spells from other
  players' graveyards "as though those cards were in your graveyard", and
  Bösium Strip lets that player cast instants and sorceries "from the top of
  your graveyard". Which of an opponent's cards are on top for Strip?
- **Rules**: CR 404.1, 404.2, 609.4, 400.3; Shaman's Trance's rulings
  of 2004-10-04, neither on point; Strip has none; CR of 2026-11-06.
- **Decision**: The top card of each pile Trance opens. Trance's condition
  moves a card's graveyard, not its place in the pile it lies in (CR 404.2),
  so Bob's top card is on top for Alice and the cards under it are not.
- **Rejected**: Alice's own top card alone, which treats an opened card as in
  her graveyard but nowhere in its pile, though a graveyard is one ordered pile
  (CR 404.2) and the only place the game gives the card is the one it holds;
  and every opened card as on top, which gives a card a position no pile puts
  it in and lets Strip reach any instant in any graveyard, as Trance alone
  does.
- **Site**: the `PermissionPool.TopCard` arm of `inPool` in
  `Parun.Engine.PlayerEffect.castPermissionsFrom`, proved by the scenario pair
  `bosium-strip-beside-shamans-trance-casts-an-opponent-s-top-instant` and
  `bosium-strip-beside-shamans-trance-leaves-an-opponent-s-buried-instant-to-trance`.
- **Issue**: #13447.
