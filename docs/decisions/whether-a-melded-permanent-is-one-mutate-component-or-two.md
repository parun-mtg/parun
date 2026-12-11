# Whether a melded permanent is one mutate component or two

- **Question**: A mutating spell merges with a melded permanent. CR 701.42a
  gives the pair's two cards no order, and CR 731.2a needs one topmost
  component.
- **Rules**: CR 731.2a, 701.42a, 713.5c, 731.2, 731.2c; CR of 2026-11-06.
- **Decision**: The melded pair is one component (`OfMeld`), showing the
  combined back face, expanded into its cards only on departure.
- **Rejected**: One component per card: "topmost" gets two heads and no
  tie-break. Refusing the merge: the CR states no exclusion.
- **Site**: `Parun.Types.MergeComponent.OfMeld` and
  `Parun.Engine.Event.Merge.mergeComponents`, proved by the scenario pair "CR
  731.2a/713.5c Cubwarden merges with a melded permanent, over and under"
  (`data/scenarios/mutate/`).
- **Issue**: PR #3456.
