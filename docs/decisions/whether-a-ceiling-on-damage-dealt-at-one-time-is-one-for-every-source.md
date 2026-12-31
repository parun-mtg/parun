# Whether a ceiling on damage dealt at one time is one for every source

- **Question**: Tornellan Protector: "each time damage is dealt to target
  creature or player, prevent X of that damage, where X is a number from 1 to 3
  chosen at random each time." Two attackers, one with lifelink, damage the
  target at once. Is X drawn once for the damage of both or once for each, and
  if once, who says which of it is prevented, and knowing X?
- **Rules**: CR 510.2, 615.7, 615.10, 615.12, 700.1; CR of 2026-11-06. CR
  615.10's ceilings are static abilities' and name "a source". The card has no
  rulings; those on "if damage would be dealt" (Phantom Wurm, 2022-12-08) count
  damage from several sources at once as one time.
- **Decision**: Once. The text names no source, so everything dealt to the
  target at one time is one event to it, and one X comes off the whole. Where X
  is less than the whole, the player whose damage it is, or the damaged
  creature's controller, divides it as CR 615.7 divides a shield. X is drawn
  before that, and before any CR 616.1 choice. Damage that can't be prevented
  draws nothing.
- **Rejected**: An X for each source, as absorb has (CR 702.64b): "a source" is
  what gives those one each, and
  `docs/decisions/how-many-times-a-preventions-additional-effect-runs.md` reads
  the two wordings apart likewise. Dividing before X is drawn: there would be no
  number to divide.
- **Site**: `Parun.Types.CeilingSpan.AcrossSources` and
  `Parun.Engine.Replacement.drawCeilings`, proved by the scenarios
  `tornellan-protector-draws-one-number-for-two-attackers-and-its-target-divides-it`
  and `tornellan-protector-draws-one-number-though-pariah-adds-to-earthquake`.
- **Issue**: #16620.
