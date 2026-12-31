# Whether conjuring a card is a zone change

- **Question**: Alchemy's conjure creates a card in a zone, and no CR rule
  covers it. Is that arrival a zone change, so that a "put into a graveyard
  from anywhere" trigger or a replacement sees a card conjured into a
  graveyard?
- **Rules**: CR 603.6, 111.2, 400.6, 400.11, 400.11b, 400.11c, 406.2, 603.6a, 603.6c, 607.2e, 614.6, 616.1;
  no rule names conjure; Toralf's Disciple's rulings of 2024-11-08, which say how
  to represent a conjured card and name no origin; CR of 2026-11-06.
- **Decision**: It is not a zone change. The card is minted straight into the
  zone, the way a wish brings in a card from outside the game. An arrival on
  the battlefield is still an entry, by analogy with a token: it runs the CR
  616.1 loop and the CR 603.6a scan. The card is still "put" into its zone, in
  those rulings' word, so one conjured into exile was "put into exile" (CR
  406.2): Bell Borca notes it (CR 607.2e), Ennis, Debate Moderator and Ashiok,
  Wicked Manipulator's Nightmares count it, and Stonebinder's Familiar triggers.
  One conjured into a hand was likewise "put into your hand" that turn, so
  Quicksilver Servitor proliferates for it.
  It came from nowhere, so The War Doctor's "from anywhere" does not see it, nor
  one a redirect exiles as it enters (CR 614.6). A card brought in from outside
  the game (CR 400.11b) was somewhere, so both wordings see that one.
- **Rejected**: A zone change, which needs a `from` zone a creation lacks and
  would announce a departure from a zone the card was never in. Reading "from
  anywhere" as no restriction, which would show it to The War Doctor.
- **Site**: `Parun.Engine.Event.Mint.mintCard`, reached from
  `Parun.Engine.Resolve.Arms.Objects`'s `Effect.Conjure` arm, proved by
  the scenario `data/scenarios/conjure/cr-603-6-a-conjure-into-a-graveyard-is-no-zone-change-so-planar-void-does-not-se.json`;
  `Parun.Engine.Event.Record.recordPlaced` and
  `Parun.Types.PutIntoZoneTrigger.orFromNothing`, proved by the scenarios
  `cr-607-2e-a-card-conjured-into-exile-is-noted`,
  `cr-406-2-a-card-conjured-into-exile-was-put-into-exile-but-not-from-anywhere`,
  `quicksilver-servitor-proliferates-for-a-card-conjured-into-hand` and `hallowed-moonlight-exiles-a-card-conjured-onto-the-battlefield`.
- **Issue**: #2809, #15141, #15597.
