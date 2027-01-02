# What Stet deletes from a name

- **Question**: Stet, Draconic Proofreader deletes "the first letter" of a
  name. Which character is that in "+2 Mace", "1996 World Champion" or
  "\_\_\_\_\_ Goblin", what becomes of a name with several words or an object with
  several names, and when is nothing left?
- **Rules**: CR 201.1, 123.6d, 612.1; CR of 2026-11-06.
- **Decision**: The first character that is neither a space nor punctuation, a
  blank being punctuation: where the comparison in Stet's other ability starts
  reading. "+2 Mace" becomes "2 Mace" and "\_\_\_\_\_ Goblin" "\_\_\_\_\_ oblin". An
  object with several names loses the first letter of each. A name with only
  spaces and punctuation left is no name, and so is one printed as a blank
  (Stet's ruling names \_\_\_\_\_). A player's name is treated alike.
- **Rejected**: The very first character, punctuation included: activating on
  "\"Lifetime\" Pass Holder" would delete a mark that isn't a letter and leave
  Stet matching as before. Skipping a digit as well: "1996 World Champion"
  would lose its W from the middle of the name.
- **Site**: `Parun.Engine.NameWords.deleteInitial`, proved by
  `Parun.StickerSpec`'s name-word cases and the scenarios under
  `data/scenarios/stet/`.
- **Issue**: #16867.
