# Whether an Aura whose host left first still reads that host's controller

- **Question**: Orcish Mine's "destroy enchanted land and this Aura deals 2
  damage to that land's controller" is on the stack when the land leaves and
  the Aura follows it. Is damage dealt? Gremlin Infestation, Strangling Grasp
  and Observed Stasis ("its controller") ask the same.
- **Rules**: CR 608.2h, 113.7a, 704.5m; Followed Footsteps' ruling of
  2007-02-01 and Historian's Wisdom's of 2022-02-18; CR of 2026-11-06.
- **Decision**: No. The Aura last existed enchanting nothing, as both rulings
  say, so there is no enchanted permanent whose controller to read. An Aura
  that left first or together with its host last enchanted it, and that host's
  last controller is still read.
- **Rejected**: The host's last controller. It reads the Aura's host from
  before the Aura last existed. "Enchanted creature deals damage" keeps that
  reading
  (`whether-a-creature-that-left-before-its-aura-still-deals-the-damage-the-aura-gives-it.md`),
  its rulings having the creature itself act.
- **Site**: card data, `BindObjects` over `HostOfBound` on `self`. Proved by
  `data/scenarios/orcish-mine-deals-no-damage-when-its-land-left-first.json`
  and its Gremlin Infestation, Strangling Grasp and Observed Stasis siblings.
- **Issue**: #15650.
