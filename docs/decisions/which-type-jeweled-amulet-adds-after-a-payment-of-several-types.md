# Which type Jeweled Amulet adds after a payment of several types

- **Question**: Jeweled Amulet notes "the type of mana spent to pay this
  activation cost" and later adds "one mana of this artifact's last noted
  type". Raised past {1} (Suppression Field), the payment can hold more than
  one type. Which does the second ability add?
- **Rules**: CR 607.2e, 601.2f, 602.2b, 106.1b, 608.2d; CR of 2026-11-06. The
  card's rulings cover only an unactivated first ability (no mana).
- **Decision**: Every type spent is noted, and the second ability adds one
  mana of one of them, its controller choosing as it resolves (CR 608.2d)
  when there are two or more. A payment of {U}{U}{G} lets it add {U} or {G}.
- **Rejected**: Noting nothing, or only one of the types (the first or last
  spent). The text names no order among the mana spent, so picking one would
  be the engine making the player's choice, and noting nothing turns the tax
  into a loss the card does not print. Adding every type spent contradicts
  "one mana".
- **Site**: `Parun.Engine.Production`'s `producedVisiting`, its `ManaProduction.Noted`
  arm given a spread, proved by the scenarios
  `cr-607-2e-jeweled-amulet-taxed-by-suppression-field-adds-one-mana-of-a-type-spent`
  and `cr-607-2e-jeweled-amulet-taxed-by-suppression-field-paid-in-one-type-adds-it-unasked`.
- **Issue**: #13637.
