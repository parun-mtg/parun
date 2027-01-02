# Which mana cost its player life

- **Question**: Yawgmoth's Day Planner lets only "mana produced by abilities
  that caused you to lose life" pay for a spell cast from the graveyard. Does a
  land that deals damage after adding its mana count, and what of a loss that
  doesn't happen?
- **Rules**: CR 106.3, 119.3, 119.4, 120.3a, 605.3b. The card has no rulings;
  its reminder text says damage causes loss of life.
- **Decision**: An ability is one from its activation cost to its last
  instruction, so all its mana counts if the player who got the mana lost life to
  it at any point: Ancient Tomb's two, added before its damage. Life gained as
  well changes nothing. Damage prevented, and a payment of 0, are no loss. A
  spell's or triggered ability's mana counts by its own resolution, and a
  triggered mana ability's apart from the ability that set it off. The limit
  covers the spell's whole cost, additional costs included.
- **Rejected**: Only mana added after the loss, which would read the order of
  two sentences of one ability; and mana of a land whose separate trigger dealt
  the damage (City of Brass), whose mana ability cost nothing.
- **Site**: `Parun.Engine.Mana.producing`, proved by the
  `yawgmoths-day-planner-*` scenarios.
- **Issue**: #16864.
