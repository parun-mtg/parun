# What an action with no cost costing more asks

- **Question**: The Pleasant Taxer may have "searching libraries" or "drawing a
  card beyond the first each turn" cost players {1} more. Neither has a cost.
  What does a player told to do one pay, when, and what if they don't?
- **Rules**: CR 118.1, 118.3, 118.12, 121.2, 121.6, 608.2g, 614.10, 614.11,
  701.23h; CR of 2026-11-06. The card has no rulings.
- **Decision**: The player acting, you included, may pay {1} as the action would
  begin, mana abilities included, and is asked whenever they can. Unpaid, the
  action doesn't happen and the rest of the effect goes on.
  - **Searching**: once for each library an instruction has a player search.
    Unpaid, nothing is found and no library was searched; a shuffle the
    instruction prints still happens. An instruction continuing a search (CR
    701.23h) begins none and is free.
  - **Drawing**: a replacement of the draw with the payment inside, one card at
    a time. Paid, it is the same draw, still open to other replacements. A
    player's first card drawn each turn is free, whoever's turn it is; a draw
    that didn't happen leaves the next one the first.
  - **A draw that is a cost**: the cost can't be paid unless the {1} is. For
    the payer's own draws it joins the cost (Psychic Vortex); another player who
    would draw is asked for theirs, and if they decline the cost is unpaid
    (Decoy Gambit).
  - Two Taxers add up.
- **Rejected**: Nothing is asked, an action without a cost having none to raise:
  two of the five choices would do nothing. The {1} is owed and the action
  happens anyway: no cost works so (CR 118.3). A player who can't pay can't be
  told to search or draw, as under "can't": the card forbids nothing.
- **Site**: `Parun.Engine.Resolve.Arms.Damage.search`, `DrawRewrite.UnlessPays`
  in `Parun.Engine.Event.Core` and `withDrawPrices` in `Parun.Engine.Cost`,
  proved by `data/scenarios/pleasant-taxer/`.
- **Issue**: #16917.
