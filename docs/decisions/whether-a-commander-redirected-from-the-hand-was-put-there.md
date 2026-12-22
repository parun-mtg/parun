# Whether a commander redirected from the hand was put there

- **Question**: Tainted Pact repeats "until you put a card into your hand".
  The player chooses to put the exiled card into their hand, but it is their
  commander and they put it into the command zone instead (CR 903.9b). Have
  they put a card into their hand, ending the process, or does it repeat?
- **Rules**: CR 608.2c, 614.6, 903.9b; CR of 2026-11-06. Tainted Pact has no
  rulings (Scryfall, 2026-12-14).
- **Decision**: They have; the process ends. The card counts as put into the
  hand though a replacement sent it elsewhere, as Flood of Tears' ruling of
  2019-07-12 counts a permanent returned to the hand that "ends up in another
  zone", a commander among them.
  Cards that read what was put into a hand or library follow it: Winds of
  Change's "that many" counts a commander its owner redirects, as Warp World's
  ruling of 2019-05-03 does. Its own ruling, the cards "they shuffled into
  their own library", names no redirect.
- **Rejected**: Repeating, on CR 614.6's "it never happens" read literally:
  it parts Tainted Pact from the one official ruling on a redirected put into
  the hand, and lets a player take the commander and keep looking.
- **Site**: `data/cards/tainted-pact.json`'s repeat condition, which counts
  the `put` slot `OverBoundBeforeMove`, read by `Parun.Engine.Count.boundRead`. Proved by the scenario
  `tainted-pact-stops-when-the-commander-it-puts-into-your-hand-goes-to-the-command-zone`,
  and for the count by
  `winds-of-change-counts-a-commander-its-owner-puts-into-the-command-zone`.
- **Issue**: #13026, #14255.
