# Whether destroying all of only indestructible permanents can be chosen

- **Question**: Essence Filter's "Destroy all enchantments or all nonwhite
  enchantments" where every nonwhite enchantment is indestructible: is
  "all nonwhite enchantments" an option to choose?
- **Rules**: CR 608.2d, 609.3, 702.12b; CR of 2026-11-06. Essence Filter has no
  ruling on it.
- **Decision**: Yes. An instruction to destroy all of something destroys as many
  as it can, and none is as well carried out as over a board holding none, where
  the option can be chosen.
- **Rejected**: Withholding it, as for a named permanent that can't be
  destroyed. One indestructible nonwhite enchantment would then force the
  spell's controller to destroy the white ones, where a board without it would
  leave the choice.
- **Site**: `Parun.Engine.Resolve.Common.effectIsImpossible`'s `Destroy` arm.
  Proved by the scenario
  `essence-filter-can-choose-nonwhite-with-only-an-indestructible-one-there`.
- **Issue**: #15017.
