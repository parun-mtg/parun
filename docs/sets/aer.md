# Aether Revolt census

The Aether Revolt (AER) cards not yet in the pool, and which wait on a
capability. Derived 2026-12-02 from MTGJSON's set list (AllPrintings dated
2026-12-01) against `data/cards/` at 421657cbe (census #10744, tracker
#10743). The set list is `data/decks/sets/aer/all.txt`, which the suite
reads, so every card of the set stays in the pool.

AER has 194 whole card names from 197 printings, all `normal`: Alley
Strangler, Dawnfeather Eagle and Wrangle each have a second, starter-deck
printing. None is multi-faced. The census counted 158 missing.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 36 |
| Batches #10746 through #10752 | 121 |
| Capability issue #10745 | 1 (1 issue) |

- Trend: the first dry run translated 36 of the 158 missing; 1 card (1
  issue) needed a capability: #10745 Heart of Kiran.
- Batch 1 (#10746, 10 cards) held every card of the one shape no pool card
  wrote: a resolution-time energy payment ("you may pay {E}{E}. If you do",
  and Greenbelt Rampager's "pay {E}{E}. If you can't"). The six name runs
  (#10747 through #10752, three of 19 and three of 18) did not use it, so
  none was blocked.
- Revolt, energy costs and gains, improvise, crew, and the Servo and Thopter
  tokens were not batch-1 shapes: the pool already wrote each. No missing
  card was keyword-only, and the translator was not widened.

## Decks

None is committed: decks are optional, so `data/decks/sets/aer/` holds only
the set list, 194 names.

## How it went

Finished 2026-12-03.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 36 | #10753 |
| Batches | 121 | #10759 (10), #10754 (19), #10765 (19), #10776 (19), #10774 (18), #10775 (18), #10777 (18) |
| Behind a capability | 1 | below |

- Census trend: the first dry run translated 36 of the 158 missing; 1
  needed a capability. No batch overturned a verdict: every batch added all
  its cards with today's DSL, and none filed a capability or a remainder.
- Capability issues, hardest first: #10745 Heart of Kiran (#10760), which
  widened `AlternativeActivationCost.cost` from a mana cost to a whole cost
  and gave it a source filter, `criterion`.
- Filed along the way: nothing.
- Process, the owner's scope for this run: the first session opened the
  tracker and ran only the census, leaving its batches and capability
  unlabelled; later sessions labelled them. Batch 2 (#10747, PR #10754) was
  run by a non-Claude agent the owner was trying out.
- Audits: 0 of 1 capability PRs. #10760 was reviewed inline: an additive
  widening that only cards carrying an alternative activation cost read.
  The census and the seven batches were card data and scenarios only, and
  were skipped. Each is recorded on #10743. No fixes.
- Models: the census, batch 1 and the capability on Opus (`claude`,
  `claude-opus`); batches 3 through 7 on Sonnet (`claude-sonnet`); batch 2
  on a non-Claude agent. Effort was not recorded. Per batch PR:

  | PR | Batch | Model | Cards | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- | --- | --- |
  | #10759 | 1 (#10746) | Opus | 10 of 10 | 5.5M | 61 | 22 min |
  | #10754 | 2 (#10747) | non-Claude | 19 of 19 | 42.6M | 184 | 2h20m |
  | #10765 | 3 (#10748) | Sonnet | 19 of 19 | 14.6M | 115 | ~1h27m |
  | #10776 | 4 (#10749) | Sonnet | 19 of 19 | 20.0M | 145 | 55 min |
  | #10774 | 5 (#10750) | Sonnet | 18 of 18 | 7.9M | 75 | 36 min |
  | #10775 | 6 (#10751) | Sonnet | 18 of 18 | 7.7M | 71 | 53 min |
  | #10777 | 7 (#10752) | Sonnet | 18 of 18 | 14.6M | 105 | 68 min |

- Cost, each PR's `Cost:` line as written:
  - #10753 (census): 419 assistant turns, 31.1M cache-read, 0.76M
    cache-write, 1k uncached input, 210k output tokens, over the session
    transcript and its 7 subagent transcripts; wall clock 35 minutes.
  - #10759: 61 turns, 5.5M cache read, 0.10M write, 31k output; wall clock
    22 minutes.
  - #10754: 1,483 input / 151,476 output / 42,585,819 cache-read / 406,701
    cache-write tokens, 184 assistant turns, $2.4653; wall clock 2h 20m 19s
    from session start to ready.
  - #10760: 8.7M read, 0.11M write, 0k input, 33k output tokens (82 turns);
    37 min wall clock.
  - #10765: 14.6M cache reads, 0.17M cache writes, 0k uncached, 71k output
    over 115 turns; wall clock about 1h27m.
  - #10776: 145 turns, 20.0M cache read, 0.19M cache write, 0k input, 86k
    output; 55 min wall clock.
  - #10774: 75 turns, 7.9M cache read, 0.12M cache write, 0k input, 47k
    output; wall clock 36 min.
  - #10775: 71 assistant turns, 7.7M cache-read, 0.14M cache-write, 0k
    uncached input, 52k output tokens; wall clock 53 minutes.
  - #10777: 105 turns, 14.6M read, 0.17M write, 0k input, 73k output; wall
    clock 68 min.
  - Summed over the 9 unit PRs: 152.7M cache read, 2.17M cache write, 754k
    output, 1257 turns, ~533 session-minutes. The finish unit's is on its
    own PR. Wall clock ~12h, from the tracker's opening (2026-12-02 15:51
    UTC) to the last unit's merge (#10776 and #10777, 2026-12-03 03:50
    UTC), across the owner's separate sessions, then the finish. Weekly
    quota: not recorded.
- `data/legalities.json`: regenerated by the finish's `parun ingest`, from
  MTGJSON AtomicCards of 2026-12-02. It gained 84 rows, all AER names; batch
  3 (#10765) had already committed the other 74 of the 158, against the
  rule that only the finish commits it. Every AER name now has one, no
  existing row changed, and no card's Oracle text was restamped.
- Owner review:
  - No merged unit added a `docs/decisions.md` or
    `docs/synthetic-readings.md` entry.
  - Wire-format change: #10760 `AlternativeActivationCost.cost` became a
    whole `Cost` (the six existing producers rewritten `{"mana": []}`), and
    gained `criterion` (defaulted `And []`).
