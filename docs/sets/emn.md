# Eldritch Moon census

The Eldritch Moon (EMN) cards not yet in the pool, and which wait on a
capability. Derived 2026-12-03 from MTGJSON's set list (AllPrintings
5.3.0+20261201) against `origin/main` at 3cf10576a (census #10835, tracker
#10834). The set list is `data/decks/sets/emn/all.txt`, which the suite
reads, so every card of the set stays in the pool.

EMN has 205 card names from 223 printings: 15 transform double-faced cards,
each printed as two face entries, and three meld pairs' melded backs
(Brisela, Voice of Nightmares; Chittering Host; Hanweir, the Writhing
Township), which AllPrintings lists alone while naming each front `Front //
Melded`. The pool stores a meld pair under its fronts' names, so the diff
took a meld front by its face name and dropped the melded back. The census
counted 171 missing, 14 of them transform double-faced and two the meld pair
Bruna, the Fading Light and Gisela, the Broken Blade.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 43 |
| Batches #10838 through #10844 | 127 |
| Capability issue #10837 | 1 |

- Trend: the first dry run translated 43 of the 171 missing; 1 card needed a
  capability: #10837 Foul Emissary.
- No batch 1: the one shape no pool card wrote that two EMN cards needed,
  escalate with a non-mana cost (Collective Brutality, Collective Effort),
  sat in one name run, #10838. Emerge, escalate, madness, delirium, skulk,
  meld, old-style werewolf transform and the Eldrazi Horror and Zombie tokens
  were all in the pool already. The seven name runs (one of 19, six of 18)
  were none of them blocked.
- No missing card was keyword-only, and the translator was not widened: its
  top rejection, `_Rule:Emerge` (10 cards), is a construct the pool writes by
  hand.

## Decks

None is committed: decks are optional, so `data/decks/sets/emn/` holds only
the set list, 205 names, a meld front by its face name and no melded back.

## How it went

Finished 2026-12-04.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 43 | #10846 |
| Batches | 126 | #10857 (18), #10855 (18), #10860 (17), #10852 (18), #10858 (17), #10869 (18), #10851 (18), #10880 (2) |
| Behind a capability | 2 | below |

- Census trend: the first dry run translated 43 of the 171 missing; 1
  needed a capability. Batches overturned two verdicts:
  - #10842 found Ride Down needs a capability (its "blocked by that
    creature" is combat-scoped), filed as #10850.
  - The census split the meld pair across two name runs (Bruna in #10838,
    Gisela in #10840), and `Parun.EffectLintSpec`'s `unpairedMelds` fails a
    meld card whose partner is absent, so each run held its half back. Both
    moved to #10856, one unit, which landed them with Brisela (#10880).
- Capability issues, hardest first:
  - #10837 Foul Emissary (#10849): the census's third `SacrificeCause` was
    refuted by the card's ruling (any sacrifice while casting a spell with
    emerge triggers it); every cast is bracketed on a new `Scratch.casting`,
    and `PermanentWasSacrificed.whileCasting` records it for
    `SacrificeTrigger.whileCasting` to match.
  - #10850 Ride Down (#10863): `Filter.DeclaredThisTurn` gained an
    `AttackWindow`, so a declaration can be read within this combat.
- Filed along the way:
  - #10856 the meld pair in one unit (#10880).
  - #10859 a scenario proving Foul Emissary's casting window closes once the
    spell is cast (#10866), from #10849's audit.
  - #10868 Ride Down trampling past a blocker that entered the battlefield
    blocking (#10870), from #10863's audit.
  - #10879 a melded permanent's player abilities never applying (Brisela's
    cast restriction): closed as not planned, it did not reproduce; its
    evidence scenario is #10883.
- Audits: 2 of 2 capability PRs; 1 found a rules defect.
  - #10849: no rules defect. Its one finding, a missing scenario for the
    window's close (CR 601.2i), became #10859.
  - #10863: Ride Down granted trample past a blocker that entered the
    battlefield blocking, against its ruling; fix #10868 (#10870) conjoined
    `DeclaredBlockerThisCombat` to the partner filter.
  - Skipped: the census, the eight batch PRs and the two fix PRs (card data
    and scenarios, one lint allow-list line, one `MulliganSpec` case and
    renderer wording). Each is recorded on #10834. #10883, one scenario,
    has no audit entry there.
- Models: the census, the capabilities, the fixes and the finish on Opus
  (`claude-opus`); the seven name runs and the meld pair on Sonnet
  (`claude-sonnet`). Effort was not recorded. Per batch PR:

  | PR | Batch | Model | Cards | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- | --- | --- |
  | #10857 | #10838 | Sonnet | 18 of 19 | 16.8M | 133 | ~69 min |
  | #10855 | #10839 | Sonnet | 18 of 18 | 30.8M | 194 | 70 min |
  | #10860 | #10840 | Sonnet | 17 of 18 | 18.5M | 141 | ~1h30m |
  | #10852 | #10841 | Sonnet | 18 of 18 | 25.4M | 184 | ~58 min |
  | #10858 | #10842 | Sonnet | 17 of 18 | 37.4M | 238 | 73 min |
  | #10869 | #10843 | Sonnet | 18 of 18 | 29.2M | 192 | ~2h35m |
  | #10851 | #10844 | Sonnet | 18 of 18 | 27.2M | 189 | ~54 min |
  | #10880 | #10856 | Sonnet | 2 of 2 | 6.2M | 70 | ~18 min |

- Cost, each PR's `Cost:` line as written:
  - #10846 (census): 565 assistant turns, 56.4M cache-read, 0.70M
    cache-write, 1k uncached input, 243k output tokens
    (`script/session-tokens.sh` total over the session transcript and its 4
    subagent transcripts); wall clock 71 minutes since the session's start.
  - #10849: total 122 19.1M 0.20M 0k 68k (turns, cache read, cache write,
    input, output); 41 min wall clock.
  - #10851: total row of `script/session-tokens.sh`: 189 turns, read 27.2M,
    write 0.20M, input 0k, output 88k, peak 230k; wall clock about 54
    minutes.
  - #10852: 184 turns, 25.4M read, 0.19M write, 83k output
    (script/session-tokens.sh total); wall clock about 58 minutes.
  - #10855: total 30.8M cache read, 0.23M cache write, 0k input, 109k output
    over 194 turns; wall clock 70 min.
  - #10857: 133 turns, read 16.8M, write 0.17M, input 0k, output 67k tokens
    (script/session-tokens.sh total, as of the push); wall clock about 69
    minutes.
  - #10858: 37.4M read, 0.23M write, 102k output tokens over 238 turns; 73
    minutes wall clock.
  - #10860: total 141 turns, 18.5M read, 0.17M write, 70k output; wall clock
    about 1h30m.
  - #10863: total 92 12.1M 0.16M 0k 49k; wall clock 26m00s.
  - #10866: total 52 turns, 4.0M read, 0.07M write, 17k output
    (script/session-tokens.sh, no subagents); wall clock 45 min.
  - #10869: total 29.2M read, 0.22M write, 0k input, 92k output (192 turns);
    wall clock ~2h35m.
  - #10870: total 34 2.6M 0.07M 0k 15k; 18 min wall clock.
  - #10880: total 70 turns, 6.2M read, 0.10M write, 0k input, 31k output
    (script/session-tokens.sh over this transcript, without subagents); wall
    clock about 18 minutes.
  - #10883 (#10879's evidence): read 6.4M, write 0.11M, input 0k, output
    24k; wall clock 29m06s. Turns not recorded.
  - Summed over the 14 unit PRs: 292.1M cache read, 2.82M cache write,
    1058k output, ~817 session-minutes; 2206 turns over the 13 that recorded
    them (#10883 did not). The finish unit's is on its own PR. Wall clock
    ~8h48m, from the tracker's opening (2026-12-03 18:43 UTC) to the last
    unit's merge (#10883, 2026-12-04 03:30 UTC), then the finish. Weekly
    quota: not recorded.
- `data/legalities.json`: regenerated by the finish's `parun ingest`, from
  MTGJSON AtomicCards 5.3.0+20261203. Two batches had already committed
  their rows, against the finish-only rule: #10857 61 EMN rows (moving the
  date back to 2026-12-01) and #10860 108. The finish added the other two,
  Bruna, the Fading Light and Gisela, the Broken Blade, and the date. No
  existing row changed, and no card's Oracle text was restamped.
- Owner review:
  - #10849 extended `docs/decisions.md`'s "Whether a reversed craft
    activation fires Market Gnome" to a reversed emerge cast (a kept Ashnod's
    Altar fires Foul Emissary). No merged unit added a new entry there or in
    `docs/synthetic-readings.md`.
  - Wire-format changes: #10849 `Scratch.casting` (`GameState`),
    `PermanentWasSacrificed.whileCasting` and `SacrificeTrigger.whileCasting`;
    #10863 the `DeclaredThisCombat` filter tag (`DeclaredThisTurn` decodes
    unchanged).
  - The census split a meld pair across two units, deadlocking #10856 behind
    #10840; the owner closed #10840 as done and moved Gisela to #10856. The
    census step in `docs/agents/orchestrating.md` now keeps a pair in one
    unit and gives the meld-normalizing `jq`.
