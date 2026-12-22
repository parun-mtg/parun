# Final Fantasy Commander census

The Final Fantasy Commander (FIC) cards not yet in the pool, and which wait on
a capability. Derived 2026-12-22 from MTGJSON's set list against `data/cards/`
(#14352). The set list is `data/decks/sets/fic/all.txt`, which the suite reads,
so every card of the set stays in the pool.

AllPrintings 5.3.0+20261221 against `origin/main` d4be2c749: 339 FIC names, 123
missing (whole names; no meld cards). CANDIDATES leaves out the six missing
Sagas and the one missing Adventure, so `parun read` never read them.

| Place | Cards |
| --- | --- |
| Census PR (`parun read` accepts) | 8 |
| Batch 1, #14362 (new shapes) | 20 |
| Name runs, #14363 to #14367 | 92 (two of 19, three of 18) |
| Capabilities, #14359 to #14361 | 3 |
| Behind an open issue elsewhere | 0 |
| Keyword-only (ingested) | 0 |

- Capabilities, hardest first: #14359 Sin, Unending Cataclysm; #14360 Flash
  Photography, which would also unlock Timely Ward, in no pool set yet; #14361
  Edgar, Master Machinist. The census saw no edit site two of them share, so
  none is linked as blocking another. A search of CANDIDATES for each clause
  found no other card.
- No run needs a batch-1 shape, so all six batches are labellable at once.
- The 112 batch verdicts are by reading, with no card written. The likeliest
  to become capabilities are in batch 1: Coin of Fate, Dancer's Chakrams,
  Espers to Magicite, Kefka, Noctis and Strago and Relm.
- Trend: the first dry run read 8 of the 123 missing; 3 need a capability.

## Decks

None is committed: decks are optional, so `data/decks/sets/fic/` holds only
the set list, 339 names, each of its three Adventure cards by the joined name
MTGJSON writes.

## How it went

Finished 2026-12-22.

| Route | Cards | PRs |
| --- | --- | --- |
| Read (census) | 8 | #14368 |
| Batches | 109 | #14407 (19), #14403 (18), #14401 (19), #14398 (17), #14400 (18), #14392 (18) |
| Behind a capability | 6, plus 1 from another set | below |

- Census trend: the first dry run read 8 of the 123 missing; 3 needed a
  capability. The batches sent three more cards to capabilities.
- Capability issues, hardest first, then as filed: #14359 Sin, Unending
  Cataclysm (#14395), #14360 Flash Photography (#14390, adding Timely Ward),
  #14361 Edgar, Master Machinist (#14381), #14391 Avalanche of Sector 7
  (#14406), #14397 Rinoa, Angel Wing (#14408), #14405 Locke, Treasure Hunter
  (#14419).
- Filed along the way under the tracker, each closed: #14391 (the controller
  of an activated ability's source), #14397 (naming the cards a batched death
  saw), #14405 (a one-play graveyard permission), #14409 (a shuffle skipped
  for a departed card), #14410 (an entry choice spending another entry cost),
  #14423 (one card returned of a merged or melded death), #14456 (a card's own
  permission spending a grant).
- Filed by audits outside the tracker: #14411, #14412, #14457, #14491, #14492,
  #14493, #14494.
- Audits: 4 of 6 capability PRs (#14390, #14395, #14408, #14419); 3 found
  rules defects. Reviewed inline #14381 and #14406 and the fix PRs #14416,
  #14453 and #14459; audited the fix PR #14477; skipped the census and all six
  batches, each recorded on #14351.
  - #14395: Sin's death trigger skipped the shuffle when its card had left the
    graveyard (#14409); Sin could remove a counter another entry cost depended
    on (#14410).
  - #14408: only one card of a merged or melded creature came back (#14423).
  - #14419: a card's own cast permission silently spent a one-play grant
    (#14456).
- `parun ingest`: the finish's run kept two pool files MTGJSON disagrees with
  (Dokuchi Shadow-Walker, Mukotai Ambusher); its restamps of Animate Spell, Lo
  and Li, Royal Advisors, Shuriken and Warped Researcher and the keyword-only
  Ninja of the New Moon, none an FIC card, were left out.
- Cost: 754 turns, 132.5M cache read, 3.71M cache write, 842k output over all
  17 unit PRs, 668 session-minutes in all. The finish unit's is on its own PR;
  the audit subagents' is not recorded. Wall clock ~4.3h, from the tracker's
  opening to the last unit's merge (#14477).
- Owner review:
  - No unit added a `docs/decisions/` entry.
  - Wire-format changes: #14381 (`CastFromZone.spellEnters`), #14395
    (`EntryRewrite.SacrificeAnyNumber` became `ActOnPermanents`, its `cause`
    an `act`; `SacrificeExtent` became `EntryExtent`).
