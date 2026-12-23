# Which face prices a granted madness or miracle cost

- **Question**: Falkenrath Gorger gives a discarded Valentin, Dean of the Vein
  ({B}) // Lisette, Dean of the Root ({2}{G}{G}) madness at "its mana cost", and
  its owner casts Lisette. Aminatou, Veil Piercer gives Bottomless Pool ({U}) //
  Locker Room ({4}{U}) miracle at "its mana cost reduced by {4}". Is the cost the
  card's own mana cost, or that of the face or half being cast?
- **Rules**: CR 702.35a, 702.94a, 709.3a, 709.4b, 712.6a, 712.8b, 716.3; CR of
  2026-11-06. Off the stack the card has only its front face's mana cost (CR
  712.6a), or its halves' combined (CR 709.4b), but its caster chooses the face
  or half (CR 712.8b, 709.3). No ruling covers madness or miracle.
- **Decision**: That of the face or half being cast: Lisette for {2}{G}{G}, and
  either door for {U}. Rulings read the same wording so for other keywords:
  Dream Devourer's (2021-02-05), that the foretell cost is based on the mana cost
  of the face cast from exile, a grant that also applies only in the hand;
  Snapcaster Mage's, that a split card with flashback costs only the half being
  cast; The Master of Keys', that a Room's caster chooses the half and then pays
  the appropriate escape cost.
- **Rejected**: The card's own mana cost off the stack, which casts Lisette for
  {B} and either door for {U}{U}: the same two rules apply to the cards those
  rulings cover.
- **Site**: `Parun.Engine.Keyword`'s `insteadCostOf` and `keywordCostFor`, proved
  by the scenarios
  `cr-702-35a-falkenrath-gorger-prices-lisette-at-her-own-mana-cost` and its
  `--control`,
  `cr-702-94a-aminatou-prices-locker-room-at-its-own-mana-cost-less-four` and
  `cr-702-94a-aminatou-prices-locthwain-scorn-at-its-own-mana-cost-less-four`.
- **Issue**: #15261.
