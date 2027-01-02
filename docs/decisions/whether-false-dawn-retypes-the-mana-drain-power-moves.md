# Whether False Dawn retypes the mana Drain Power moves

- **Question**: Under alice's False Dawn, her Drain Power takes bob's {G}.
  Does it reach her pool green, or white as colored mana her spell adds?
- **Rules**: CR 106.13, 614.1a; CR of 2026-11-06. No ruling on either card
  speaks to it.
- **Decision**: Green. The mana moves whole and is not added anew, so False
  Dawn has no addition to replace. Nor has Mana Abundance: the mana reaches the
  caster alone.
- **Rejected**: White, since Drain Power says "you add". CR 106.13 describes
  the same mana emptied from one pool and put into another, its producers,
  restrictions and additional effects unchanged, which is a move of existing
  mana rather than a production a replacement could retype.
- **Site**: `Parun.Engine.Mana.movedMana`, proved by the scenario
  `false-dawn-leaves-the-green-drain-power-moves-into-alices-pool-green` and
  `cr-106-13-mana-abundance-leaves-the-mana-drain-power-moves-to-its-caster`.
- **Issue**: #13087, #16911.
