# Whether a departed meld card is still one you own and control

- **Question**: Gisela, the Broken Blade's trigger exiles and melds "if you both
  own and control Gisela and a creature named Bruna, the Fading Light". Gisela
  is killed with the trigger on the stack, and Bruna is still there. Is the
  condition true as the ability resolves, so that Bruna is exiled alone?
- **Rules**: CR 603.4, 608.2h, 113.7a, 109.4, 701.42b, 701.42c; CR of
  2026-11-06. No ruling on a departed meld card.
- **Decision**: True. Gisela is a specific object, the ability's own source,
  so who owns and controls it is information CR 608.2h and 113.7a read as it
  last existed. Bruna is exiled, one card can't be melded (CR 701.42b), and it
  stays in exile (CR 701.42c, and the meld cards' 2022-10-14 ruling). Gisela
  stays where it went: it is a new object there (CR 400.7). If an opponent
  controlled Gisela as it left, the condition is false. "A creature named
  Bruna" names no specific object, so it is asked of the battlefield as it is.
  The other six meld cards read the same, Mishra, Claimed by Gix's "are
  attacking" included, and Vanille, Cheerful l'Cie's payment is still offered.
- **Rejected**: "You control" asks for a permanent there now, since a card in
  a graveyard has no controller (CR 109.4), so nothing happens. That holds for
  a described object, but CR 608.2h sets the present state aside for a specific
  one, and names no exception for control.
- **Site**: the seven cards' `scope: OverBound self`, kept by
  `Parun.EffectLintSpec`'s "no resolving ability reads its own source off the
  battlefield" and proved by the scenario
  `cr-608-2h-gisela-killed-in-response-to-its-meld-trigger-still-exiles-bruna`
  and its control.
- **Issue**: #14849.
