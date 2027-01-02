# Which damage a biting creature deals, and when it is lethal

- **Question**: The Zonian Brawler triggers "whenever a fighting or biting
  creature you control deals lethal damage to a creature", and says biting "is
  when a creature deals damage equal to its power to another creature". Which
  damage is a bite, and when is it lethal?
- **Rules**: CR 120.4a, 120.6, 120.10, 603.2c, 701.14a, 701.14d; CR of
  2026-11-06.
- **Decision**: A bite is damage an instruction has a creature deal to another
  creature in an amount it says is that creature's power (Rabid Bite). Each
  damage event is judged by itself: lethal if it is at least what the creature
  had left to take, with the damage already marked and the source's deathtouch
  counted. It triggers whether or not the creature then dies, once for each
  creature that deals it and each dealt it.
- **Rejected**: Any damage that happens to equal the dealer's power, which
  would make a 1/1's "deals 1 damage" a bite. Combat damage, which the
  reminder text would take in and no player calls a bite. Twice its power, its
  power plus a number or its power divided, which aren't its power. Summing the
  damage of several biters, as CR 120.10 does for excess damage: it is stated of
  the creature dealt the damage, and this of the one that deals it.
- **Site**: `Parun.Engine.Resolve.Arms.Damage.bites` and `lethalOn` in
  `Parun.Engine.Damage.processDamage`, proved by the scenarios under
  `data/scenarios/the-zonian-brawler/`.
- **Issue**: #16926.
