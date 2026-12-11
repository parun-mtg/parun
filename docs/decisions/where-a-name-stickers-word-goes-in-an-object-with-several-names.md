# Where a name sticker's word goes in an object with several names

- **Question**: CR 123.6b speaks of one name, but a split card off the stack and
  a creature with Spy Kit have several, which may differ in length.
- **Rules**: CR 123.6b, 123.6c, 612.7, 709.4; It Came from Planet Glurg's ruling
  of 2022-10-07, "it looks at all its names ... it has six words in its name";
  Solaflora's of 2022-10-07 is per position and does not settle this; CR of
  2026-11-06.
- **Decision**: One position, offered up to the longest name's word count, and
  the word goes into every name: after that many words, or at the end of a
  shorter name as CR 123.6c has it.
- **Rejected**: one position per name, since CR 123.6b has the controller choose
  one position and a Spy Kit host's names cannot be asked one by one; capping at
  the shortest name, which refuses positions CR 123.6b allows in a longer one;
  the names as one concatenated list, which CR 123.6b's position in a name does
  not describe. Offering up to the total word count, as CR 123.6b's "any number
  of the other words that are currently in its name" reads under Glurg's ruling,
  was not taken; the cap refuses those positions, which shows only if a name
  later lengthens (CR 123.6c).
- **Site**: `Parun.Engine.Sticker.namePosition` and
  `Parun.Engine.Projection.applyModification`'s `InsertNameWords` arm, proved by
  `Parun.StickerSpec`'s "CR 123.6b/612.7 positions run to the longest name and a
  shorter name takes the word at its end".
- **Issue**: #4901.
