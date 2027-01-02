# Whether a mana ability is the first ability The Cosplayzer copies

- **Question**: The Cosplayzer's copy has "The first time each turn an ability
  of this creature is activated or triggered, copy it". Does a mana ability, of
  which nothing can be copied, use that first time up?
- **Rules**: CR 602.2b, 603.2, 605.3b, 605.4a, 707.10; CR of 2026-11-06.
- **Decision**: No. Only an ability that goes on the stack counts, so the first
  such ability of the turn is copied however many mana abilities came before.
- **Rejected**: Any ability at all. A mana ability is activated or triggers like
  another, so the words allow it, but the sentence is about an ability to copy,
  and CR 707.10 puts a copy on the stack, where a mana ability never is.
- **Site**: `Parun.Engine.Event.Match.usedMoment`, proved by
  `data/scenarios/the-cosplayzer-does-not-count-a-mana-ability-as-the-first-ability.json`.
- **Issue**: #16851.
