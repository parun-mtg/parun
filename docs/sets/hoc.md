# The Hobbit Eternal census

The Hobbit Eternal (HOC) cards not yet in the pool. Derived 2026-12-07 from
MTGJSON's set list (AllPrintings in `_scratch/`) against `origin/main` at
4b1c87ba (issue #8355). HOC is the eternal companion of The Hobbit (HOB,
`docs/sets/hob.md`). The set list `data/decks/sets/hoc/all.txt` is committed by
the finish unit, since `DecksSpec` fails while any name is missing.

HOC has 117 card names, all single-faced; 29 were in the pool, 88 missing.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 12 |
| Rejected by `parun translate`, not yet triaged | 76 |

- Trend: the first dry run translated 12 of the 88 missing.
- Each rejected card's stopping node is the first line naming it in
  `parun translate _scratch/mtgish/data/mtgish.lines.json
  _scratch/candidates.json --set HOC --out DIR`; sorting them into batch and
  capability issues is the next unit.
- Scenarios added: Hithlain Knots, Dáin of the Ancient Halls, and Aragorn, the
  Uniter's white and red triggers. Its blue (scry 2) and green (+4/+4) triggers
  have no scenario yet.
