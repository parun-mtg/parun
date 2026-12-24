# A quiet War's Toll obeys what an attack could

- **Question**: CR 508.1d counts requirements obeyed, and War's Toll's "if a
  creature an opponent controls attacks, all creatures that opponent controls
  attack if able" exists only once a creature attacks. How many of its
  requirements does a declaration with no attacker of that player obey? All
  of them, none, or as many as an attack could?
- **Rules**: CR 508.1a, 508.1c, 508.1d (its cost clause included); CR of
  2026-11-06. Viashino Bey's ruling (2004-10-04) calls the shape a constraint
  on declaring an attack and settles nothing further; War's Toll's only
  ruling is about its land ability.
- **Decision**: As many as the best declaration paying no cost and breaking
  no restriction could obey. A creature a cost keeps home (Brainwash, Ghostly
  Prison) or a restriction keeps home beside another attacker (Silent
  Arbiter) then requires nothing, as a tapped or summoning-sick one never
  did: under Brainwash on the Giant the Bears may attack alone, and under
  Silent Arbiter one creature may attack or none.
  A declaration that pays is judged with what it pays for counted too
  (`docs/decisions/a-paid-attack-tax-buys-every-attack-costing-no-more.md`).
- **Rejected**: None: any attack obeying one beats declaring none, so War's
  Toll would force an attack on every board. All of them: a taxed
  creature counts, so attacking alone needs the tax paid for another creature
  against CR 508.1d's cost clause, and under Silent Arbiter no attack is
  legal at all.
- **Site**: `Parun.Engine.Combat.attackCeilingGiven`'s `achievable`, proved by
  the scenarios
  `wars-toll-lets-a-creature-attack-alone-beside-one-kept-home-by-brainwash`
  and `wars-toll-under-silent-arbiter-lets-one-creature-attack`.
- **Issue**: #12183.
