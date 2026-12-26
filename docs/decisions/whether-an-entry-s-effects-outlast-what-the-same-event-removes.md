# Whether an entry's effects outlast what the same event removes

- **Question**: Permanents entering in one event apply their as-enters effects
  one after another, and one can take away what another reads. Thunder-Thrash
  Elder devours Master Biomancer beside Grizzly Bears; a shock land's payment
  drops alice to 12 life beside Lakeside Shack. Ixidron turns bob's Imposing
  Sovereign face down. Do the later entries, and the rest of the same one, see
  the board as the event began, or as it now is?
- **Rules**: CR 603.6d, 608.2h, 614.1, 614.4, 614.12, 614.13, 614.17a, 616.1f,
  708.2a; CR of 2026-11-06. Rulings: Rhythm of the Wild (2019-05-03) keeps
  riot for every nontoken creature entering as it leaves; Lakeside Shack
  (2024-09-20)
  uses the life totals from before a shock land's choice; Ixidron (2006-09-25)
  turns the creatures face down before it enters, so their abilities miss it.
- **Decision**: Four parts.
  - Which effects apply: an effect, or a "can't", of a permanent on the
    battlefield as the event began applies to everything entering in it, though
    an entry of that event has taken the permanent. An as-enters action is part
    of the entry (CR 603.6d), and the effect existed before the event (CR
    614.4). An amount that is the taken permanent's own (Biomancer's power) is
    its last known one (CR 608.2h).
  - A permanent still there but changed is read as it now is: turned face down
    (CR 708.2a) or given another's text box (Deadpool, Trading Card), it has
    only the effects it has now. CR 616.1f's next search takes "only" those
    "that would now be applicable", and Ixidron's ruling treats the change as
    made before the entry. So Ixidron enters untapped where its controller
    applies its own effect before Imposing Sovereign's, and tapped the other way
    round. An entry that then takes a permanent turned face down brings back
    no effect: it had none left.
  - Life: an entry's condition reads life totals, and the life lost or gained
    this turn, as the event began.
  - Everything else is read as each entry applies: a condition or an amount
    counting permanents (Blackcleave Cliffs once Dryad Arbor is devoured),
    counters (Biomancer stripped by Sin, Unending Cataclysm) or what happened
    this turn, and an amount reading life. The order still decides those, by
    `which-seats-simultaneous-as-enters-effects-apply-first.md`.
- **Rejected**:
  - Collecting rows only off the live board, on CR 616.1f's "would now be
    applicable" and CR 614.1's "aren't locked in ahead of time". Rhythm of the
    Wild's ruling contradicts it, and nothing sets that card apart.
  - Keeping the effect only for the creature whose own choice took the
    permanent: the same ruling covers any creature entering then.
  - Reading every condition as the event began: the shock land ruling speaks
    only of life totals.
  - Keeping a changed permanent's effects as the event began: Rhythm of the
    Wild's ruling is about one that leaves, and Ixidron's goes the other way.
- **Site**: `Parun.Engine.Projection.replacementsEntering`,
  `Parun.Engine.Game.withEntryDeparted` and `lifeAsEntryBegan`, and
  `Parun.Engine.Replacement.entryAmount`, proved by the `cr-614-4-*`,
  `cr-614-12-rescuer-sphinx-*`, `cr-614-12-lakeside-shack-*`,
  `cr-614-12-mounted-dreadknight-*`, `cr-616-1e-imposing-sovereign-*` and
  `cr-616-1f-ixidron-*` scenarios in
  `data/scenarios/entry-replacement`.
- **Issue**: #14938, #14939, #16177.
