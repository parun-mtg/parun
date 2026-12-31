# Whether a duplicate of a two-sided card has both sides

- **Question**: Alchemy's "conjure a duplicate of that card" makes a card with
  the named object's copiable values. If that object is a split card or a
  double-faced one, is the duplicate an ordinary card with both halves or
  faces, or a card frozen at the one set of values shown? If its back face is
  up, which face does the duplicate show?
- **Rules**: CR 707.2, 707.8, 707.8a, 709.3c, 712.6, 712.6a, 712.8b, 721.4; no rule or ruling says
  what a duplicate is. The nearest ruling is Toralf's Disciple's (2024-11-08),
  about cards conjured by name: "Treat conjured cards just as you would treat
  regular cards"; CR of 2026-11-06.
- **Decision**: Both sides. Where the copiable values are the ones the
  conjured card has of itself, on either face or as the half a spell was cast
  as, the duplicate is that card and nothing is stamped over it. So a duplicate
  of the card of an Omen spell is a Dragon on the battlefield (CR 721.4). So a duplicate of a permanent with its back face
  up shows its front face, as CR 712.6a has a double-faced card do off the
  battlefield and the stack, and can be cast and transformed. Any other original
  (a Clone, a merge, a permanent cast prototyped) still stamps the values it
  shows, one set.
- **Rejected**: Always stamping, which made Fire // Ice one spell costing
  both halves together and left Thraben Gargoyle no face to transform into; CR
  709.3c and 707.8a give even a copy both sides. Stamping the back face that is
  up, on CR 707.8, which made a duplicate of Stonewing Antagonizer a card with
  no mana cost and no other face.
- **Site**: `Parun.Engine.Event.Mint.markDuplicate`, proved by the scenarios
  `data/scenarios/conjure/cr-709-3-a-duplicate-of-fire-ice-is-cast-as-ice.json`,
  `data/scenarios/dragonsoul-prodigy-duplicates-the-first-omen-spell-as-its-dragon-until-the-end-step.json`,
  `cr-712-9-a-duplicate-of-kazandu-mammoth-is-played-as-kazandu-valley`,
  `cr-701-27a-a-duplicate-of-thraben-gargoyle-transforms`,
  `cr-712-6a-a-duplicate-of-a-transformed-thraben-gargoyle-shows-its-front-face` and
  `cr-712-6a-a-duplicate-of-a-thraben-gargoyle-that-died-transformed-shows-its-front-face`.
- **Issue**: #14886, #15369.
