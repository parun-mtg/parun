# Whether a token with double team conjures a duplicate

- **Question**: Alchemy's double team is in no rulebook. A token copy of a
  creature with double team attacks. Does it conjure a duplicate?
- **Rules**: CR 111.1, 707.2; no rule or ruling names double team; CR of
  2026-11-06.
- **Decision**: No. The wording recorded for Arena is "When a creature with
  double team attacks, if it's not a token, conjure a duplicate into your hand"
  (<https://mtg.wiki/page/Double_team>, read 2026-12-31).
- **Rejected**: That it does, on the reminder text the cards print, which leaves
  the token clause out. Reminder text is a summary, and every card granting
  double team to a creature grants it to a nontoken one.
- **Site**: `Parun.Oracle.Syntax.Perpetual.doubleTeam`, which gives every card
  its ability, proved by the scenario
  `data/scenarios/double-team/a-token-with-double-team-conjures-nothing.json`.
- **Issue**: #5292.
