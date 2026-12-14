# Whether a replacement's "If you can't" instruction is carried out in part

- **Question**: Nefarious Lich replaces damage with "exile that many cards
  from your graveyard instead. If you can't, you lose the game." With fewer
  cards than the damage, are the cards there exiled before the loss, or none?
  Observable where the loss does not end the game (Platinum Angel).
- **Rules**: CR 118.3, 118.12, 609.3, 614.1a; Nefarious Lich's two rulings
  say neither; CR of 2026-11-06.
- **Decision**: None are exiled. The sentence is CR 118.12's "[Do
  something]. If [a player] can't, [effect]" template, so the exile is a cost
  that CR 118.3 forbids paying in part, as for Lich's triggered sacrifice
  (Egon, God of Death's 2021-02-05 ruling).
- **Rejected**: Exiling what is there, CR 609.3's "as much as possible".
  CR 118.12 names spells and activated and triggered abilities, not a static
  replacement, so it does not force this reading; taking the template's
  reading keeps Nefarious Lich and Lich alike.
- **Site**: `Parun.Engine.Resolve.Effect.runDamageRewriteEffect`, proved by
  data/scenarios/nefarious-lich/nefarious-lich-short-of-graveyard-cards-under-platinum-angel-exiles-none-and-plays-on.json.
- **Issue**: #13040.
