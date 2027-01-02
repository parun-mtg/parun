# What has no printing for a card that asks

- **Question**: Well Done asks whether a creature is rare, Across the
  Multiverse whether one is from MOM, and Duh whether one has reminder text.
  What do they find on a token, a copy, a conjured card, a face-down permanent,
  or one that several cards represent?
- **Rules**: CR 109.3, 111.6, 701.42a, 707.2, 707.10, 708.2a, 731.2a (CR of
  2026-11-06): a printing is no characteristic and not copiable. The ruling on
  Well Done (2022-10-07) reads "the actual printed card", and
  Duh's (2020-02-29) "the object you're using to represent the token", which
  Parun has none of. No rule says more.
- **Decision**: The printing is the physical card's own, whatever it copies and
  whoever controls it. A token, an emblem, a copy of a spell or card, a
  conjured card and a card made by name alone have none, and neither does a
  face-down permanent or spell: every question is answered no, so "isn't from
  MOM" is true of them. A merged permanent answers by its topmost component,
  none if that is a token, and a melded one by the first of its cards. An effect
  may give any of them an artist or an expansion symbol
  (`docs/decisions/what-changing-an-artist-or-an-expansion-symbol-changes.md`).
- **Rejected**: The copied card's printing, or for a token the one its maker
  was printed in: neither is printed on the object. The hidden card's own for a
  face-down permanent: the answer would tell an opponent what it is. Any or all
  of the cards of a merged or melded permanent: "that creature" is one object,
  and one card's answer is what CR 731.2a does with everything else.
- **Site**: `Parun.Engine.Game.shownPrinting`. Proved by the scenarios named
  `well-done-*`, `across-the-multiverse-*`, `duh-destroys-*`, `old-guard-taps-*`,
  `border-guardian-passes-*`, `lord-of-atlanta-gives-*`, `crux-of-mirrodin-*`,
  `sheoldreds-terror-*`, `lona-gets-1-1-*`, `ineffable-blessing-*` and
  `a-secret-base-with-no-printing-*`, and after a
  permanent has left by
  `Parun.PrintingSpec`'s "CR 608.2h a permanent that has left is still the
  printing it was, and a face-down one still none".
- **Issue**: #16822, #16824, #16833, #16878, #16879, #16902.
