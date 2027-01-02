# Which sets a card naming a product means

- **Question**: Keeper of the Secret Lair reads "Secret Lair spells", a product
  line sold over several set codes, and War of the Spark "card from War of the
  Spark", a set that also has a promo set. Which printings are these?
- **Rules**: CR 109.3 (CR of 2026-11-06): a printing is no characteristic, and
  no rule or ruling says which expansion symbol or code either card means.
- **Decision**: A product line is every set whose name in MTGJSON begins with
  its name: `PSSC`, `SLC`, `SLD`, `SLP` and `SLU` for Secret Lair. A set is that
  set's own code, `WAR`, as `MOM` is for Across the Multiverse.
- **Rejected**: `SLD` alone: the others are sold under the same name. `PWAR`
  beside `WAR`: a promo is a set of its own everywhere else a card asks.
- **Site**: The lists are card data, `data/cards/keeper-of-the-secret-lair.json`
  and `data/cards/war-of-the-spark.json`, so a new Secret Lair set is added
  there. Proved by the scenarios named `keeper-of-the-secret-lair-*` and
  `war-of-the-spark-puts-*`.
- **Issue**: #16828.
