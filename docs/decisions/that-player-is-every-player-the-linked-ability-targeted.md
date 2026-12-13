# "That player" is every player the linked ability targeted

- **Question**: Soul Scourge's enters trigger goes on the stack twice
  (Panharmonicon) or is copied (Strionic Resonator), and the instances target
  different players. Is the leaves trigger's "that player" each of them, the
  latest, or the first?
- **Rules**: CR 607.1, 607.3; CR of 2026-11-06. CR 607.1 links the second
  ability to the players the first affected; CR 607.3 answers more than one
  only for exiled cards ("usually because it was copied"): the ability acts on
  each. Laquatus's Champion's ruling names one instance only.
- **Decision**: Every player any instance targeted, each once: CR 607.3's
  answer carried from cards to players.
- **Rejected**: The latest instance only, which
  `a-linked-choice-made-again-replaces-the-earlier-one.md` takes for a choice
  recorded on the object; a target is no record a later one replaces, and two
  instances on the stack at once have no "latest". The first only, which drops
  a player CR 607.1's "affected by the first" covers.
- **Site**: `Parun.Engine.Game.targetedBy`, proved by the scenario
  `soul-scourge-gives-life-to-each-player-its-panharmonicon-doubled-entry-trigger-targeted`.
- **Issue**: #12957.
