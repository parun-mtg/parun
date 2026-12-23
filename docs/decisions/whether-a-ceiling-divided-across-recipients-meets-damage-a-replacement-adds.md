# Whether a ceiling divided across recipients meets damage a replacement adds

- **Question**: Cover of Winter prevents X of a creature's combat damage in
  all, divided as you choose over its recipients. Charging Tuskodon, Torbran
  or Furnace of Rath, applied first on one event (CR 616.1), raises it past
  what was proposed. Is the division of the damage as proposed or as
  replaced, and may the raised event take more of X than it had?
- **Rules**: CR 101.4, 615.7, 616.1, 616.1e; CR of 2026-11-06. The card's
  rulings make the division the player's and the total X, and say nothing of
  when it is made; Shield of the Avatar's ruling allows doubling before the
  prevention on one event.
- **Decision**: The division is of the damage as proposed, before any CR
  616.1 choice: an asked division (X short of the proposed total) gives each
  event at most its proposed amount, and an unasked one gives each event its
  own amount plus whatever X has beyond the proposed total. A raised event
  meets no more of X than that share, unless another effect leaves some of X
  unspent (`docs/decisions/whether-two-shields-on-one-recipient-are-divided-together.md`),
  and the total never exceeds X. While
  a later event may still draw on that surplus, how much of it a raised
  event takes, down to none, is asked as the row meets it.
- **Rejected**: Dividing the replaced amounts: they depend on CR 616.1 choices
  not yet made, the reason the division is asked before them
  (`docs/decisions/whether-damage-a-replacement-adds-joins-a-division-already-owed.md`).
  Leaving an unasked division to the order the batch settles: the engine
  would choose which recipient a raised event takes X from. Each event its
  proposed amount alone: a lone raised event would leave X unspent while
  its damage gets through, against the ruling's total.
- **Site**: `Parun.Engine.Replacement`'s `reservations`, `claimSurplus` and
  `askAllocation`, with `ceilingLeft` totalling the ceiling over the source's
  recipients; proved by the scenarios
  `cover-of-winter-prevents-x-in-all-though-a-doubling-raises-your-share`,
  `cover-of-winter-shares-x-over-the-damage-as-proposed-before-torbran-adds`
  and `cover-of-winter-divides-the-surplus-as-you-choose-though-torbran-raises-both-recipients`;
  a raised event meets only the surplus earlier events left unclaimed
  beyond the later ones' proposed amounts (`claimSurplus`), proved by
  `cover-of-winter-leaves-a-later-hit-its-own-proposed-share-of-x-though-an-earlier-claims-surplus`;
  a later settle round divides only what earlier rounds left of X
  (`allocationPools`), proved by
  `cover-of-winter-shares-only-what-is-left-of-x-after-an-earlier-round` and
  `cover-of-winter-divides-only-what-is-left-of-x-after-an-earlier-round`.
- **Issue**: #12140, #12141, #12143, #12173.
