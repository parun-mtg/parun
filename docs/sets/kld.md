# Kaladesh census

The Kaladesh (KLD) cards not yet in the pool, and which wait on a
capability. Derived 2026-12-03 from MTGJSON's set list (AllPrintings
5.3.0+20261201) against `data/cards/` at 4391deee0 (census #10784, tracker
#10783). The set list is `data/decks/sets/kld/all.txt`, which the suite
reads, so every card of the set stays in the pool.

KLD has 264 whole card names from 278 printings, all `normal`: each basic
land has three printings, and Arborback Stomper, Brazen Scourge, Terrain
Elemental and Wind Drake each have a second, starter-deck printing. None is
multi-faced. The census counted 187 missing.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 50 |
| Batches #10788 through #10794 | 133 |
| Capability issues #10785, #10786, #10787 | 4 (3 issues) |

- Trend: the first dry run translated 50 of the 187 missing; 4 cards (3
  issues) needed a capability: #10785 Fabrication Module, Territorial
  Gorger; #10786 Confiscation Coup; #10787 Animation Module.
- No batch 1: no shape that no pool card wrote was needed by two KLD cards.
  Energy, fabricate, crew, and the Servo and Thopter tokens were all in the
  pool already. The seven name runs (19 each) were none of them blocked.
- No missing card was keyword-only, and the translator was not widened: its
  top rejection, `_Action:GetEnergy` (39 cards), is a construct the pool
  writes by hand.

## Decks

None is committed: decks are optional, so `data/decks/sets/kld/` holds only
the set list, 264 names.

## How it went

Finished 2026-12-03.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 50 | #10795 |
| Batches | 133 | #10810 (19), #10821 (19), #10814 (19), #10827 (19), #10817 (19), #10818 (19), #10816 (19) |
| Behind a capability | 4, plus 2 from other sets | below |

- Census trend: the first dry run translated 50 of the 187 missing; 4
  needed a capability. No batch overturned a verdict: every batch added all
  its cards with today's DSL, and none filed a capability or a remainder.
- Capability issues, hardest first:
  - #10785 Fabrication Module, Territorial Gorger (#10812):
    `CounterTrigger.kind` became `Either PlayerCounterKind (WhichCounters
    Keyword)`, so a trigger can name energy.
  - #10786 Confiscation Coup (#10809): the capability already existed
    (`PayGate.x` measured off the target); card data and a scenario only.
  - #10787 Animation Module (#10811): `CounterKindFor` became a GADT
    indexed by the kind it answers, so "another counter of a chosen kind"
    reaches a player.
- Filed along the way, off the tracker:
  - #10813 Aether Revolt and Brotherhood Scribe, the same energy trigger
    with more (#10823, which gave `CounterTrigger` a `scope`). These are the
    2 from other sets.
  - #10819 a lint against a player-kind counter trigger on an object holder
    (#10820), from #10812's audit.
- Audits: 2 of 3 capability PRs, both clean.
  - #10811: every `ChooseCounterKind` consumer handles the player index, and
    placement goes through the player-counter funnel. Cosmetic only: the web
    client labels a player kind "Poison", not "Poison counter".
  - #10812: object kinds decode and match as before; its one note became
    #10819.
  - #10809 was skipped (card data and a scenario only), as were the census
    and the seven batches. Each is recorded on #10783. No fixes.
- Models: the census, the capabilities and the finish on Opus
  (`claude-opus`); the seven batches on Sonnet (`claude-sonnet`). Effort was
  not recorded. Per batch PR:

  | PR | Batch | Model | Cards | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- | --- | --- |
  | #10810 | #10788 | Sonnet | 19 of 19 | 12.1M | 97 | ~31 min |
  | #10821 | #10789 | Sonnet | 19 of 19 | 26.6M | 170 | 110 min |
  | #10814 | #10790 | Sonnet | 19 of 19 | 15.7M | 111 | 51 min |
  | #10827 | #10791 | Sonnet | 19 of 19 | 20.8M | 141 | ~3h07m |
  | #10817 | #10792 | Sonnet | 19 of 19 | 22.6M | 164 | 56 min |
  | #10818 | #10793 | Sonnet | 19 of 19 | 19.7M | 125 | ~1h |
  | #10816 | #10794 | Sonnet | 19 of 19 | 11.7M | 95 | 52 min |

- Cost, each PR's `Cost:` line as written:
  - #10795 (census): 517 assistant turns, 53.1M cache-read, 0.75M
    cache-write, 1k uncached input, 283k output tokens
    (`script/session-tokens.sh` total over the session transcript and its 8
    subagent transcripts); wall clock 55 minutes since the session's start.
  - #10809: total 48 turns, 4.5M read, 0.09M write, 0k input, 18k output;
    wall clock 28 min.
  - #10810: 97 turns, 12.1M cache read, 0.15M cache write, 60k output
    (script/session-tokens.sh total); wall clock about 31 minutes.
  - #10811: `total 93 10.5M 0.13M 0k 41k` (turns, read, write, input,
    output); 35 min wall clock.
  - #10812: total read 8.9M, write 0.13M, input 0k, output 40k; wall clock
    45 min.
  - #10814: total 15.7M read, 0.19M write, 0k input, 74k output over 111
    turns (`script/session-tokens.sh`); wall clock 51 min.
  - #10816: 11.7M cache-read, 0.15M cache-write, 0k input, 57k output over
    95 turns (`script/session-tokens.sh` total); wall clock 52 minutes
    (1796307145 to 1796310285).
  - #10817: total 164 turns, read 22.6M, write 0.19M, input 0k, output 85k;
    wall clock 56 min.
  - #10818: total 125 turns, 19.7M read / 0.20M write / 92k output tokens
    (script/session-tokens.sh, own transcript); about 1h wall clock since
    start 1796307143.
  - #10821: 26.6M cache-read, 0.22M cache-write, 98k output over 170 turns
    (script/session-tokens.sh total, this transcript); 110 min wall clock
    since start.
  - #10827: total row of script/session-tokens.sh --- 141 turns, 20.8M
    read, 0.21M write, 0k input, 95k output, peak 238k; wall clock 11181 s
    (~3h07m) since start.
  - Off the tracker: #10820, total 42 turns, 3.0M cache read, 0.06M cache
    write, 0k input, 11k output; 16 min wall clock. #10823, total 93 9.8M
    0.12M 0k 35k (read, write, input, output tokens); wall clock 36 min.
  - Summed over the 11 unit PRs: 206.2M cache read, 2.41M cache write, 943k
    output, ~710 session-minutes; 1561 turns over the 10 that recorded them
    (#10812 did not). The finish unit's is on its own PR. Wall clock ~5h35m,
    from the tracker's opening (2026-12-03 12:18 UTC) to the last unit's
    merge (#10827, 17:53 UTC), then the finish. Weekly quota: not recorded.
- `data/legalities.json`: regenerated by the finish's `parun ingest`, from
  MTGJSON AtomicCards 5.3.0+20261203. It gained 189 rows: the census's 187
  KLD names, which no unit had committed, and Aether Revolt and Brotherhood
  Scribe (#10823). No existing row changed, and no card's Oracle text was
  restamped.
- Owner review:
  - No merged unit added a `docs/decisions.md` or
    `docs/synthetic-readings.md` entry.
  - Wire-format changes: #10812 `CounterTrigger.kind` gained the
    `OfPlayerKind` tag (`OfKind` and `OfAnyKind` decode unchanged); #10823
    `CounterTrigger.scope`, defaulted with no key.
  - #10811 narrowed the `cardKindChoiceReachesPlayer` lint: Animation
    Module disproved its `ChosenKind` half, which was deleted.
