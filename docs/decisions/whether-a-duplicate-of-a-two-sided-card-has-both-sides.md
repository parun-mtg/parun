# Whether a duplicate of a two-sided card has both sides

- **Question**: Alchemy's "conjure a duplicate of that card" makes a card with
  the named object's copiable values. If that object is a split card or a
  double-faced one with its front face up, is the duplicate an ordinary card
  with both halves or faces, or a card frozen at the one set of values shown?
- **Rules**: CR 707.2, 707.8a, 709.3c, 712.6, 712.8b; no rule or ruling says
  what a duplicate is. The nearest ruling is Toralf's Disciple's (2024-11-08),
  about cards conjured by name: "Treat conjured cards just as you would treat
  regular cards"; CR of 2026-11-06.
- **Decision**: Both sides. Where the copiable values are the ones the
  conjured card has of itself, the duplicate is that card and nothing is
  stamped over it. Any other original (a copy, a merge, a permanent with its
  back face up or cast prototyped) still stamps the values it shows, one set. For the back face that is
  provisional: which face it should show is #15369.
- **Rejected**: Always stamping, which made Fire // Ice one spell costing
  both halves together and left Thraben Gargoyle no face to transform into; CR
  709.3c and 707.8a give even a copy both sides.
- **Site**: `Parun.Engine.Event.Mint.markDuplicate`, proved by the scenarios
  `data/scenarios/conjure/cr-709-3-a-duplicate-of-fire-ice-is-cast-as-ice.json`,
  `cr-712-9-a-duplicate-of-kazandu-mammoth-is-played-as-kazandu-valley` and
  `cr-701-27a-a-duplicate-of-thraben-gargoyle-transforms`.
- **Issue**: #14886.
