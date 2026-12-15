# Which targets trigger Psychic Battle

- **Question**: Psychic Battle triggers "whenever a player chooses one or more
  targets" and lets the winner "change the target or targets". Which targets
  did a player choose when a spell is copied, or a target changed, and which
  may the winner change?
- **Rules**: CR 115.1, 115.7, 115.7d, 601.2c, 603.2, 707.10, 707.10c,
  707.10d, 707.10e; CR of 2026-11-06. Psychic Battle's rulings (all, some or
  none of the targets may change; their number may not) address no copy and no
  partial change.
- **Decision**: A player chooses a target when their decision makes it a
  target of the object (`BecameTarget.chosen`):
  - A copy whose controller decides its targets (CR 707.10c), changed or
    kept, chose every one: the copy is put onto the stack "with those
    targets", each newly the copy's (CR 115.1).
  - A copy whose effect fixes its targets chose none: a copy that offers no
    new targets (CR 707.10), Precursor Golem's (CR 707.10d) and Beamsplitter
    Mage's (CR 707.10e) are put onto the stack with targets nobody picked.
    Ward still sees them become targets. CR 707.10e's choice among the
    targets a replacement multiplied is a choice.
  - A change of targets (CR 115.7, Transcantation's "choose new targets for
    it") chose only what changed: CR 115.7d leaves a kept target "unchanged",
    already the object's, where a copy's kept target is new to the copy.
  - The winner may change every target of the object, not only the ones just
    chosen: CR 115.7's change takes a spell or ability, and the card's "the
    target or targets" names that object's.
- **Rejected**: Never triggering on a copy, which ignores rule 707.10c's
  decision; triggering on every copy, which reads "becomes the target" for
  "a player chooses"; triggering on a kept target of a change, which no
  `BecameTarget` event records and which CR 115.7d calls unchanged; confining
  the winner to the targets just chosen, which needs a change narrower than
  any CR 115.7 verb.
- **Site**: `Parun.Engine.Resolve.Arms.Objects`'s copy arm and
  `Parun.Engine.Resolve.Common.retargetOne`, proved by the scenarios under
  `data/scenarios/psychic-battle/`:
  `cr-707-10c-603-2-psychic-battle-triggers-on-a-copy-s-kept-targets`,
  `cr-707-10d-603-2-psychic-battle-ignores-precursor-golem-s-copies`,
  `cr-707-10e-603-2-psychic-battle-ignores-frontline-heroism-s-copy-at-its-one-token`,
  `cr-707-10e-603-2-psychic-battle-triggers-on-frontline-heroism-s-copy-at-a-chosen-token`,
  `cr-707-10c-603-2-psychic-battle-triggers-on-a-target-chosen-for-transcantation-s-copy`
  and
  `cr-115-7d-603-2-psychic-battle-s-winner-may-change-a-target-redirect-left-alone`.
- **Issue**: #13144, #13165.
