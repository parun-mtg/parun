# Whether "each creature and each planeswalker" reaches a permanent twice

- **Question**: Magmaquake deals X damage "to each creature without flying
  and each planeswalker". A creature planeswalker without flying is in both
  sets: is it dealt X, or 2X as Char's caster is dealt both amounts?
- **Rules**: CR 120.1, 120.3c, 120.3e, 120.4, 608.2f; CR of 2026-11-06.
- **Decision**: X. One damage instruction over a union of descriptions
  ("each Y and each Z") deals its amount once to each object matching either
  or both; two instructions ("Deal X to each Y. Deal X to each Z.") deal it
  twice. This governs any card dealing one amount to a union of descriptions,
  such as Sarkhan's Unsealing, Storm's Wrath and Star of Extinction, and one
  counter put "on each of" two targets that are one permanent (Omo, Queen of
  Vesuva aimed twice at Dryad Arbor, CR 115.3): one counter. No ruling
  forces it; the counting rulings read a union the same way: Asari Captain ("A
  creature that is both a Samurai and a Warrior is only counted once"), Aysen
  Crusader ("A permanent with both creature types is counted only once"),
  Chaotic Backlash and Kithkin Zealot ("Each permanent is counted only once"),
  Royal Decree (once per permanent "even if that permanent meets multiple
  criteria").
- **Rejected**: 2X, one amount per description summed per recipient: Char
  names its recipients by two different amounts, where one amount over a
  union names each member once. War Report's "Each artifact creature on the
  battlefield is counted twice" is the contrast: there two counts are added.
- **Site**: `data/cards/magmaquake.json`, one damage part over an `Or`
  filter. The scenario
  `magmaquake-deals-a-creature-planeswalker-without-flying-x-once` proves it
  on a Chandra Nalaar that Liquimetal Coating and March of the Machines
  animate, and `dragonback-assault-deals-a-creature-planeswalker-three-once`
  the unqualified wording on the same board. `Parun.EffectLintSpec`'s "no card
  deals one amount to two card types as two parts" keeps the pool to it.
  For counters, `data/cards/omo-queen-of-vesuva.json`'s `AllOf`, proved by the
  scenario
  `omo-queen-of-vesuva-attacking-gives-a-land-creature-every-land-type-and-no-creature-type`.
- **Issue**: none.
