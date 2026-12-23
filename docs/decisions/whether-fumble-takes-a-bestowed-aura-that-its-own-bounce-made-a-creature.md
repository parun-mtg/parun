# Whether Fumble takes a bestowed Aura that its own bounce made a creature

- **Question**: Fumble returns a creature to its owner's hand, then "Gain
  control of all Auras and Equipment that were attached to it, then attach them
  to another creature." A bestowed Boon Satyr was attached to it, and is a
  creature by the second sentence. Is it one of the "Auras that were attached"?
- **Rules**: CR 608.2c, 608.2h, 701.3b, 702.103f; CR of 2026-11-06. Fumble's
  rulings (2018-06-08) do not mention bestow.
- **Decision**: No. What was attached is read as the creature left; whether each
  is an Aura or Equipment is read as the instruction is followed, off the
  permanent still on the battlefield (CR 608.2h). The Satyr keeps its
  controller, and the rest move to one creature.
- **Rejected**: Reading "Auras" as of the attachment. Fumble's controller would
  gain control of a creature its text never offers, and since the ruling wants
  one creature that everything taken can be attached to, and the Satyr can be
  attached to none, every other Aura would be buried.
- **Site**: the `AttachedToBound` filters in `data/cards/fumble.json`, read by
  `Parun.Engine.Resolve.Slots.objectRefObjects`. Proved by the scenario
  `cr-702-103f-fumble-leaves-the-bestowed-aura-that-became-a-creature-and-moves-the-rest`.
- **Issue**: #14596.
