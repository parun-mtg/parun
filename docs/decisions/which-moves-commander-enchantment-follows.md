# Which moves Commander enchantment follows

- **Question**: Taught by Serra "remains attached to the creature as it moves
  between any face-up zones", and can be cast "on a Commander in your command
  zone". Which moves keep it on, whose commander may it be, and is the commander
  enchanted where it is no permanent?
- **Rules**: CR 303.4c, 400.2, 400.7, 400.7b, 611.3a, 701.3d, 702.16c, 704.5m,
  730.2c, 730.5c, 731.3; CR of 2026-11-06. Playtest cards: no rule names the
  ability and no ruling covers it.
- **Decision**: It follows a commander into every public zone, unless it goes
  there face down. Nothing becomes attached or unattached, and the commander
  arrives enchanted. Cast or put onto the battlefield, the Aura admits any
  commander creature on the battlefield but only its controller's own in the
  command zone; once on, it stays whoever's zone that is. It leaves a commander
  that is no creature, one in a hidden zone, and a card that comes home from a
  subgame anywhere but the command zone. "Enchanted creature" is the card in
  every zone it is followed to. A spell's grants are not also made lasting as
  it resolves (CR 400.7b): the Aura goes on making them, and they end with it.
  Protection is a permanent's, so a commander with protection from white loses
  the Aura as it enters the battlefield. Of two commanders one merged permanent
  leaves as, the Aura's controller picks.
- **Rejected**: Following it face down, where the reminder text says "face-up".
  Ending the grant off the battlefield, which the card's "remains attached"
  gives no ground for.
- **Site**: `Parun.Engine.Event.Carry.keepEnchanted`,
  `Parun.Engine.Commander.isFaceUpCommander` and
  `Parun.Engine.Sba.staysOnCommander`, proved by the scenarios under
  `data/scenarios/commander-enchantment/`.
- **Issue**: #16848.
