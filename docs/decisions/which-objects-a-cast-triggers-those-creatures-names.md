# Which objects a cast trigger's "those creatures" names

- **Question**: Storm, Windrider gives flying to "those creatures" a spell you
  cast targets. If the spell's targets change before the trigger resolves
  (Speedball, New Warrior's "choose new targets for that spell"), does it
  read the targets as cast or as they stand at resolution?
- **Rules**: CR 115.1, 115.7, 601.2c, 603.2, 608.2h (CR of 2026-11-06); the
  card has no rulings.
- **Decision**: As cast. "Those creatures" refers back to the trigger event,
  so the trigger records the spell's object targets when it triggers. Zevlor,
  Elturel Exile's "each other opponent" reads the same record, its player
  targets included: other than the opponent targeted as cast, or than the
  controller, as the trigger resolves, of the permanent targeted as cast. So
  does the "each other" of Zada, Hedron Grinder, Mirrorwing Dragon, Precursor
  Golem and Glimmervoid Basin: other than the target as cast, so a creature the
  spell was redirected to still gets a copy.
- **Rejected**: As they stand at resolution: CR 608.2h reads current
  information of a specific object, but which objects are meant is fixed by
  the event the ability triggered on, not by a later change to the spell.
- **Not covered**: Radiate and Radiant Performer, which watch no cast: their
  "other" is other than the target the spell has as they resolve. A cast
  trigger's X, read as the trigger resolves (CR 608.2h; Geometer's Arthropod's
  ruling, 2026-03-20; `Parun.Engine.Stack.rereadCastX`). Orvar, the All-Form, which reads the targets as they stand.
  Its "if it targets" is an intervening "if" checked again on resolution (CR
  603.4), and its ruling (2021-02-05) has the spell's targets checked again.
- **Site**: `Parun.Engine.Event.Binding.eventBindingsOver`'s SpellCast arm,
  binding `Parun.Engine.Binding.castSpellTargets`, whose comment cites this
  entry. Proved by the scenario
  `storm-windrider-gives-flying-to-the-creatures-the-spell-targeted-as-it-was-cast`.
  `Parun.Engine.Resolve.Common.copyForEachTargets` reads it too, proved by
  `cr-707-10d-zada-copies-a-redirected-growth-for-the-creature-it-moved-to`,
  `cr-707-10d-precursor-golem-copies-a-redirected-growth-for-the-golem-it-moved-to`
  and `glimmervoid-basin-copies-a-redirected-shock-for-the-player-it-moved-to`.
- **Issue**: #6779, #15605.
