# Which bonuses The Kami Knight shares

- **Question**: "Other creatures you control gain all bonuses conferred by
  equipment attached to this creature." What is a bonus, who is asked an
  Equipment's "as long as equipped creature is", and when does the other
  creature get it?
- **Rules**: No rule defines a bonus, and the card has no rulings. CR 301.5f and
  303.4m say what "equipped creature" is; CR 611.3a, 613.6, 613.7a. CR of
  2026-11-06.
- **Decision**: Whatever a static ability of the Equipment does to the equipped
  creature: power and toughness, keywords, abilities, types, and what it can't
  do, a drawback included. The other creatures get it exactly while the Knight
  does, so an "as long as" asks the Knight, and each part applies in its own
  layer at the Equipment's timestamp. Nothing else becomes equipped: a trigger,
  a replacement or a cost that watches the equipped creature watches the Knight
  alone. A Knight without its abilities shares nothing, in any layer.
- **Rejected**: Only what helps: whether a change is good is no rules question.
  Asking each creature the Equipment's condition: that is a bonus the Knight was
  not given. One effect of the Knight's own, at the Knight's timestamp: it would
  have to sit in every layer at once.
- **Site**: `Parun.Engine.Projection.sharingBonuses`. Proved by the scenarios
  the-kami-knight-shares-*.
- **Issue**: #16920.
