# Whether conjuring into a library is a library move for a mana ability

- **Question**: CR 605.1a disqualifies a mana ability whose effect moves a
  card to or from a library. A conjured card comes from no zone.
- **Rules**: CR 605.1a; no rule names conjure; CR of 2026-11-06.
- **Decision**: The destination decides: conjuring into a library is a
  library move, conjuring anywhere else is not.
- **Rejected**: Nothing moves, since the card was in no zone. It loses
  because a library still gains a card, which is what the clause keeps out
  of mana abilities.
- **Site**: `Parun.Engine.ManaAbility.movesLibraryCard`'s `Effect.Conjure` arm,
  proved by the scenario "CR 605.1a conjuring into a library keeps an ability
  that adds mana off the mana path" on Synthetic Seeded Grove: no printing
  conjures inside an ability that could add mana.
- **Issue**: none.
