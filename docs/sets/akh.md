# Amonkhet census

The Amonkhet (AKH) cards not yet in the pool, and which wait on a
capability. Derived 2026-12-01 from MTGJSON's set list (AllPrintings fetched
2026-11-24) against `data/cards/` at 98a4fbeb8 (census #10676, tracker
#10675). The set list is `data/decks/sets/akh/all.txt`, which the suite
reads, so every card of the set stays in the pool.

AKH has 272 whole card names from 302 printings, 272 `normal` (the five
basic lands four times each) and 30 `aftermath` (15 aftermath split cards,
a printing per half); the set list holds the 272. The census counted 191
missing, 12 of the 15 aftermath cards among them.

| Place | Cards |
| --- | --- |
| Translated (census PR) | 50 |
| Batches #10682 through #10689 | 139 |
| Capability issues #10680, #10681 | 2 (2 issues) |

- Trend: the first dry run translated 50 of the 191 missing; 2 cards (2
  issues) needed a capability: #10680 Soul-Scar Mage, #10681 Time to
  Reflect.
- Batch 1 (#10682, 7 cards) held every card of two shapes no pool card
  wrote: "whenever you cycle or discard another card" (Archfiend of Ifnir,
  Curator of Mysteries, Horror of the Broken Lands) and "activate only if
  there are three or more brick counters" (the four brick artifacts). The
  seven name runs (#10683 through #10689, six of 19 and one of 18) used
  neither, so none was blocked.
- Translate's top rejections, plain cycling (14 cards) and exert with a
  trigger (13), are constructs the pool writes by hand, so the translator
  was not widened. The Cartouches and Trials translated whole.

## Decks

None is committed: decks are optional, so `data/decks/sets/akh/` holds only
the set list, 272 names.

## How it went

Finished 2026-12-01.

| Route | Cards | PRs |
| --- | --- | --- |
| Translated (census) | 50 | #10693 |
| Batches | 136 | #10698 (7), #10704 (19), #10700 (19), #10709 (18), #10702 (19), #10706 (18), #10705 (18), #10703 (18) |
| Behind a capability | 5 | below |

- Census trend: the first dry run translated 50 of the 191 missing; 2
  needed a capability. Three batches overturned a verdict, each filing one
  card as a capability: batch 4 (#10685) Gideon's Intervention, batch 6
  (#10687) New Perspectives, batch 7 (#10688) Shadow of the Grave.
- Capability issues, hardest first as the run ranked them: #10680
  Soul-Scar Mage (#10697), #10681 Time to Reflect (#10707), #10708
  Gideon's Intervention (#10714), #10701 Shadow of the Grave (#10717),
  #10699 New Perspectives (#10713). #10714 found the capability claim
  false: card data alone.
- Filed along the way: #10699 (an alternative cycling cost that still
  discards), #10701 (selecting the graveyard cards discarded this turn),
  #10708 (a static damage prevention reading its carrier's chosen name),
  #10715 and #10716 (fixes from the audit of #10707).
- Process, the owner's rules for this run: batches cut shape-first,
  carrying the remainder and grep sentences; capabilities labelled as
  filed, once at template and the pool grepped for a card already writing
  the clause; a cap of 10 in flight, audit subagents included; watch for a
  capability renaming a wire shape an in-flight batch uses (#10707 kept
  `DeclaredRole`'s old `DeclaredThisTurn` spelling decoding, which batch
  #10689's Vizier of Deferment writes).
- Audits: 3 of 5 capability PRs, by subagent; 1 found rules defects.
  Reviewed inline: #10700, #10703, #10704 and #10709, which added
  position-lint author-table rows; #10713, a default change in
  `Activatable.costsFor`; #10714, card data plus a position-lint
  admission; and the fixes #10719 and #10722. #10698, #10702, #10705 and
  #10706 were card data and scenarios only. Skipped the census (#10693,
  card data and scenarios). Each is recorded on #10675.
  - #10697 (Soul-Scar Mage): clean. Each damage event queues its own
    `DamageRewrite.RunEffects` entry with its own recipient and amount, and
    the drain restores the ambient map after each. Two stale comments on
    `Scratch.ambientAmounts`'s writers were carried to the finish (#10723)
    and corrected there.
  - #10707 (Time to Reflect): two defects. `Count.blocksThisTurn` dropped
    the attacker's entry on CR 509.4's road, refusing an attacker a Zombie
    was put onto the battlefield blocking (#10715, fixed by #10719); and
    `Interchangeable.lookBack` compared a block partner by id only (#10716,
    fixed by #10722).
  - #10717 (Shadow of the Grave): clean. Not checking the discarder is
    exact, since a hand holds only its owner's cards; the one `Discarded`
    emitter logs the object the move created; every View builder fills the
    new field.
- The census session stalled ~1h45m mid-unit until the owner pinged it.
- Models: batches on Sonnet (`claude-sonnet`); the census, the
  capabilities, the fixes and the finish on Opus (`claude`). Effort was not
  recorded. Per batch PR:

  | PR | Batch | Model | Cards | Cache read | Turns | Wall clock |
  | --- | --- | --- | --- | --- | --- | --- |
  | #10698 | 1 (#10682) | Sonnet | 7 of 7 | 5.7M | 61 | 21 min |
  | #10704 | 2 (#10683) | Sonnet | 19 of 19 | 15.4M | 121 | ~33 min |
  | #10700 | 3 (#10684) | Sonnet | 19 of 19 | 12.4M | not recorded | ~25 min |
  | #10709 | 4 (#10685) | Sonnet | 18 of 19 | 19.5M | 159 | ~44 min |
  | #10702 | 5 (#10686) | Sonnet | 19 of 19 | 13.0M | 109 | ~30 min |
  | #10706 | 6 (#10687) | Sonnet | 18 of 19 | 17.4M | 137 | ~40 min |
  | #10705 | 7 (#10688) | Sonnet | 18 of 19 | 13.2M | 106 | ~30 min |
  | #10703 | 8 (#10689) | Sonnet | 18 of 18 | 11.0M | 91 | ~31 min |

- Cost: 241.4M cache read, 3.67M cache write and 1131k output over all 16
  unit PRs' recorded sessions (the census's including its 8 subagents);
  2003 turns over the 15 that recorded them (#10700 did not); ~536
  session-minutes in all. The finish unit's is on its own PR. Wall clock
  ~5.6h, from the tracker's opening (2026-12-01 12:28 UTC) to the last
  unit's merge (#10722, 2026-12-01 18:02 UTC), then the finish. Weekly
  quota: not recorded.
- `data/legalities.json`: regenerated by the finish's `parun ingest`, from
  MTGJSON AtomicCards of 2026-12-01. It gained 191 rows, the 191 AKH names
  the census counted, and every AKH name now has one. The newer dump also
  changed 7 existing rows' legalities (Academic Dispute, Amalia Benavides
  Aguirre, Badgermole Cub, Monstrous Rage, Uro, Titan of Nature's Wrath,
  Vampiric Tutor, Wildgrowth Walker), all kept. It restamped two AKH cards'
  Oracle text, Gideon, Martial Paragon and Gideon of the Trials ("Gideon
  becomes"), matching Scryfall, both kept.
- Owner review:
  - #10717 extended the Site of `docs/decisions/what-moved-a-madness-card.md`
    with `Game.discardedThisTurn`. No merged unit added a `docs/decisions/` or
    `docs/synthetic-readings/` entry.
  - Wire-format changes: #10707 `BecameBlocking` gained required
    `blockerSnapshot` and `attackerSnapshot`, and `DeclaredRole` became
    generic in its partner, `Blocked` taking an optional partner beside a
    new `BlockedBy`; the old `DeclaredThisTurn` form still decodes.
    Additions: #10697 `PendingReplacementEffect.amount` (defaulted);
    #10717 `EnteredZone.discarded` (defaulted false).
