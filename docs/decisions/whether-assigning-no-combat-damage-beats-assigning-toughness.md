# Whether assigning no combat damage beats assigning toughness

- **Question**: Gauntlets of Light's creature assigns combat damage equal to its
  toughness; Cloak of Confusion's may has it assign none this turn. Neither
  changes a characteristic (CR 613.11). Does the newer win, does none hold
  whichever came first, or does its controller choose?
- **Rules**: CR 510.1a, 613.11; CR of 2026-11-06. No ruling on either card.
  Loot, the Anomaly's, of 2026-08-21, orders toughness over its own marker
  with no choice, but neither is "none".
  Narod, the Beige Flower's, of 2024-11-08 (Mystery Booster 2 playtest): "If
  there are multiple effects that attempt to modify how a creature assigns
  combat damage, that creature's controller chooses which effect applies", its
  example being Narod and Doran, the Siege Tower.
- **Decision**: None holds. CR 613.11's timestamp order applies both, and either
  order gives none: the toughness effect changes which number CR 510.1a reads,
  and the other says no number is assigned.
- **Rejected**: Last timestamp wins, under which a toughness effect arriving after
  the may would restore the damage the player traded away. The controller's
  choice, Narod's ruling, which the engine follows between two measures
  (toughness, mana value): its words reach this pair, so the rejection rests on
  scope alone. It is a playtest card's note, those notes assuming "basic game
  rules would be updated", and neither the CR nor a printed card's ruling gives
  the choice. Under it a player who took the may could force the discard and
  still deal toughness damage; adopting it means a prompt at CR 510.1, not this
  order.
- **Site**: `Parun.Engine.Projection.combatDamageAmountOf` and
  `combatDamageMeasures`, proved by the scenarios
  assigning-no-combat-damage-beats-an-older-toughness-marker and
  assigning-no-combat-damage-beats-a-newer-toughness-marker.
- **Issue**: #5462, #16223.
