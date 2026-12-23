# Whether a phased-out creature connives or explores

- **Question**: Raffine's Informant enters, and Reality Ripple phases it out
  with its connive trigger on the stack. Does its controller still draw and
  discard? Jadelight Ranger's explore asks the same.
- **Rules**: CR 702.26b, 702.26d, 701.50b, 701.44c; CR of 2026-11-06.
- **Decision**: No. Nothing happens: nobody draws, discards or reveals, and
  the creature did not connive or explore.
- **Rejected**: Conniving by last known information, as a creature that left
  the battlefield does (CR 701.50b, 701.44c, and Raffine's Informant's ruling of
  2022-04-29), since CR 702.26d treats a phased-out permanent "as though it's
  not on the battlefield". It is treated as though it doesn't exist and can't
  be affected by anything (CR 702.26b), and that same rule 702.26d says phasing
  out isn't a zone change, so there is no departure for last known information
  to be taken from.
- **Site**: `Parun.Engine.Resolve.resolveChosenModes`, whose `Phasing.existing`
  drops a phased-out "it"; proved by the scenarios
  `raffines-informant-phased-out-in-response-connives-nothing` and
  `jadelight-ranger-phased-out-in-response-explores-nothing`.
- **Issue**: #14767.
