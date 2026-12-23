# Whether a creature must block an illegal target

- **Question**: Feral Contest puts a +1/+1 counter on one target creature and
  has another block it this turn if able. If only the first target is illegal as
  the spell resolves (Gods Willing gave it protection from green), must the
  second still block it? Hunt Down, Monstrous Step and Rimehorn Aurochs ask the
  same.
- **Rules**: CR 608.2b, 509.1c, 613.11; CR of 2026-11-06.
- **Decision**: No. The requirement is about both creatures, so it isn't
  created unless both are legal targets.
- **Rejected**: Requiring the block, as Feral Contest's own ruling (2010-03-01)
  says: "it'll have to block the first targeted creature that turn if able".
  CR 608.2b keeps an effect on the game's rules from applying to an illegal
  target, and stops any part of an effect that needs information about one. The
  later ruling on Lineprancers (2022-10-07), whose ability has the same
  wording, agrees: "If either target of the activated ability is illegal as the
  ability tries to resolve, it will have no effect."
- **Site**: `Parun.Engine.Resolve.Arms.Objects.requireBlock`, proved by the
  scenario
  `feral-contest-leaves-its-blocker-free-once-the-creature-to-block-is-an-illegal-target`.
- **Issue**: #14767.
