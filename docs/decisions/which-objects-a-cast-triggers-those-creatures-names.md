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
  controller, as the trigger resolves, of the permanent targeted as cast.
- **Rejected**: As they stand at resolution: CR 608.2h reads current
  information of a specific object, but which objects are meant is fixed by
  the event the ability triggered on, not by a later change to the spell.
- **Not covered**: Orvar, the All-Form, which reads the targets as they stand.
  Its "if it targets" is an intervening "if" checked again on resolution (CR
  603.4), and its ruling (2021-02-05) has the spell's targets checked again.
- **Site**: `Parun.Engine.Event.Binding.eventBindingsOver`'s SpellCast arm,
  binding `Parun.Engine.Binding.castSpellTargets`, whose comment cites this
  entry. Proved by the scenario
  `storm-windrider-gives-flying-to-the-creatures-the-spell-targeted-as-it-was-cast`.
- **Issue**: #6779.
