# Ravnica: City of Guilds census

The Ravnica: City of Guilds (RAV) cards not yet in the pool. Derived
2026-12-10 from MTGJSON's set list (AllPrintings 5.3.0+20261208) against
`data/cards/` at `origin/main` 547196e6 (census #11827, tracker #11826). The
set list is `data/decks/sets/rav/all.txt`, which the suite reads, so every
card of the set stays in the pool.

RAV has 291 whole card names. The census counted 215 missing.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 73 |
| Name runs #11869, #11870, #11871, #11872, #11873, #11874, #11875 | 140 |
| Capability issues #11867, #11868 | 2 |

No batch 1 of new shapes: radiance, transmute, dredge, convoke, the bounce
lands and "if {C} was spent" each had a pool sibling.

- Trend: the first dry run translated 112, 73 of them missing cards (39
  already in the pool); 2 cards needed a capability.

## Decks

None is committed: decks are optional, so `data/decks/sets/rav/` holds only
the set list, 291 names.

## How it went

Finished 2026-12-10.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 73 | #11877 |
| Batches | 138 | #11918 (19), #11911 (20), #11896 (19), #11914 (20), #11909 (20), #11905 (20), #11907 (20) |
| Behind a capability | 4, plus 0 from other sets | below |

- Census trend: the first dry run translated 112 (73 of them missing); 2
  needed a capability.
- Capability issues, in merge order: #11868 Leashling (#11892), #11867
  Chorus of the Conclave (#11901), #11917 Bloodbond March (#11921), #11893
  Flickerform (#11924). The last two were filed by batches #11869 and
  #11871, which deferred their cards.
- Fixes: #11920 (#11923), #11926 (#11928), #11927 (#11939).
- Filed along the way: the finish #11940, besides the fixes.
- Audits: 2 of 4 capability PRs (#11892, #11901); 1 found rules defects.
  - #11892: no rules defect; a scenario claim with no observer; fix issue
    #11920.
  - #11901: the optional extra mana offered to a bestowed creature card
    (fix issue #11926); Torgaar's ChooseX bound 0 once the amount is an {X}
    symbol (fix issue #11927); a contested `docs/decisions.md` entry, below.
  - #11921 and #11924 skipped (card data, scenarios, lint-spec rows, no
    engine change); #11923, #11939 and the batches skipped or reviewed
    inline (additive renderer alternatives at most).
- Cost: summed from each PR's `Cost:` line, 269.5M cache-read over 2005
  assistant turns (census 60.3M/508, batches 134.4M/954, capabilities and
  fixes 74.8M/543); the audit subagents' cost is not recorded. Wall clock
  for the run: not recorded.
- Owner review:
  - #11901: a `docs/decisions.md` entry (Chorus of the Conclave's counters
    survive Chorus leaving after the cast); the audit argues CR 604.2 and
    611.3b where the entry cites 611.3a, and the three Scryfall rulings are
    silent.
  - #11892: a wire rename of `ExileCardsFromHand` to `MoveCardsFromHand`,
    gaining a `destination`.
