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
  meets no more of X than that share, and the total never exceeds X.
- **Rejected**: Dividing the replaced amounts: they depend on CR 616.1 choices
  not yet made, the reason the division is asked before them
  (`docs/decisions/whether-damage-a-replacement-adds-joins-a-division-already-owed.md`).
  Leaving an unasked division to the order the batch settles: the engine
  would choose which recipient a raised event takes X from. Each event its
  proposed amount alone: a lone raised event would leave X unspent while
  its damage gets through, against the ruling's total.
- **Site**: `Parun.Engine.Replacement`'s `reservations` and `askAllocation`,
  with `ceilingLeft` totalling the ceiling over the source's recipients;
  proved by the scenarios
  `cover-of-winter-prevents-x-in-all-though-a-doubling-raises-your-share`,
  `cover-of-winter-shares-x-over-the-damage-as-proposed-before-torbran-adds`
  and `cover-of-winter-prevents-no-more-than-x-though-torbran-raises-both-recipients`.
  Two raised events sharing the surplus take it in settle order (#12141).
- **Issue**: #12140.
