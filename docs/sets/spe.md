# Marvel's Spider-Man Eternal census

The Marvel's Spider-Man Eternal (SPE) cards, derived 2026-12-24 from
AllPrintings 5.3.0+20261223: 26 distinct names, no meld cards. SPE is a
companion of SPM (`docs/sets/spm.md`). The set list is
`data/decks/sets/spe/all.txt`.

| Place | Cards |
| --- | --- |
| Already in the pool | 4 |
| Added by the census PR (`parun read`) | 10 |
| Batch: #15722 | 12 |
| Behind a capability | 0 |
| Behind an open issue elsewhere | 0 |

- Trend: the first dry run read 10 of the 22 missing; 0 need a capability.
- The batch's verdicts came from reading sibling cards; none of the 12 had been
  written at the census.

## How it went

Finished 2026-12-24.

| Route | Cards | PRs |
| --- | --- | --- |
| Read (census) | 10 | #15723 |
| Batches | 12 | #15737 |
| Behind a capability | 0, plus 0 from other sets | none |

- Census trend: the first dry run read 10 of the 22 missing; 0 needed a
  capability. The batch overturned no verdict.
- Capability issues: none.
- Filed along the way: none.
- Audits: no subagent audit. The census PR was skipped (no change outside
  `data/`) and the batch PR reviewed inline (eleven of its twelve cards' data,
  all but Lyla's, read against text and rulings); no rules defect found.
- Cost: 59 turns, 6.6M cache read, 0.29M cache write, 69k output over the 2
  unit PRs, each of which recorded one, 65 session-minutes in all. The finish
  unit's is on its own PR. Wall clock ~2h, from the tracker's opening to the
  last unit's merge (#15737), then the finish.
- Owner review: nothing.
