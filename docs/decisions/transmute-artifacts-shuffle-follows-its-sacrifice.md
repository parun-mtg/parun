# Transmute Artifact's shuffle follows its sacrifice

- **Question**: Transmute Artifact's "Sacrifice an artifact. If you do,
  search ... Then shuffle." prints the shuffle as its own sentence. When its
  caster controls no artifact, does the library still shuffle?
- **Rules**: CR 608.2c, 701.23a, 701.24a; no ruling (Scryfall's for Transmute
  Artifact checked); CR of 2026-11-06.
- **Decision**: No. "Then shuffle" closes the search the "if you do" gates
  (CR 608.2c's rules of English), so with nothing sacrificed nothing is
  searched and nothing shuffles.
- **Rejected**: The shuffle as an ungated sentence: it would shuffle a library
  nobody searched, which Cosi's Trickster's "whenever an opponent shuffles"
  could see.
- **Site**: `data/cards/transmute-artifact.json`'s last clause, gated on the
  first. Proved by
  `data/scenarios/transmute-artifact-neither-searches-nor-shuffles-without-an-artifact-to-sacrifice.json`.
- **Issue**: #13823.
