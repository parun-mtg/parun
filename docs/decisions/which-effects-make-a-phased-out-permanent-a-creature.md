# Which effects make a phased-out permanent a creature

- **Question**: Time and Tide phases in "all phased-out creatures", so it asks
  the characteristics of permanents treated as though they don't exist (CR
  702.26b). Which continuous effects count: a resolved effect that applied to
  the permanent before it phased out (Mutavault animated, then Reality
  Ripple), another permanent's static ability (Opalescence or Living Plane
  animating it), its own static ability (a Theros god below its devotion, CR
  702.176a's impending), and the rules' own effects on it (CR 702.103b's
  bestow, CR 702.151b's reconfigure)?
- **Rules**: CR 702.26b, 702.26e, 702.26f, 702.26i, 702.103b, 702.103f,
  702.103g, 702.151b, 613.1; CR of 2026-11-06.
- **Decision**: It is projected as if it alone were phased in, through every
  effect but another object's static ability: its own static abilities, the
  rules' effects on it, and the resolved effects already applying to it. A
  phased-out bestowed Aura or attached reconfigure Equipment, still attached
  (CR 702.26i), is not a creature; nor is a god its own ability says isn't
  one. An animated Mutavault or crewed Vehicle is one until its effect ends.
  An enchantment only Opalescence animates is not.
- **Rejected**: Every effect as though it were phased in, Opalescence's
  included: CR 702.26b says a phased-out permanent can't be affected by
  anything else, and 702.26e keeps it out of a resolution's affected set.
  Its printed characteristics alone: 702.26f has effects keep applying while
  it is phased out, and 702.103b's and 702.151b's last until it stops being
  bestowed or attached, which phasing does not do. Only effects from outside
  it, not its own static abilities: 702.26b's "anything else" does not reach
  its own abilities, and a god would phase in as a creature only to stop
  being one at once.
- **Site**: `Parun.Engine.Projection.phasedOutViews`, read by
  `Parun.Engine.Resolve.Arms.Counters.phaseOut`; the scenarios
  `data/scenarios/phasing/time-and-tide-reads-a-phased-out-god-through-its-own-static-ability.json`,
  `data/scenarios/phasing/time-and-tide-phases-in-a-land-a-resolved-effect-animated-but-not-one-a-static-ability-animates.json`,
  `data/scenarios/phasing/time-and-tide-phases-in-a-land-another-objects-resolved-effect-animated.json`,
  `data/scenarios/phasing/time-and-tide-leaves-a-directly-phased-out-bestowed-aura-and-attached-reconfigure-equipment-out.json`
  and
  `data/scenarios/phasing/time-and-tide-leaves-out-a-reconfigure-equipment-that-phased-out-before-its-host.json`.
- **Issue**: #13496.
