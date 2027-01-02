# A deworded creature still has its abilities

- **Question**: Muraganda Eldrazi's deworded says "This creature counts as
  having no abilities." Which questions about its abilities does that answer?
- **Rules**: CR 604.3, 113.1a; CR of 2026-11-06. The Eldrazi's ruling of
  2024-11-08 makes deworded a characteristic-defining ability that functions
  everywhere, and has Ruxa, Patient Professor return it from a graveyard.
- **Decision**: Only whether it has any ability at all ("with no abilities").
  It has each of them: it is colorless, its cast trigger triggers, and an
  effect asking for one kind of ability, or one keyword, finds it.
- **Rejected**: Answering no to every such question, so that an effect
  counting creatures with devoid passes it over. "Counts as having no
  abilities" speaks of the whole, and the ability saying so would be one it
  counts as not having.
- **Site**: `Parun.Engine.Count.characteristicsHaveAnyAbility`, and
  `Parun.Engine.Projection.View.printedHasAnyAbility` for a card outside the
  game. Proved by the scenario
  `a-deworded-creature-counts-as-having-no-abilities-in-every-zone`.
- **Issue**: #16863.
