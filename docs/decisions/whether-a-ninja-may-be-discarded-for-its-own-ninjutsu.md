# Whether a Ninja may be discarded for its own ninjutsu

- **Question**: The Multifaceted Phyrexian's ninjutsu costs "Discard a card".
  Costs are paid in any order, so may its player reveal it from their hand, then
  discard it?
- **Rules**: CR 601.2h, 602.2b, 702.49a-b; no ruling; CR of 2026-11-06.
- **Decision**: No. It stays revealed until the ability leaves the stack (CR
  702.49b), so it stays in the hand while the cost is paid. Any other card may
  be discarded, the attacker just returned to the hand included.
- **Rejected**: Revealing it, then discarding it, as rule 601.2h's order alone
  would allow: the card revealed from the hand would no longer be there, as it
  can't be for the mana (`CostComponent.RevealThis`).
- **Site**: `Parun.Engine.Cost.discardCandidates`. Proved by the scenarios
  `the-multifaceted-phyrexian-ninjutsus-in-from-hand-discarding-a-card` and
  `the-multifaceted-phyrexian-ninjutsu-discards-the-attacker-it-returned`.
- **Issue**: #16819.
