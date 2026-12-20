# Whether a cast permission judges a defined X at the spell's mana value

- **Question**: A CR 601.3 permission naming a mana value (Maralen, Fae
  Ascendant's "a spell with mana value less than or equal to ...", Glarb,
  Calamity's Augur's "spells with mana value 4 or greater") meets a card
  whose text defines its X (Spoils of War). Is it judged at the card's mana
  value, X 0 off the stack, or at the spell's, with the defined X?
- **Rules**: CR 601.3, 202.3e, 107.3b, 107.3c; CR of 2026-11-06. Glarb's
  ruling has the caster choose an X that makes the spell's mana value 4 or
  greater. Maralen's ruling says an exiled card's X is 0 for its mana value,
  beside a second saying a free cast must choose X 0 (CR 107.3b); together
  they describe an announced X, which a defined X is not (CR 107.3c, Spoils
  of War under Omniscience keeps its X).
- **Decision**: At the spell's: every value its defined X can take (one per
  opponent it may choose), any one enough to begin, and CR 601.2e re-asks the
  value cast. Spoils of War exiled by Maralen at X 2 is a mana value 3 spell.
- **Rejected**: The card's mana value with X 0, Maralen's ruling read
  literally: it admits a spell whose mana value on the stack exceeds the
  permission's bound, and splitting permissions by which ruling they carry
  has no rule behind it.
- **Site**: `Parun.Engine.PlayerEffect.castPermissionsFrom` (`proposedViews`),
  proved by the scenario
  `spoils-of-war-exiled-by-maralen-is-judged-at-its-defined-x` and its
  `-control`; a free-cast grant's bound likewise
  (`Parun.Engine.PlayerEffect.freeCastAdmits`), proved by
  `spoils-of-war-under-fires-of-invention-is-judged-at-its-defined-x` and its
  `-control`, and re-asked at the value cast (`Parun.Engine.Cast.grantAdmits`),
  proved by
  `spoils-of-war-under-fires-of-invention-is-re-asked-at-the-chosen-opponent-s-x`
  and its `-control`.
- **Issue**: #13691.
