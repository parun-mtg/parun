# Whether a bestowed permanent that is no Aura as it comes off its host stays bestowed

- **Question**: Song of the Dryads makes a bestowed Boon Satyr a Forest, which
  becomes unattached (CR 704.5p). CR 702.103f ends the bestowed state of "a
  bestowed Aura" that becomes unattached, and the Forest is no Aura. When
  Austere Command destroys the Song and then each creature with mana value 3 or
  less, is the Satyr a creature by the second instruction?
- **Rules**: CR 702.103b, 702.103f, 704.5p, 701.3d, 608.2c; CR of 2026-11-06. No
  ruling on a bestow card or on Song of the Dryads says.
- **Decision**: Yes. A bestowed permanent ceases to be bestowed as it becomes
  unattached, whatever it is by then. CR 702.103b calls what the spell becomes
  "a bestowed Aura", which names the permanent and not its current subtypes, and
  the reminder text has it "a creature again if it's not attached".
- **Rejected**: Reading "Aura" as the subtype at that moment. The Satyr would be
  an unattached Aura once the Song left, until a state-based check, and
  CR 702.103f gives no rule for one that did not become unattached as an Aura.
- **Site**: `Parun.Engine.Event.Caused.detachIn`. Proved by the scenario
  `cr-702-103f-a-bestowed-satyr-made-a-forest-is-a-creature-once-the-song-is-gone`.
- **Issue**: #14940.
