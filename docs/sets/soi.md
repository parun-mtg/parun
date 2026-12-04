# Shadows over Innistrad census

The Shadows over Innistrad (SOI) cards not yet in the pool, and which wait
on a capability. Derived 2026-12-04 from MTGJSON's set list (AllPrintings
5.3.0+20261201) against `origin/main` at 4c5328673 (census #10890, tracker
#10889). The set list is `data/decks/sets/soi/all.txt`, which the suite
reads, so every card of the set stays in the pool.

SOI has 287 card names from 335 printings: 33 transform double-faced cards,
each printed as two face entries, five basic lands printed three times each,
and Tamiyo's Journal printed six times. SOI has no meld cards. The census
counted 222 missing, 31 of them transform double-faced.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 45 |
| Batches: batch 1 #10894 (3), name runs #10895 through #10903 (19 each) | 174 |
| Capability issues #10906, #10905, #10904 | 3 |

- Trend: the first dry run translated 45 of the 222 missing; 3 cards needed
  a capability: #10906 Erdwal Illuminator, #10905 Briarbridge Patrol, #10904
  Bound by Moonsilver (hardest first).
- Batch 1 was the one shape no pool card wrote that several SOI cards
  needed: madness with X in its cost, read back by "if this spell's madness
  cost was paid" (Avacyn's Judgment, From Under the Floorboards, Welcome to
  the Fold). Investigate and the Clue token, delirium, madness, skulk,
  transform and the old werewolf trigger were all in the pool already. No
  name run was blocked: none needed batch 1's shape.
- Relentless Dead, flagged as a capability by a classifier pass, went to a
  name run (#10901): "pay {X}, where X is" is a `payGate` with `perEach`
  (Arcum's Whistle, Primordial Ooze).
- No missing card was keyword-only, and the translator was not widened.

## Decks

None is committed: decks are optional, so `data/decks/sets/soi/` holds only
the set list, 287 names, a transform card by its whole name.

## How it went

Finished 2026-12-04.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 45 | #10911 |
| Batches | 171 | #10940 (18), #10933 (19), #10931 (19), #10923 (19), #10929 (19), #10939 (18), #10947 (19), #10952 (19), #10951 (19), #10926 (2) |
| Behind a capability | 6 | below |

- Census trend: the first dry run translated 45 of the 222 missing; 3
  needed a capability. Four batches overturned census verdicts:
  - Batch 1 #10894 parked as draft #10926: From Under the Floorboards and
    Welcome to the Fold failed two test lints that omitted a madness cost,
    filed as #10925, whose unit took the draft over; Avacyn's Judgment needed
    a divided total conditional on madness, filed as #10924.
  - #10900 left Not Forgotten out: "your choice of the top or bottom" needed
    a controller-chosen library end, filed as #10922.
  - #10895 left Accursed Witch // Infectious Curse out: a cost reduction
    naming the enchanted player, filed as #10938.
  - #10896 landed Creeping Dread stricter than printed (opponents chose
    after seeing your discard), filed as #10932.
- Capability issues, hardest first:
  - #10906 Erdwal Illuminator (#10927): an `Investigate` `PlayerAction` and
    an `investigate` flag on `Create`, every pool investigate card rewritten
    to the flag. Its own new lint caught cards the name runs added after it
    branched, dropping it from the merge queue until the orchestrator merged
    `origin/main` and flagged seven more.
  - #10905 Briarbridge Patrol (#10930): `DamageTrigger.batching`, so a
    damager's one event reaching several creatures triggers once.
  - #10904 Bound by Moonsilver (#10920): `RestrictedAction.Transform`, read
    by every transform and convert instruction and by the day/night sweep.
  - #10924 Avacyn's Judgment (#10942): a divided total of `2 +
    CastUsing(Madness) × (X − 2)`, and a `Times` whose factor is 0 answers 0
    without reading the other operand.
  - #10938 Accursed Witch // Infectious Curse (#10944): `Filter.IsPlayer`
    takes a `ControllerRelation`, so a filter can name the enchanted player.
  - #10932 Creeping Dread (#10946): one all-player discard into one slot,
    compared through a new `AnchorPool.BoundAt`.
  - #10922 Not Forgotten (#10945): `LibraryPlacement.OwnerChooses` became
    `EndChosenBy (Maybe PlayerRef)`.
- Filed along the way:
  - #10925 the madness-X lint fix that took batch 1 over (#10926).
  - #10924, #10922, #10938, #10932: the capabilities above, from batches.
  - #10936 a one-faced copy of a daybound creature at night drawing the game
    (#10956), outside this tracker, from #10920's audit.
  - #10937 scenarios proving Bound by Moonsilver stops Enduring Angel and
    convert (#10943), from #10920's audit.
  - #10949 Avacyn's Judgment refusing zero targets (#10954), from #10942's
    audit; the sibling sweep moved Fight with Fire and Picnic Ruiner //
    Stolen Goodies too.
  - #10953 scenarios proving Accursed Witch and Infectious Curse discount
    only the spells they name (#10955), from #10944's audit.
  - #10963 softening the investigate count claim and linting investigate per
    ability (#10965), from #10927's audit.
- Audits: 7 of 7 capability PRs; 1 found a rules defect in the change.
  - #10942: Avacyn's Judgment's slot wrote `least: 1` where "any number of
    targets" allows zero; fix #10949 (#10954).
  - #10920: no defect in the change; it surfaced the pre-existing #10936 and
    the test gap #10937.
  - #10944: no rules defect; two test gaps, #10953.
  - #10927: no rules defect; an overclaimed "investigate twice" proof and a
    face-level lint, #10963.
  - #10930, #10945, #10946: clean.
  - Skipped: the census, the ten batch PRs and the four fix PRs (card data
    and scenarios, lint allow-list lines, renderer wording, one
    `CardSpec.spellCostsOf` line, one lint rewrite). Each is recorded on
    #10889.
- Models: the census, the capabilities, the fixes and the finish on Opus
  (`claude-opus`); batch 1 and the nine name runs on Sonnet
  (`claude-sonnet`). Effort was not recorded. Per batch PR:

  | PR | Batch | Model | Cards | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- | --- | --- |
  | #10926 | #10894 | Sonnet | parked, 0 of 3 | 7.9M | 85 | ~39 min |
  | #10940 | #10895 | Sonnet | 18 of 19 | 27.0M | 166 | 78 min |
  | #10933 | #10896 | Sonnet | 19 of 19 | 19.1M | 135 | ~55 min |
  | #10931 | #10897 | Sonnet | 19 of 19 | 12.9M | 100 | ~50 min |
  | #10923 | #10898 | Sonnet | 19 of 19 | 10.7M | 83 | ~36 min |
  | #10929 | #10899 | Sonnet | 19 of 19 | 16.8M | 133 | 52 min |
  | #10939 | #10900 | Sonnet | 18 of 19 | 29.2M | 313 | ~75 min |
  | #10947 | #10901 | Sonnet | 19 of 19 | 21.9M | 154 | ~69 min |
  | #10952 | #10902 | Sonnet | 19 of 19 | 22.2M | 143 | 69 min |
  | #10951 | #10903 | Sonnet | 19 of 19 | 25.1M | 158 | ~64 min |

- Cost, each PR's `Cost:` line as written:
  - #10911 (census): 432 assistant turns, 55.1M cache-read, 0.69M
    cache-write, 1k uncached input, 228k output tokens
    (`script/session-tokens.sh` total over the session transcript and its 4
    subagent transcripts); wall clock 128 minutes since the session's start.
  - #10920: total 69 7.2M 0.12M 0k 34k; wall clock 29 min.
  - #10923: 83 turns, 10.7M cache read, 0.16M cache write, 0k input, 54k
    output (script/session-tokens.sh total); wall clock ~36 min.
  - #10926: batch 1 total 85 turns, 7.9M read, 0.10M write, 35k output,
    wall clock 2335s; this unit total 28 turns, 1.9M read, 0.05M write, 10k
    output, wall clock 1004s.
  - #10927: total 101 12.6M 0.15M 0k 45k (turns, read, write, input,
    output); 39 min wall clock. Written before the orchestrator's merge of
    `origin/main`, which it does not count.
  - #10929: 133 turns, 16.8M read, 0.16M write, 64k output, peak 190k; wall
    clock 52 min.
  - #10930: total 92 11.2M 0.14M 0k 39k (turns, read, write, input,
    output); 52 min wall clock.
  - #10931: 100 turns, 12.9M read, 0.17M write, 0k input, 56k output; wall
    clock about 50 minutes.
  - #10933: total 135 19.1M 0.19M 0k 82k; wall clock 3286s since the claim.
  - #10939: 313 turns, 29.2M, 0.71M, 1k, 161k over this session and its
    three subagent transcripts; wall clock about 75 min (the fourth
    subagent's transcript was not listed).
  - #10940: total 166 27.0M 0.23M 0k 101k; wall clock 78 min.
  - #10942: total 69 7.0M 0.11M 0k 27k; wall clock 3971s.
  - #10943: 33 turns, 2.3M read, 0.06M write, 0k input, 11k output; wall
    clock ~15 min.
  - #10944: total 105 turns, 13.0M read, 0.15M write, 0k input, 48k output;
    wall clock 47 min.
  - #10945: total 76 7.8M 0.12M 0k 30k; wall clock 50 min.
  - #10946: total 100 12.5M 0.16M 0k 41k; wall clock 35m since start.
  - #10947: total 21.9M read, 0.19M write, 0k input, 87k output over 154
    turns; wall clock about 69 min.
  - #10951: 158 turns, 25.1M read, 0.21M write, 0k input, 86k output (peak
    243k); wall clock about 64 min.
  - #10952: 143 turns, 22.2M cache read, 0.21M write, 82k output, peak 236k
    context; wall clock 69 min.
  - #10954: total 41 turns, 3.3M cache read, 0.07M cache write, 0k input,
    18k output; 40 min wall clock.
  - #10955: 36 turns, 2.5M cache read, 0.06M cache write, 0k input, 15k
    output; 23 min wall clock.
  - #10965: total 46 3.8M 0.08M 0k 19k; 15 min wall clock.
  - Summed over the 22 unit PRs (23 sessions, #10926 counting two): 333.0M
    cache read, 4.29M cache write, 1373k output, 2698 turns, ~1143
    session-minutes. The finish unit's is on its own PR. Wall clock ~8h35m,
    from the tracker's opening (2026-12-04 09:00 UTC) to the last unit's
    merge (#10965, 2026-12-04 17:35 UTC), then the finish. Weekly quota: not
    recorded.
- Owner review:
  - No merged unit added an entry to `docs/decisions.md` or
    `docs/synthetic-readings.md`.
  - Wire-format changes: #10920 the `Transform` restricted-action tag;
    #10930 `DamageTrigger.batching` (default `EachOccurrence`); #10927
    `Create.investigate` and the `Investigate` player action, every pool
    investigate card rewritten; #10945 `EndChosenBy` (`OwnerChooses` still
    decodes); #10946 the `AnyBound`/`AnyOtherBound` anchor-pool tags; #10944
    `IsPlayer` over a `ControllerRelation` (old spellings still decode).
  - #10927's new lint failed in the merge queue on cards the name runs
    added after it branched; capabilities that rewrite a shape the name runs
    write while they run can stall this way.
