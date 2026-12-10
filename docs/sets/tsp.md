# Time Spiral census

The Time Spiral (TSP) cards not yet in the pool, and which wait on a
capability. Derived 2026-12-10 from MTGJSON's set list against `data/cards/`
(#11830). The set list is `data/decks/sets/tsp/all.txt`, which the suite
reads, so every card of the set stays in the pool.

TSP has 286 card names (MTGJSON 5.3.0+20261208, against `origin/main` on
2026-12-10), every printing `layout: normal`; 54 were already in the pool, 232
missing.

| Place | Cards |
| --- | --- |
| Added by the census (#11876) | 52 |
| Batches #11858 to #11866 | 175 |
| Capability issues #11854 to #11857 | 5 |

- Trend: the first dry run translated 71, 52 of them missing cards (19
  already in the pool); 5 cards needed a capability.
- No missing TSP card is keyword-only; the translator was not widened.

## Decks

None is committed: decks are optional, so `data/decks/sets/tsp/` holds only
the set list. The set has no multi-faced card, so every line is a plain card
name. `data/printings.json` lacks the TSP printing (the dump predates it) and
was not regenerated: the set list has no `(SET) NUMBER` suffixes.

## How it went

Finished 2026-12-10, against MTGJSON 5.3.0+20261208: the same 286 cards.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 52 | #11876 |
| Batches | 172 | #11902, #11916, #11906, #11894, #11913, #11904, #11919, #11915, #11937 |
| Behind a capability | 8 | below |

- Census trend: the first dry run translated 52 of the 232 missing; 5 needed
  a capability. The batches filed three more (Clockspinning, Evangelize,
  Truth or Tale), each leaving its batch for an issue. Per-batch card counts
  are not recorded here.
- Capability issues, hardest first, then as filed: #11854 shadow blocking
  waiver, Aether Web and Aetherflame Wall (#11887); #11855 {0} instead of the
  echo cost, Thick-Skinned Goblin (#11895); #11856 a searched card under a
  target player's control, Yavimaya Dryad (#11899); #11857 a choice from a
  hand and a library's top card, Psychotic Episode (#11889). From the
  batches: #11890 a counter kind chosen once, Clockspinning (#11942); #11891
  one target slot for a permanent or an exiled card (#11941); #11898 a target
  chosen by an opponent, Evangelize (#11945); #11935 Truth or Tale's pile
  (#11944).
- Fixes filed along the way: #11930 (#11934), #11931 (#11938), #11932
  (#11936), #11947 (#11948), and flake #11912 (#11949).
- Audits: 5 subagent audits of the capability PRs (#11887, #11895, #11899,
  #11941, #11945; #11889 and #11944 reviewed inline). None found a rules
  defect; their findings became fixes #11930 to #11932 and #11947.
- Cost: not recorded in total; the census was 47.9M cache read, and the
  per-PR figures are on #11829's run record. The finish unit's is on its own
  PR. Wall clock: not recorded.
- Owner review:
  - #11936: a `docs/decisions.md` entry (an echo payment's reading).
