# Whether a combat damage measure chosen face down stands once turned up

- **Question**: Narod, the Beige Flower and Doran, the Siege Tower are both on
  the battlefield, and a creature Illusionary Mask cast face down is about to
  assign combat damage. Its controller chooses its mana value or its toughness
  (Narod's ruling). If it turns face up to assign, do they choose again?
- **Rules**: CR 510.1a, 614.1a, 708.2a; CR of 2026-11-06. Narod's ruling of
  2024-11-08: "each time a creature would deal combat damage, that creature's
  controller chooses". No ruling on the pair.
- **Decision**: The choice comes first and stands. Whether the creature would
  assign combat damage, which is what the Mask replaces, depends on it: a
  face-down 2/2's mana value is 0. The ruling gives one choice each time.
- **Rejected**: Choosing again face up, a second choice for one assignment.
  Turning it up wherever some choice would assign damage, which turns up a
  creature whose controller chose 0.
- **Site**: `Parun.Engine.Damage.gatherCombatDamage`'s `assignOne`, proved by
  the scenarios
  cr-510-1a-a-masked-craw-wurm-assigning-its-mana-value-of-0-assigns-nothing and
  cr-510-1a-a-masked-craw-wurm-assigning-its-toughness-turns-face-up-and-deals-four.
- **Issue**: #16223.
