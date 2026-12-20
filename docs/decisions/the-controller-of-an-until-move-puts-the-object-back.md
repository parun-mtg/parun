# The controller of an until move puts the object back

- **Question**: Banisher Priest exiles a land creature "until this creature
  leaves the battlefield", and the Priest leaves. CR 610.3's second one-shot
  effect returns the card. Who puts it onto the battlefield, for an effect
  asking (Land Equilibrium's "an opponent ... would put a land onto the
  battlefield")?
- **Rules**: CR 610.3, 610.3c, 110.2a, 608.2c; CR of 2026-11-06. CR 610.3c
  says whose control the object returns under, not who puts it there, and no
  ruling of Banisher Priest's or Land Equilibrium's says.
- **Decision**: The controller of the spell or ability whose effect moved the
  object, recorded when it moved. The second effect is that ability's, and
  the leaves trigger that writes the same return out (Fiend Hunter) is put by
  that trigger's controller.
- **Rejected**: The owner, whose control CR 610.3c names, which would let
  Banisher Priest and Fiend Hunter differ on one board. The source's
  controller when the event happens, which the rules never consult: the
  effect was created when the ability resolved.
- **Site**: `Parun.Types.ReturnWatch.putter`, read by
  `Parun.Engine.MoveDuration.returnDue`, proved by the scenario
  `cr-610-3-banisher-priest-s-controller-sacrifices-for-a-land-it-returns`.
- **Issue**: #13789.
