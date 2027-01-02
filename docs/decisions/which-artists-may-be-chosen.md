# Which artists may be chosen

- **Question**: Drawn Together, Zombie Fanboy, Circle of Protection: Art,
  Framed!, Mana Flair, Graphic Violence, Persecute Artist, Aesthetic
  Consultation and Fascist Art Director have a player choose an artist, and
  Squirrel Farm has one guess one. Of whom?
- **Rules**: CR 109.3 (CR of 2026-11-06): an artist is no characteristic, and no
  rule lists them. None of the ten has a ruling.
- **Decision**: Any artist `data/printing-art.json` credits with a printing may
  be chosen, whether or not a card in the game, or in the pool, is by them. Each
  is offered by the one name
  `docs/decisions/which-artists-credits-name-the-same-person.md` leaves, and two
  credited together are offered apart. Persecute Artist offers every one but
  Rebecca Guay.
- **Rejected**: Only the artists of cards in the game: the cards name no such
  limit, and the list would tell a player what hidden cards are.
- **Site**: `Parun.Types.PrintingTable.choosable`. Proved by
  `Parun.RegistrySpec`'s "the watermarks a choice offers are those the table's
  printings have, each once, and the sets and artists are all it knows, by name"
  and the scenario `drawn-together-pumps-every-creature-by-the-chosen-artist`.
- **Issue**: #16845, #16846.
