# A special action that spends its own card is reversed

- **Question**: A player foretells or suspends a card, or turns a permanent
  face up or unlocks a door of it, and a mana ability activated to pay for that
  takes the card itself: Cadaverous Bloom exiles the Augury Raven being
  foretold, Ashnod's Altar sacrifices the face-down Zoetic Cavern. Does the
  payment stand, with the rest of the action ignored, or is it all undone?
- **Rules**: CR 116.2b, 116.2f, 116.2h, 116.2m, 400.7, 605.3a, 702.37e,
  702.62a, 702.143a, 734.1; CR of 2026-11-06. No ruling.
- **Decision**: It is undone. The action is paying and then acting on that
  object, which is gone (CR 400.7), so its player "can't legally complete it"
  and CR 734.1 reverses it whole, the mana abilities being the payer's to keep
  or reverse. So it is offered only where the cost can be paid without the
  object.
- **Rejected**: Ignoring the impossible part (CR 101.3) and keeping the payment.
  That rule is about an instruction being followed, and CR 734.1 speaks to an
  action a player takes and can't finish. Plot needs no reading: CR 702.170a
  exiles the card before its cost is paid.
- **Site**: `Parun.Engine.Cost.actedOn`, read by `actionClaimsOf` and
  `payAction`. Proved by the scenarios
  cr-116-2h-augury-raven-can-t-be-exiled-for-its-own-foretell-s-mana,
  cr-116-2f-search-for-tomorrow-can-t-be-exiled-for-its-own-suspend-s-mana,
  cr-702-37e-zoetic-cavern-can-t-be-sacrificed-for-its-own-morph-cost, each
  one's control, and
  cr-116-2m-a-room-can-t-be-sacrificed-for-its-own-unlock-cost.
- **Issue**: #14946.
