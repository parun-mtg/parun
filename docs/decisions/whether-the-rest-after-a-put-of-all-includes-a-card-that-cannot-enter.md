# Whether "the rest" after a put of "all" includes a card that cannot enter

- **Question**: "Put all land cards revealed this way onto the battlefield and
  the rest into your hand" with Worms of the Earth out: is a revealed land card
  one of the rest, or does it stay in the library?
- **Rules**: CR 101.3, 303.4g, 608.2c; CR of 2026-11-06.
- **Decision**: It is one of the rest, as Glimpse of Tomorrow's ruling
  (Modern Horizons 2 release notes, step 6) has it for an Aura with nothing to
  enchant: "all of your other revealed cards (instants, sorceries, and Auras
  that can't enchant anything)". The put itself divides the cards, so the rest
  are those it left. Text that divides them first keeps the barred card out of
  the rest: one card found ("that card", Descendants' Fury), a choice (Hew the
  Entwood) or piles (Boneyard Parley).
- **Rejected**: Dividing by card type alone, the barred card staying where it
  is, which that ruling contradicts.
- **Site**: the last move, over the whole `revealed` slot, in
  `data/cards/over-the-top.json`, `clear-the-land.json`,
  `branching-timeline.json`, `animists-awakening.json`,
  `your-fate-is-thrice-sealed.json` and `glimpse-of-tomorrow.json`, and
  `nissa-natures-artisan.json`'s, over what did not arrive. Proved by the
  scenarios
  `over-the-top-puts-a-land-worms-of-the-earth-bars-into-the-graveyard-with-the-rest`,
  `clear-the-land-exiles-a-land-worms-of-the-earth-bars-with-the-rest` and
  `glimpse-of-tomorrow-puts-an-aura-with-nothing-to-enchant-on-the-bottom-with-the-rest`.
- **Issue**: #15498.
