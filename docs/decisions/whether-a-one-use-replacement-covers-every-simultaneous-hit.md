# Whether a one-use replacement covers every simultaneous hit

- **Question**: Kill-Suit Cultist destroys a creature "the next time damage
  would be dealt to" it, and two blockers damage it at once. Is all of that
  damage replaced, or one blocker's? Likewise Goblin Psychopath, Reflect
  Damage and Opal-Eye, whose one source damages several recipients at once.
- **Rules**: CR 510.2, 608.2f, 614.3, 614.9, 616.1; no ruling on these cards;
  CR of 2026-11-06.
- **Decision**: All of it. Simultaneous damage is one "next time", so the row
  is spent as the simultaneous action ends, and an effect run instead of the
  damage (the Cultist's destruction) runs once.
- **Rejected**: One hit's, chosen by the affected player. CR 616.1 chooses
  between effects and divides none. Glarecaster's and Mirrorwood Treefolk's
  rulings (2004-10-04) read the same words as every hit, and
  [a one-use doubling](whether-a-one-use-doubling-covers-every-event-of-its-instance.md)
  is read the same way.
- **Site**: `Parun.Engine.Event.Core`'s `DamageRewrite.Redirect` and
  `DamageRewrite.RunEffects` arms, through `Parun.Engine.Replacement.holdUse`
  and `joinInsteads`,
  proved by the scenarios "kill-suit-cultist-replaces-both-blockers-damage-at-once",
  "kill-suit-cultist-destroys-once-for-two-simultaneous-hits",
  "goblin-psychopath-after-a-lost-flip-sends-its-damage-to-both-blockers-to-you",
  "reflect-damage-sends-all-of-an-earthquakes-damage-to-its-controller" and
  "opal-eye-redirects-all-of-an-earthquakes-damage-to-itself".
- **Issue**: #14534, #14765.
