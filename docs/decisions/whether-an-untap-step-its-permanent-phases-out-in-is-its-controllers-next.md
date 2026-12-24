# Whether an untap step its permanent phases out in is its controller's next

- **Question**: Frost Breath's "Those creatures don't untap during their
  controller's next untap step" names a creature with phasing (Breezekeeper),
  which phases out in that step before anything untaps. Is that the step the
  effect names, or does it wait for one the creature is there to untap in?
- **Rules**: CR 502.1, 502.3, 702.26b, 702.26d, 702.26f; CR of 2026-11-06. No
  ruling names phasing. On a creature already untapped as its controller's
  next untap step begins, the rulings on this wording say the effect "won't
  apply at some later time".
- **Decision**: It is that step: its controller controlled the creature as it
  began, phasing being part of the step, and CR 702.26f lets the effect expire
  while the creature is phased out. So Breezekeeper untaps as it next phases in.
  A step a creature is phased out for from beginning to end (Oubliette) is not
  its controller's (CR 702.26b), as Orcish Farmer's duration reads it, and the
  effect waits. One that phases in during the step is there as its controller
  untaps, so that step holds it and is spent.
- **Rejected**: spending the step only on what it holds, which keeps
  Breezekeeper tapped a turn longer than a creature without phasing. Spending
  it only on what was there as the step began, which holds a creature phasing in
  for two steps.
- **Site**: `Parun.Engine.Engine.untapAll`; proved by the scenarios
  `cr-502-3-frost-breath-on-a-creature-that-phases-out-in-its-next-untap-step-is-spent`,
  `cr-502-3-frost-breath-holds-a-creature-that-phases-in-during-its-next-untap-step-once`
  and
  `cr-702-26d-frost-breath-waits-out-a-creature-oubliette-holds-through-its-untap-step`.
- **Issue**: #15573.
