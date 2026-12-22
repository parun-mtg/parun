# What a gift does after a text change swaps its creature type

- **Question**: "Gift a tapped Fish" prints a creature type a text change reaches.
  CR 702.174f and 702.174i define Fish and Octopus; no rule defines "Gift a tapped
  Elf". What does it do?
- **Rules**: CR 612.2a, 702.174a, 702.174b, 702.174f, 702.174i; CR of 2026-11-06.
- **Decision**: The defined effect with the word swapped: a tapped 1/1 blue Elf. CR
  612.2a treats a word that names a token as its type and name.
- **Rejected**: No effect, since CR 702.174b defines the effect by the [something]
  listed and nothing defines this one: it makes a legal text change disarm the
  keyword.
- **Site**: `Parun.Engine.WordSwap.rewriteKeyword`'s `keywordSubtype` visitor, proved by
  `Parun.CounterspellSpec`'s "CR 612.2a an Evolution swapping Fish for Elf on a
  promised Into the Flood Maw gives bob a tapped 1/1 blue Elf Token".
- **Issue**: #5457.
