# Which attack triggers The Vast Scrier triggers

- **Question**: The Vast Scrier puts a creature onto the battlefield attacking,
  and "if it has any 'Whenever this creature attacks' triggers, those trigger".
  Which abilities are those, what do they say of the attack, and what else sees
  one?
- **Rules**: CR 506.5, 508.3a, 508.4, 508.4a, 603.1b, 603.4, 702.149a; CR of
  2026-11-06. No ruling.
- **Decision**: Each ability of the creature with a trigger condition that
  names the creature itself attacking and would be met by its being declared
  attacking what it is attacking, "enters or attacks" and "attacks a player"
  among them. "Defending player" is the one it attacks. An ability about the
  creature's company ("attacks alone", battalion, training) is not one, nor is
  one the creature merely fits ("whenever a Warrior attacks"). A creature that
  entered without attacking (CR 508.4a) triggers none. Nothing was declared, so
  the creature never "attacked" (CR 508.4) and no other ability triggers. An
  intervening "if" is checked only as the ability resolves, as Trigger Happy's
  ruling of 2022-10-07 has it for an ability an effect says triggers.
- **Rejected**: The quoted words alone: "attacks a player" and "enters or
  attacks" say the same of the creature attacking. Recording a declaration:
  CR 508.4 denies one, and every "whenever a creature attacks" would see it.
  Triggering with no attack: the abilities ask what it is attacking.
- **Site**: `Parun.Engine.Event.Delayed.forceSelfAttacks`. Proved by the
  `the-vast-scrier-*` scenarios.
- **Issue**: #16910.
